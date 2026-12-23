//! Meadow-space overlays drawn over the world and under the HUD: the
//! cluster highlight and bonus label for the flower under the cursor, and
//! the planting brush's ghost cursor with its bonus preview.

const rl = @import("raylib");
const std = @import("std");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const locale = @import("../localization.zig");
const utils = @import("../utils.zig");
const format = @import("../format.zig");
const adjacency = @import("../adjacency.zig");
const plant_menu = @import("plant_menu.zig");
const meadow_plan = @import("../meadow_plan.zig");
const patterns = @import("../patterns.zig");
const Grid = @import("../grid.zig").Grid;
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;

const guests = @import("../guests.zig");
const guest_art = @import("../guest_art.zig");
const soft = @import("../soft.zig");
const paint_color = @import("../color.zig");
const clock = @import("../clock.zig");
const OUTLINE = @import("hud.zig").OUTLINE;

fn guestBubble(line: [:0]const u8, detail: [:0]const u8, color: rl.Color, spot: rl.Vector2, scale: f32) void {
    const w: f32 = @floatFromInt(@max(text.measure(line, 17), text.measure(detail, 15)) + 24);
    const h: f32 = 54;
    const screen = @import("../ui_scale.zig");
    // Below the feet, or over the head when the dock and toasts are close.
    const below = spot.y + 7 * scale;
    const y = if (below + h < screen.height() - 137) below else spot.y - 27 * scale - h;
    const box = rl.Rectangle.init(std.math.clamp(spot.x - w / 2, 8, @max(8, screen.width() - w - 8)), y, w, h);
    rl.drawRectangleRounded(box, 0.25, 6, Palette.mantle);
    rl.drawRectangleRoundedLinesEx(box, 0.25, 6, 1, Palette.pink);
    text.draw(line, @intFromFloat(box.x + (w - @as(f32, @floatFromInt(text.measure(line, 17)))) / 2), @intFromFloat(y + 8), 17, Palette.text);
    text.draw(detail, @intFromFloat(box.x + (w - @as(f32, @floatFromInt(text.measure(detail, 15)))) / 2), @intFromFloat(y + 31), 15, color);
}

/// Why a new guest came, who it is under the pointer, or its reply to a hello.
pub fn drawGuestBubble(state: *const guests.State, spot: rl.Vector2, scale: f32, noticed: bool, brush: bool) void {
    const kind = state.active orelse return;
    const pad = input.gamepadActive();
    if (state.hello > 0) {
        var buffer: [32]u8 = undefined;
        const honey: [:0]const u8 = if (state.gave > 0)
            rl.textFormat(tr("+%s honey", "+%s de mel"), .{format.formatShort(state.gave, &buffer).ptr})
        else
            tr("Storage full", "Estoque cheio");
        const detail = if (state.befriended)
            tr("Best friend! +1% honey per delivery", "Melhor amigo! +1% de mel por entrega")
        else if (state.hellos() >= guests.best)
            rl.textFormat(tr("%s · Best friend", "%s · Melhor amigo"), .{honey.ptr})
        else
            rl.textFormat(tr("%s · Friend %d of %d", "%s · Amizade %d de %d"), .{ honey.ptr, @as(c_int, state.hellos()), @as(c_int, guests.best) });
        return guestBubble(guests.quip(kind), detail, if (state.befriended) Palette.pink else Palette.green, spot, scale);
    }
    const screen = @import("../ui_scale.zig");
    const seen = spot.x > 0 and spot.x < screen.width() and spot.y > 0 and spot.y < screen.height();
    if (!noticed and !(state.introducing() and seen)) return;
    const action = if (brush)
        (if (pad) tr("Put the brush away with B first", "Guarde o pincel com B antes") else tr("Put the brush away with Esc first", "Guarde o pincel com Esc antes"))
    else if (pad)
        (if (noticed) tr("Press A to say hello", "Aperte A para dar um oi") else tr("Point here and press A to say hello", "Aponte aqui e aperte A para dar um oi"))
    else
        tr("Click to say hello", "Clique para dar um oi");
    guestBubble(if (state.introducing()) guests.reason(kind) else guests.name(kind), action, Palette.yellow, spot, scale);
}

