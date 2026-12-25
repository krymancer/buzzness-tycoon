//! The paint tray. Pick a flower or the eraser at the bottom of the screen,
//! then click or drag on the meadow. Nothing ever opens over the garden.
//! Esc, right-click or B puts the brush away.

const std = @import("std");
const rl = @import("raylib");
const paint_color = @import("../color.zig");
const text = @import("../text.zig");
const C = @import("../theme.zig").Ui;
const input = @import("../input.zig");
const format = @import("../format.zig");
const patterns = @import("../patterns.zig");
const garden_tools = @import("../garden_tools.zig");
const icons = @import("icons.zig");
const tr = @import("../localization.zig").tr;
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;
const R = rl.Rectangle.init;

pub const Tool = union(enum) { none, flower: Flowers, eraser };
pub const Filter = enum { all, living, withered };

pub const State = struct {
    tool: Tool = .none,
    /// The brush that comes back when the tray opens again.
    last: Flowers = .rose,
    filter: Filter = .all,
    /// Set while the press that picked a brush is still held.
    waitForRelease: bool = false,
    /// Last tile painted in this stroke, so holding still paints it once.
    lastPaintX: i32 = -1,
    lastPaintY: i32 = -1,
    /// The last tile came from a flower sprite rather than the ground.
    snapped: bool = false,
    /// How long the pointer has rested on one tile (for the stats card).
    rest: f32 = 0,
    restX: i32 = -1,
    restY: i32 = -1,

    pub fn brushActive(self: *const State) bool {
        return self.tool != .none;
    }

    pub fn erasing(self: *const State) bool {
        return self.tool == .eraser;
    }

    pub fn flower(self: *const State) ?Flowers {
        return switch (self.tool) {
            .flower => |f| f,
            else => null,
        };
    }

    pub fn pick(self: *State, tool: Tool) void {
        self.tool = tool;
        if (tool == .flower) self.last = tool.flower;
        self.waitForRelease = true;
        self.lift();
        self.rest = 0;
    }

    pub fn open(self: *State) void {
        self.pick(.{ .flower = if (patterns.isKnown(self.last)) self.last else .rose });
    }

    pub fn dropBrush(self: *State) void {
        self.pick(.none);
        self.waitForRelease = false;
    }

    /// End the stroke. The next one starts fresh instead of drawing a line.
    pub fn lift(self: *State) void {
        self.lastPaintX = -1;
        self.lastPaintY = -1;
    }

    /// Next or previous brush in the tray, eraser included.
    pub fn cycle(self: *State, dir: i32) void {
        const n: i32 = patterns.order.len + 1;
        var i: i32 = switch (self.tool) {
            .flower => |f| @intCast(slotOf(f)),
            else => patterns.order.len,
        };
        while (true) {
            i = @mod(i + dir, n);
            if (i == patterns.order.len) return self.pick(.eraser);
            const f = patterns.order[@intCast(i)];
            if (patterns.isKnown(f)) return self.pick(.{ .flower = f });
        }
    }

    pub fn cycleFilter(self: *State, dir: i32) void {
        self.filter = @enumFromInt(@mod(@as(i32, @intFromEnum(self.filter)) + dir, 3));
    }

    /// What the eraser does at this research level.
    pub fn power(self: *const State, level: u16) garden_tools.Power {
        if (level == 0) return .plans;
        if (level == 1) return .all;
        return switch (self.filter) {
            .all => .all,
            .living => .living,
            .withered => .withered,
        };
    }

    pub fn restOn(self: *State, x: i32, y: i32, dt: f32, still: bool) bool {
        if (!still or x != self.restX or y != self.restY) self.rest = 0;
        self.restX = x;
        self.restY = y;
        self.rest += dt;
        return self.rest >= 0.6;
    }
};

pub fn timingLabel(when: @import("../meadow_plan.zig").Timing) [:0]const u8 {
    return if (when == .now) tr("Plant now", "Plantar agora") else tr("Plant next", "Plantar depois");
}

fn slotOf(f: Flowers) usize {
    return std.mem.indexOfScalar(Flowers, &patterns.order, f).?;
}

pub const Action = union(enum) { none, picked, close, recipe: Flowers };

pub const Context = struct {
    /// Where the tray may start. The expanded layout keeps its column on the left.
    left: f32,
    width: f32,
    height: f32,
    honey: f32,
    textures: *const Textures,
    eraserLevel: u16,
};

pub fn flowerName(f: Flowers) [:0]const u8 {
    return switch (f) {
        .rose => tr("Rose", "Rosa"),
        .tulip => tr("Tulip", "Tulipa"),
        .dandelion => tr("Dandelion", "Dente-de-leão"),
        .pink_tulip => tr("Pink Tulip", "Tulipa Rosa"),
        .poppy => tr("Poppy", "Papoula"),
        .hyacinth => tr("Hyacinth", "Jacinto"),
        .red_tulip => tr("Red Tulip", "Tulipa Vermelha"),
        .iris => tr("Iris", "Íris"),
    };
}

/// One-line niche per type so the choice is visible (#71); numbers live in
/// components.FlowerType.stats.
pub fn flowerHint(f: Flowers) [:0]const u8 {
    return switch (f) {
        .rose => tr("balanced", "equilibrada"),
        .tulip => tr("rich pollen · slow · lasting", "muito pólen · lenta · duradoura"),
        .dandelion => tr("light pollen · quick · brief", "pouco pólen · rápida · breve"),
        .pink_tulip => tr("quick · light pollen", "rápida · pouco pólen"),
        .poppy => tr("rich pollen · brief", "muito pólen · breve"),
        .hyacinth => tr("steady pollen · lasting", "pólen constante · duradoura"),
        .red_tulip => tr("rich pollen · slow", "muito pólen · lenta"),
        .iris => tr("richest pollen · slowest", "mais pólen · mais lenta"),
    };
}

pub fn drawBloom(textures: *const Textures, flower: Flowers, x: f32, y: f32, size: f32, tint: rl.Color) void {
    rl.drawTexturePro(textures.getFlowerTexture(flower), R(128, 0, 32, 32), R(x, y, size, size), rl.Vector2.init(0, 0), 0, tint);
}

/// A flower nobody has seen: a dim shape on dark panels, a shadow on light ones.
pub fn drawUnknown(textures: *const Textures, flower: Flowers, x: f32, y: f32, size: f32) void {
    drawBloom(textures, flower, x, y, size, if (C.mantle.r < 128) rl.Color.init(96, 98, 132, 150) else rl.Color.init(0, 0, 0, 110));
}

fn drawEraser(x: f32, y: f32, s: f32) void {
    const dark = C.crust;
    // Three steps make the slant. Pink rubber on the left, sleeve on the right.
    for (0..3) |i| {
        const n: f32 = @floatFromInt(i);
        const left = x + (2 - n) * 2 * s;
        const top = y + n * 4 * s;
        rl.drawRectangleRec(R(left - s, top - s, 20 * s, 6 * s), dark);
    }
    for (0..3) |i| {
        const n: f32 = @floatFromInt(i);
        const left = x + (2 - n) * 2 * s;
        const top = y + n * 4 * s;
        rl.drawRectangleRec(R(left, top, 9 * s, 4 * s), C.pink);
        rl.drawRectangleRec(R(left + 9 * s, top, 9 * s, 4 * s), C.sky);
    }
    rl.drawRectangleRec(R(x + 5 * s, y + s, 6 * s, 2 * s), paint_color.fade(rl.Color.white, 0.5));
}

fn fit(value: [:0]const u8, x: f32, y: f32, w: f32, size: i32, color: rl.Color) void {
    var s = size;
    while (s > 11 and @as(f32, @floatFromInt(text.measure(value, s))) > w) s -= 1;
    text.draw(value, @intFromFloat(x), @intFromFloat(y), s, color);
}