/// A guest, its shadow and, until the player says hello, a bobbing heart.
pub fn drawGuest(state: *const guests.State, spot: rl.Vector2, scale: f32, tint: rl.Color, inviting: bool, noticed: bool) void {
    const kind = state.active orelse return;
    const time: f32 = @floatCast(clock.time());
    const alpha = state.alpha();
    // Snails glide. Everyone else has a spring in their step.
    const hop: f32 = if (kind == .snail or kind == .mole) 0 else if (state.hello > 0) 3 * @abs(@sin(time * 7)) else if (state.walking()) 1.6 * @abs(@sin(time * 6)) else 0;
    soft.ellipse(.shadow, spot.x, spot.y, 7 * scale, 3 * scale, rl.Color.init(0, 0, 0, @intFromFloat(70 * alpha)));
    guest_art.draw(kind, spot.x, spot.y - hop * scale, scale, state.faceLeft, paint_color.fade(tint, alpha));
    const top = spot.y - 17 * scale;
    if (state.hello > 0) {
        for (0..3) |i| {
            const n: f32 = @floatFromInt(i);
            const age = guests.HELLO - state.hello - n * 0.22;
            if (age <= 0 or age > 1.6) continue;
            const size = scale * 0.7;
            guest_art.drawHeart(spot.x + (n - 1) * 8 * scale + 2 * scale * @sin(age * 5 + n) - 3.5 * size, top - age * 13 * scale, size, paint_color.fade(rl.Color.white, 1.6 - age));
        }
    } else if (!state.greeted and inviting) {
        const size = scale * @as(f32, if (noticed) 1.1 else 0.8);
        guest_art.drawHeart(spot.x - 3.5 * size, top - 5 * scale + scale * @sin(time * 3), size, paint_color.fade(rl.Color.white, alpha));
    }
}