const slots = patterns.order.len + 1;
const tray_height: f32 = 62;

pub const Layout = struct {
    bar: rl.Rectangle,
    caption: rl.Rectangle,

    pub fn slot(self: Layout, i: usize) rl.Rectangle {
        const pitch = (self.bar.width - 8 - close_width) / @as(f32, slots);
        return R(self.bar.x + 5 + @round(pitch * @as(f32, @floatFromInt(i))), self.bar.y + 5, pitch - 3, self.bar.height - 10);
    }
    pub fn close(self: Layout) rl.Rectangle {
        return R(self.bar.x + self.bar.width - close_width, self.bar.y + 5, close_width - 5, self.bar.height - 10);
    }
};
const close_width: f32 = 34;

pub fn layout(left: f32, width: f32, height: f32) Layout {
    const w = @min(620, width - left - 14);
    const x = @round(@max(left, (width - w) / 2));
    const bar = R(x, height - tray_height - 10, w, tray_height);
    return .{ .bar = bar, .caption = R(x, bar.y - 34, w, 29) };
}

const number_keys = [_]rl.KeyboardKey{ .one, .two, .three, .four, .five, .six, .seven, .eight };

/// Keys that belong to the tray while a brush is out.
pub fn handleKeys(state: *State, level: u16) void {
    for (number_keys, patterns.order) |key, f| {
        if (rl.isKeyPressed(key) and patterns.isKnown(f)) state.pick(.{ .flower = f });
    }
    const again = state.erasing();
    if (rl.isKeyPressed(.e)) {
        if (again and level >= 2) state.cycleFilter(1) else state.pick(.eraser);
    }
    const step = input.shoulderCycle();
    if (step != 0) state.cycle(step);
    if (state.erasing() and level >= 2) {
        if (input.dpadPressed(.left)) state.cycleFilter(-1);
        if (input.dpadPressed(.right)) state.cycleFilter(1);
    }
}

pub fn draw(state: *State, ctx: Context) Action {
    const l = layout(ctx.left, ctx.width, ctx.height);
    const pad = input.gamepadActive();
    const mouse = input.pointerPos();
    const clicked = input.confirmPressed();
    var action: Action = .none;
    var hovered: ?usize = null;

    input.registerBlock(l.bar);
    input.registerBlock(l.caption);
    rl.drawRectangleRounded(l.bar, 0.18, 5, C.mantle);
    rl.drawRectangleRoundedLinesEx(l.bar, 0.18, 5, 1, C.surface1);

    for (0..slots) |i| {
        const box = l.slot(i);
        const flower: ?Flowers = if (i < patterns.order.len) patterns.order[i] else null;
        const known = if (flower) |f| patterns.isKnown(f) else true;
        const selected = if (flower) |f| state.flower() == f else state.erasing();
        const hot = rl.checkCollisionPointRec(mouse, box);
        if (hot) hovered = i;
        if (selected or hot) rl.drawRectangleRounded(box, 0.2, 5, if (selected) C.surface1 else C.surface0);
        if (selected) rl.drawRectangleRoundedLinesEx(box, 0.2, 5, 2, if (flower == null) C.red else C.green);

        const cx = box.x + box.width / 2;
        const size = @min(34, box.width - 4);
        if (flower) |f| {
            const top = box.y + 3;
            if (known) {
                drawBloom(ctx.textures, f, cx - size / 2, top, size, rl.Color.white);
                const cost = f.stats().plantCost;
                const price = rl.textFormat("%.0f", .{@as(f64, cost)});
                const color = if (ctx.honey >= cost) C.yellow else C.subtext0;
                const pw: f32 = @floatFromInt(text.measure(price, 13));
                icons.drawHoneyDrop(cx - pw / 2 - 4, box.y + box.height - 7, 3, color);
                text.draw(price, @intFromFloat(cx - pw / 2 + 3), @intFromFloat(box.y + box.height - 15), 13, color);
            } else {
                drawUnknown(ctx.textures, f, cx - size / 2, top, size);
                const mark = "?";
                text.draw(mark, @intFromFloat(cx - @as(f32, @floatFromInt(text.measure(mark, 18))) / 2), @intFromFloat(box.y + 18), 18, C.text);
            }
        } else {
            const s = @min(1.4, box.width / 24);
            drawEraser(cx - 11 * s, box.y + 14, s);
        }
        if (!pad and known and box.width >= 44) {
            const key: [:0]const u8 = if (flower == null) "E" else rl.textFormat("%d", .{@as(c_int, @intCast(i + 1))});
            text.draw(key, @intFromFloat(box.x + 4), @intFromFloat(box.y + 3), 11, C.overlay1);
        }

        if (hot and clicked) {
            input.consumeConfirm();
            if (flower) |f| {
                if (known) {
                    state.pick(.{ .flower = f });
                    action = .picked;
                } else action = .{ .recipe = f };
            } else {
                state.pick(.eraser);
                action = .picked;
            }
        }
    }

    const close = l.close();
    const closeHot = rl.checkCollisionPointRec(mouse, close);
    if (closeHot) rl.drawRectangleRounded(close, 0.2, 4, C.surface0);
    const x = if (pad) "B" else "X";
    text.draw(x, @intFromFloat(close.x + (close.width - @as(f32, @floatFromInt(text.measure(x, 16)))) / 2), @intFromFloat(close.y + close.height / 2 - 8), 16, if (closeHot) C.red else C.subtext1);
    if (closeHot and clicked) {
        input.consumeConfirm();
        action = .close;
    }

    drawCaption(state, ctx, l.caption, hovered, closeHot, clicked);
    return action;
}

/// What the brush does, or what the slot under the pointer is.
fn drawCaption(state: *State, ctx: Context, box: rl.Rectangle, hovered: ?usize, closing: bool, clicked: bool) void {
    const pad = input.gamepadActive();
    rl.drawRectangleRounded(box, 0.3, 5, C.mantle);
    const y = box.y + 7;
    const x = box.x + 12;
    const wide = box.width >= 540;
    if (closing) return fit(tr("Put the brush away", "Guardar o pincel"), x, y, box.width - 24, 15, C.text);

    const slot = hovered orelse if (state.flower()) |f| slotOf(f) else patterns.order.len;
    if (slot < patterns.order.len) {
        const f = patterns.order[slot];
        if (!patterns.isKnown(f)) {
            const r = patterns.recipeFor(f).?;
            const line = rl.textFormat(tr("??? · Grows inside a %d x %d pattern", "??? · Nasce dentro de um padrão %d x %d"), .{ @as(c_int, @intCast(r.width())), @as(c_int, @intCast(r.height())) });
            fit(line, x, y, box.width * 0.62, 15, C.mauve);
            if (wide) right(if (pad) tr("A  Open the book", "A  Abrir o manual") else tr("Click for hints", "Clique para dicas"), box, C.subtext1);
            return;
        }
        fit(rl.textFormat("%s · %s", .{ flowerName(f).ptr, flowerHint(f).ptr }), x, y, if (wide) box.width * 0.6 else box.width - 24, 15, C.green);
        if (wide) right(if (pad) tr("Hold A to paint    LB/RB  Brush", "Segure A para pintar    LB/RB  Pincel") else tr("Click or drag to plant", "Clique ou arraste para plantar"), box, C.subtext1);
        return;
    }

    if (!state.erasing() or ctx.eraserLevel < 2) {
        const line = switch (ctx.eraserLevel) {
            0 => tr("Eraser · Cancels planned flowers. Research it to dig up living ones", "Borracha · Cancela flores planejadas. Pesquise para tirar as vivas"),
            1 => tr("Eraser · Drag to clear any flower, living or withered", "Borracha · Arraste para tirar qualquer flor, viva ou murcha"),
            else => tr("Eraser · Clears all, only living or only withered flowers", "Borracha · Tira todas, só as vivas ou só as murchas"),
        };
        return fit(line, x, y, box.width - 24, 15, C.pink);
    }
    fit(tr("Eraser", "Borracha"), x, y, 80, 15, C.pink);
    const names = [_][:0]const u8{ tr("All", "Todas"), tr("Living", "Vivas"), tr("Withered", "Murchas") };
    const from = x + 86;
    const w = @min(104, (box.width - 110) / 3);
    for (names, 0..) |name, i| {
        const chip = R(from + @as(f32, @floatFromInt(i)) * w, box.y + 3, w - 5, box.height - 6);
        const on = @intFromEnum(state.filter) == i;
        const hot = rl.checkCollisionPointRec(input.pointerPos(), chip);
        rl.drawRectangleRounded(chip, 0.3, 4, if (on) C.pink else if (hot) C.surface1 else C.surface0);
        const tw: f32 = @floatFromInt(text.measure(name, 14));
        text.draw(name, @intFromFloat(chip.x + (chip.width - tw) / 2), @intFromFloat(y + 1), 14, if (on) C.crust else C.text);
        if (hot and clicked) {
            input.consumeConfirm();
            state.filter = @enumFromInt(i);
            state.waitForRelease = true;
        }
    }
    if (wide) right(if (pad) tr("D-pad  Filter", "Direcional  Filtro") else tr("E  Next filter", "E  Próximo filtro"), box, C.subtext1);
}