/// Warm glow on every cell of cluster `id` (0 = none).
pub fn drawClusterHighlight(grid: *const Grid, id: u32) void {
    for (adjacency.clusterCells(id)) |cell| {
        const i = cell % adjacency.MAX;
        const j = cell / adjacency.MAX;
        const pos = utils.isoToXY(@floatFromInt(i), @floatFromInt(j), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
        grid.tintTop(pos, rl.Color.init(255, 206, 90, 85));
    }
}

fn tileTop(grid: *const Grid, x: i32, y: i32) rl.Vector2 {
    const pos = utils.isoToXY(@floatFromInt(x), @floatFromInt(y), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
    return rl.Vector2.init(pos.x + 16 * grid.scale, pos.y - 24 * grid.scale);
}

/// Outlined label centred above a tile.
fn labelAbove(grid: *const Grid, x: i32, y: i32, line: [:0]const u8, size: i32, color: rl.Color, lift: f32, screenW: f32) void {
    const top = tileTop(grid, x, y);
    const w = text.measure(line, size);
    var lx = top.x - @as(f32, @floatFromInt(w)) / 2;
    lx = std.math.clamp(lx, 6, @max(6, screenW - @as(f32, @floatFromInt(w)) - 6));
    text.drawOutline(line, @intFromFloat(lx), @intFromFloat(top.y - lift), size, color, OUTLINE);
}

const Palette = theme.Ui;
const Row = struct {
    x: i32,
    y: i32,
    fn add(self: *Row, label: [:0]const u8, value: [:0]const u8, color: rl.Color) void {
        text.draw(label, self.x + 13, self.y, 15, Palette.text);
        text.draw(value, self.x + 257 - text.measure(value, 15), self.y, 15, color);
        self.y += 21;
    }
};

const faint = rl.Color.init(255, 255, 255, 194);
const PlantDetail = union(enum) { none, next: Flowers, price: [:0]const u8 };

fn card(textures: *const Textures, name: [:0]const u8, base: f32, b: adjacency.Bonus, life: ?f32, status: [:0]const u8, detail: PlantDetail) void {
    const p = @import("../input.zig").pointerPos();
    const scale = @import("../ui_scale.zig");
    const w = 270;
    const count: i32 = @as(i32, @intFromBool(b.cluster)) + @as(i32, @intFromBool(b.pair)) + @as(i32, @intFromBool(b.meadow)) + @as(i32, @intFromBool(b.rings > 0));
    const extra: i32 = switch (detail) {
        .next => 40,
        .price => 21,
        .none => 0,
    };
    const h: f32 = @floatFromInt(117 + extra + 21 * count + @as(i32, if (life != null) 30 else 0));
    const x = if (p.x + w + 34 < scale.width()) p.x + 24 else @max(8, p.x - w - 24);
    const y = std.math.clamp(p.y - h / 2, 100, @max(100, scale.height() - h - 132));
    const box = rl.Rectangle.init(x, y, w, h);
    rl.drawRectangleRounded(box, 0.1, 4, Palette.mantle);
    rl.drawRectangleRoundedLinesEx(box, 0.1, 4, 2, Palette.yellow);
    var r = Row{ .x = @intFromFloat(x), .y = @intFromFloat(y + 11) };
    @import("icons.zig").drawSprout(x + 21, y + 28, 16, Palette.green);
    text.draw(name, r.x + 37, r.y, 17, Palette.yellow);
    r.y += 24;
    text.draw(status, r.x + 13, r.y, 14, Palette.subtext1);
    r.y += 23;
    switch (detail) {
        .none => {},
        .price => |price| r.add(plant_menu.timingLabel(.now), rl.textFormat(tr("%s honey", "%s de mel"), .{price.ptr}), Palette.yellow),
        .next => |species| {
            plant_menu.drawBloom(textures, species, x + 10, @floatFromInt(r.y - 2), 36, faint);
            text.draw(rl.textFormat(tr("Next · %s", "Próxima · %s"), .{plant_menu.flowerName(species).ptr}), r.x + 49, r.y, 14, Palette.sky);
            text.draw(tr("Free once cleared", "Grátis após a limpeza"), r.x + 49, r.y + 19, 12, Palette.subtext1);
            r.y += 40;
        },
    }
    r.add(locale.tr("Base pollen", "Pólen base"), rl.textFormat("%.2f", .{@as(f64, base)}), Palette.text);
    if (b.cluster) r.add(locale.tr("Cluster", "Grupo"), percent(adjacency.CLUSTER_MUL - 1), Palette.green);
    if (b.pair) r.add(locale.tr("Pair", "Par"), percent(adjacency.PAIR_MUL - 1), Palette.pink);
    if (b.meadow) r.add(locale.tr("Meadow", "Campina"), percent(adjacency.MEADOW_MUL - 1), Palette.lavender);
    if (b.rings > 0) r.add(locale.tr("Hive distance", "Distância da colmeia"), percent(adjacency.GRADIENT_PER_RING * @as(f32, @floatFromInt(b.rings))), Palette.teal);
    rl.drawRectangle(r.x + 13, r.y, 244, 1, Palette.surface1);
    r.y += 7;
    r.add(locale.tr("With layout", "Com bônus locais"), rl.textFormat("%.2f  (x%.2f)", .{ @as(f64, base * b.multiplier()), @as(f64, b.multiplier()) }), Palette.yellow);
    if (life) |v| {
        r.y += 4;
        r.add(locale.tr("Life left", "Vida restante"), rl.textFormat("%.0f%%", .{@as(f64, v * 100)}), Palette.green);
        rl.drawRectangle(r.x + 13, r.y, 244, 4, Palette.surface1);
        rl.drawRectangle(r.x + 13, r.y, @intFromFloat(244 * v), 4, if (v < 0.2) Palette.peach else Palette.green);
    }
}

fn percent(value: f32) [:0]const u8 {
    return rl.textFormat("+%.0f%%", .{@as(f64, value * 100)});
}

/// Keep the ghost in the tooltip, away from the bloom the player can click.
fn flowerTip(textures: *const Textures, species: ?Flowers, line: [:0]const u8, detail: ?[:0]const u8, color: rl.Color) void {
    const scale = @import("../ui_scale.zig");
    const pointer = input.pointerPos();
    const icon: f32 = if (species != null) 40 else 0;
    const width: f32 = @floatFromInt(@max(text.measure(line, 15), if (detail) |d| text.measure(d, 15) else 0));
    const w = width + 22 + icon;
    const h: f32 = if (detail != null) 54 else if (species != null) 44 else 34;
    const box = rl.Rectangle.init(std.math.clamp(pointer.x - w / 2, 8, scale.width() - w - 8), if (pointer.y > 175) pointer.y - h - 24 else pointer.y + 26, w, h);
    rl.drawRectangleRounded(box, 0.2, 4, Palette.mantle);
    if (species) |flower| plant_menu.drawBloom(textures, flower, box.x + 8, box.y + (h - 36) / 2, 36, faint);
    const lines = rl.Rectangle.init(box.x + icon, box.y, w - icon, h);
    centered(line, lines, box.y + if (detail != null) @as(f32, 9) else (h - 15) / 2, color);
    if (detail) |d| centered(d, lines, box.y + 30, Palette.sky);
}

/// Returns whether the idle pointer is resting on a spent bloom.
pub fn drawFlower(world: *@import("../ecs/world.zig").World, textures: *const Textures, x: i32, y: i32) bool {
    const planned = meadow_plan.get(x, y);
    const next = if (planned) |species| rl.textFormat(tr("Next · %s", "Próxima · %s"), .{plant_menu.flowerName(species).ptr}) else null;
    const e = world.getFlowerAtGrid(x, y) orelse {
        if (next) |line| {
            flowerTip(textures, planned, line, tr("Free when it sprouts", "Vai brotar aqui · Grátis"), Palette.text);
        } else if (patterns.sproutAt(x, y)) |flower| sproutTip(textures, flower);
        return false;
    };
    const g = world.getFlowerGrowth(e) orelse return false;
    if (g.isRotten) {
        const line = if (input.gamepadActive()) tr("Withered · A to clear", "Murcha · A para limpar") else tr("Withered · Click to clear", "Murcha · Clique para limpar");
        flowerTip(textures, planned, line, next, Palette.peach);
        return true;
    }
    const pos = world.getGridPosition(e) orelse return false;
    const life = if (world.getLifespan(e)) |l| std.math.clamp(1 - l.totalTimeAlive / @max(0.001, l.timeSpan), 0, 1) else null;
    const name = plant_menu.flowerName(g.flowerType);
    const status = if (g.hasPollen) locale.tr("Ready", "Pronta") else if (g.state < 4) locale.tr("Growing", "Crescendo") else locale.tr("Refilling pollen", "Repondo pólen");
    card(textures, if (g.isSuper) rl.textFormat("SUPER %s", .{name.ptr}) else name, g.pollenMultiplier, adjacency.bonusAt(@intFromFloat(pos.x), @intFromFloat(pos.y)), life, status, if (planned) |f| .{ .next = f } else .none);
    return false;
}

/// What a finished pattern is growing. Unknown flowers stay a surprise.
fn sproutTip(textures: *const Textures, flower: Flowers) void {
    if (patterns.isKnown(flower)) {
        flowerTip(textures, flower, rl.textFormat(tr("%s can grow here", "%s pode nascer aqui"), .{plant_menu.flowerName(flower).ptr}), tr("Leave this tile empty", "Deixe esta célula vazia"), Palette.text);
    } else flowerTip(textures, null, tr("Something new is stirring here...", "Algo novo está brotando aqui..."), tr("Leave this tile empty", "Deixe esta célula vazia"), Palette.lavender);
}

/// Sparkles over the empty tiles of a finished pattern.
pub fn drawSprouts(grid: *const Grid, time: f32) void {
    for (patterns.active()) |spot| {
        const i = spot.cell % meadow_plan.MAX;
        const j = spot.cell / meadow_plan.MAX;
        const fresh = !patterns.isKnown(spot.flower);
        const pos = utils.isoToXY(@floatFromInt(i), @floatFromInt(j), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
        const color = if (fresh) rl.Color.init(226, 180, 255, 255) else rl.Color.init(166, 227, 161, 255);
        const pulse = 0.5 + 0.5 * @sin(time * 2.6 + @as(f32, @floatFromInt(spot.cell % 7)));
        grid.tintTop(pos, paint_color.fade(color, if (fresh) 0.38 + 0.3 * pulse else 0.16));
        const n: usize = if (fresh) 4 else 2;
        for (0..n) |k| {
            const seed: f32 = @floatFromInt(k * 5 + spot.cell % 11);
            const t = @mod(time * 0.45 + seed * 0.37, 1);
            const x = pos.x + (16 + 9 * @sin(seed * 2.3 + time)) * grid.scale;
            const y = pos.y + (8 - 17 * t) * grid.scale;
            star(x, y, @max(1.5, 0.75 * grid.scale), paint_color.fade(if (k % 2 == 0) color else rl.Color.white, 1 - t));
        }
    }
}

fn star(x: f32, y: f32, s: f32, color: rl.Color) void {
    rl.drawRectangleRec(rl.Rectangle.init(@round(x - 1.5 * s), @round(y - 0.5 * s), 3 * s, s), color);
    rl.drawRectangleRec(rl.Rectangle.init(@round(x - 0.5 * s), @round(y - 1.5 * s), s, 3 * s), color);
}

pub const DISCOVERY_TIME: f32 = 9;

/// The card for a flower found in a pattern, and a burst where it came up.
/// True when the player picks the new brush up right away.
pub fn drawDiscovery(textures: *const Textures, flower: Flowers, spot: rl.Vector2, scale: f32, age: f32, screenW: f32) bool {
    if (age < 1.6) {
        const t = age / 1.6;
        for (0..14) |i| {
            const a = @as(f32, @floatFromInt(i)) * std.math.tau / 14;
            const r = (6 + 26 * (1 - (1 - t) * (1 - t))) * scale;
            const color = if (i % 3 == 0) rl.Color.white else if (i % 3 == 1) rl.Color.init(249, 226, 175, 255) else rl.Color.init(245, 194, 231, 255);
            star(spot.x + @cos(a) * r, spot.y - 6 * scale + @sin(a) * r * 0.6, @max(1.5, 0.9 * scale), paint_color.fade(color, 1 - t));
        }
    }
    const rise = @min(1, age * 4) * @min(1, (DISCOVERY_TIME - age) * 3);
    const w = @min(390, screenW - 28);
    const h: f32 = 92;
    const box = rl.Rectangle.init(@round((screenW - w) / 2), 112 - 26 * (1 - rise), w, h);
    input.registerBlock(box);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), box);
    rl.drawRectangleRounded(box, 0.16, 6, paint_color.fade(Palette.mantle, rise));
    rl.drawRectangleRoundedLinesEx(box, 0.16, 6, 2, paint_color.fade(if (hot) Palette.yellow else Palette.pink, rise));
    const bob = 2 * @sin(age * 3);
    plant_menu.drawBloom(textures, flower, box.x + 12, box.y + 10 + bob, 72, paint_color.fade(rl.Color.white, rise));
    const x = box.x + 96;
    const room = w - 108;
    fitted(tr("New flower!", "Flor nova!"), x, box.y + 12, room, 15, paint_color.fade(Palette.pink, rise));
    fitted(plant_menu.flowerName(flower), x, box.y + 32, room, 23, paint_color.fade(Palette.yellow, rise));
    fitted(if (input.gamepadActive()) tr("Press A here to plant it", "Aperte A aqui para plantar") else tr("Click here to plant it", "Clique aqui para plantar"), x, box.y + 63, room, 15, paint_color.fade(Palette.text, rise));
    if (hot and rise > 0.9 and input.confirmPressed()) {
        input.consumeConfirm();
        return true;
    }
    return false;
}

fn fitted(line: [:0]const u8, x: f32, y: f32, w: f32, size: i32, color: rl.Color) void {
    var s = size;
    while (s > 11 and @as(f32, @floatFromInt(text.measure(line, s))) > w) s -= 1;
    text.draw(line, @intFromFloat(x), @intFromFloat(y), s, color);
}

pub const BrushCursor = struct {
    /// Null for the eraser.
    brush: ?Flowers,
    /// The pointer rested here long enough to want the numbers.
    showCard: bool,
    x: i32,
    y: i32,
    /// Tile is a valid paint target (in bounds, not the hive).
    valid: bool,
    /// The eraser would take something here.
    hits: bool,
    withered: bool,
    timing: meadow_plan.Timing,
    cost: f32,
};

pub fn drawBrushCursor(grid: *const Grid, textures: *const Textures, cur: BrushCursor, screenW: f32, time: f32) void {
    const C = theme.Ui;
    const pos = utils.isoToXY(@floatFromInt(cur.x), @floatFromInt(cur.y), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
    const brush = cur.brush orelse {
        grid.tintTop(pos, rl.Color.init(243, 139, 168, if (cur.valid and cur.hits) 150 else 50));
        return;
    };
    grid.tintTop(pos, rl.Color.init(249, 226, 175, if (cur.valid) 80 else 30));
    if (!cur.valid) return;
    if (cur.timing != .after_clear and !cur.withered) {
        const bob = 1.5 * @sin(time * 3.0) * grid.scale / 3.0;
        const size = 32 * 2.0 * grid.scale / 3.0;
        const tint = rl.Color.init(255, 255, 255, if (cur.timing == .now) 190 else 110);
        plant_menu.drawBloom(textures, brush, pos.x + (32 * grid.scale - size) / 2, pos.y + 8 * grid.scale - size + bob, size, tint);
    }

    // Painting over a growing surprise would lose it, so say so first.
    if (cur.timing != .after_clear) if (patterns.sproutAt(cur.x, cur.y)) |flower| return sproutTip(textures, flower);

    var cbuf: [32]u8 = undefined;
    const price = format.formatShort(cur.cost, &cbuf);
    const name = plant_menu.flowerName(brush);
    if (cur.showCard and !cur.withered and cur.timing != .after_clear) {
        const status = if (cur.timing == .now)
            rl.textFormat(tr("Plant now · %s honey", "Plantar agora · %s de mel"), .{price.ptr})
        else
            tr("Plant next · Free", "Plantar depois · Grátis");
        card(textures, name, brush.stats().pollenMul, adjacency.preview(cur.x, cur.y, brush), null, status, if (cur.timing == .now) .none else .{ .price = price });
        return;
    }
    const line = switch (cur.timing) {
        .now => if (cur.withered) rl.textFormat(tr("Clear and plant · %s", "Limpar e plantar · %s"), .{price.ptr}) else rl.textFormat("%s · %s", .{ name.ptr, price.ptr }),
        .after_clear => rl.textFormat(tr("Next: %s · Free", "Próxima: %s · Grátis"), .{name.ptr}),
        .free_growth => rl.textFormat(tr("%s · Sprouts later, free", "%s · Brota depois, grátis"), .{name.ptr}),
    };
    labelAbove(grid, cur.x, cur.y, line, 17, if (cur.timing == .now) C.yellow else C.sky, 12, screenW);
}

const input = @import("../input.zig");
const tr = locale.tr;

fn centered(line: [:0]const u8, box: rl.Rectangle, y: f32, color: rl.Color) void {
    var size: i32 = 15;
    while (size > 10 and text.measure(line, size) > @as(i32, @intFromFloat(box.width - 16))) size -= 1;
    text.draw(line, @as(i32, @intFromFloat(box.x + box.width / 2)) - @divFloor(text.measure(line, size), 2), @intFromFloat(y), size, color);
}

/// Keep the reply below the entrance, away from honey delivery numbers.
pub fn drawHiveBuzz(center: rl.Vector2, scale: f32, count: u32) void {
    const line = rl.textFormat(tr("Bzz! x%u", "Zum! x%u"), .{count});
    const x = @as(i32, @intFromFloat(center.x)) - @divFloor(text.measure(line, 16), 2);
    text.drawOutline(line, x, @intFromFloat(center.y + 9 * scale + 3), 16, Palette.yellow, OUTLINE);
}

pub fn guidance(w: f32, h: f32, intro: bool, delivered: bool, shifted: bool, compact: bool) bool {
    const pad = input.gamepadActive();
    const stacked = intro and shifted and w < 880;
    const left: f32 = if (compact) 14 else 256;
    if (intro) {
        const right = w - (if (shifted and !stacked) @as(f32, 214) else 14);
        const width = @min(right - left, 510);
        const box = rl.Rectangle.init(@max(left, (right + 14 - width) / 2), h - 72, width, 56);
        input.registerBlock(box);
        rl.drawRectangleRounded(box, 0.2, 4, Palette.mantle);
        centered(if (delivered) tr("First delivery! The hive is in business.", "Primeira entrega! A colmeia abriu as portas.") else tr("Once flowers bloom, bees collect pollen.", "As flores crescem. As abelhas coletam pólen."), box, box.y + 8, Palette.yellow);
        centered(if (delivered) tr("Spend honey on bees or Research.", "Gaste mel em abelhas ou Pesquisa.") else tr("Each delivery makes honey for bees and Research.", "Entregas dão mel para abelhas e Pesquisa."), box, box.y + 31, Palette.text);
    }
    if (!shifted) return false;
    const rect = rl.Rectangle.init(w - 202, h - (if (stacked) @as(f32, 124) else 58), 188, 42);
    input.registerBlock(rect);
    return @import("widgets.zig").buttonEx(rect, if (pad) tr("Recenter on hive", "Centrar na colmeia") else tr("Recenter hive [H]", "Ver colmeia [H]"), .{ .fontSize = 14, .face = Palette.sky });
}

pub fn collectHint(center: rl.Vector2, scale: f32, w: f32, h: f32, full: bool) ?rl.Rectangle {
    const box = rl.Rectangle.init(std.math.clamp(center.x - 95, 245, w - 202), @max(146, center.y - 26 * scale - 38), 190, 30);
    if (center.x < box.x or center.x > box.x + box.width or center.y < box.y + 40 + scale * 12 or center.y > h - 12) return null;
    rl.drawRectangleRounded(box, 0.35, 4, Palette.mantle);
    const line = if (full) tr("Spend honey first", "Gaste mel primeiro") else if (input.gamepadActive()) tr("A to collect", "A para colher") else tr("Click to collect", "Clique para colher");
    centered(line, box, box.y + 7, if (full) Palette.peach else Palette.yellow);
    return box;
}