fn right(line: [:0]const u8, box: rl.Rectangle, color: rl.Color) void {
    const w: f32 = @floatFromInt(text.measure(line, 14));
    text.draw(line, @intFromFloat(box.x + box.width - w - 12), @intFromFloat(box.y + 8), 14, color);
}

test "the tray cycles through known flowers and the eraser, and comes back with the last flower" {
    patterns.reset();
    defer patterns.reset();
    var s = State{};
    s.open();
    try std.testing.expectEqual(Flowers.rose, s.flower().?);
    s.cycle(1);
    try std.testing.expectEqual(Flowers.tulip, s.flower().?);
    s.cycle(1);
    try std.testing.expect(s.erasing());
    s.cycle(1);
    try std.testing.expectEqual(Flowers.rose, s.flower().?);
    s.cycle(-1);
    try std.testing.expect(s.erasing());
    patterns.known.insert(.poppy);
    s.cycle(-1);
    try std.testing.expectEqual(Flowers.poppy, s.flower().?);
    s.dropBrush();
    try std.testing.expect(!s.brushActive());
    s.open();
    try std.testing.expectEqual(Flowers.poppy, s.flower().?);
    // A new colony forgets the flower the brush held.
    patterns.reset();
    s.open();
    try std.testing.expectEqual(Flowers.rose, s.flower().?);
}

test "the eraser grows with research and only filters at level two" {
    var s = State{ .filter = .living };
    try std.testing.expectEqual(garden_tools.Power.plans, s.power(0));
    try std.testing.expectEqual(garden_tools.Power.all, s.power(1));
    try std.testing.expectEqual(garden_tools.Power.living, s.power(2));
    s.cycleFilter(1);
    try std.testing.expectEqual(garden_tools.Power.withered, s.power(2));
    s.cycleFilter(1);
    try std.testing.expectEqual(garden_tools.Power.all, s.power(2));
}

test "tray slots stay on screen, apart and big enough to hit in both layouts" {
    for ([_]f32{ 660, 800, 1280, 1920 }) |width| for ([_]f32{ 14, 254 }) |left| {
        const l = layout(left, width, 600);
        try std.testing.expect(l.bar.x >= left and l.bar.x + l.bar.width <= width - 13);
        for (0..slots) |i| {
            const a = l.slot(i);
            const next = if (i + 1 < slots) l.slot(i + 1).x else l.close().x;
            try std.testing.expect(a.width >= 34 and a.x + a.width <= next + 1);
        }
    };
}
