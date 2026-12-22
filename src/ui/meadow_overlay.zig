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
const Grid = @import("../grid.zig").Grid;
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;

const guests = @import("../guests.zig");
const guest_art = @import("../guest_art.zig");
const soft = @import("../soft.zig");
const paint_color = @import("../color.zig");
const clock = @import("../clock.zig");
const OUTLINE = @import("hud.zig").OUTLINE;

// Tint only the diamond's top face; drawing the whole cube over the
// meadow made highlighted plans look like raised blocks.
fn tintTile(grid: *const Grid, pos: rl.Vector2, color: rl.Color) void {
    const w = 32 * grid.scale;
    const top = rl.Vector2.init(pos.x + w / 2, pos.y);
    const left = rl.Vector2.init(pos.x, pos.y + w / 4);
    const bottom = rl.Vector2.init(pos.x + w / 2, pos.y + w / 2);
    const right = rl.Vector2.init(pos.x + w, pos.y + w / 4);
    rl.drawTriangle(top, left, bottom, color);
    rl.drawTriangle(top, bottom, right, color);
    rl.drawLineEx(top, left, 1.5, color);
    rl.drawLineEx(left, bottom, 1.5, color);
    rl.drawLineEx(bottom, right, 1.5, color);
    rl.drawLineEx(right, top, 1.5, color);
}

fn guestBubble(line: [:0]const u8, spot: rl.Vector2, scale: f32) void {
    const w: f32 = @floatFromInt(text.measure(line, 17));
    const screen = @import("../ui_scale.zig");
    // Below the feet, or over the head when the dock and toasts are close.
    const below = spot.y + 7 * scale;
    const y = if (below + 31 < screen.height() - 160) below else spot.y - 27 * scale - 31;
    const box = rl.Rectangle.init(std.math.clamp(spot.x - w / 2 - 12, 8, @max(8, screen.width() - w - 32)), y, w + 24, 31);
    rl.drawRectangleRounded(box, 0.35, 6, Palette.mantle);
    rl.drawRectangleRoundedLinesEx(box, 0.35, 6, 1, Palette.pink);
    text.draw(line, @intFromFloat(box.x + 12), @intFromFloat(box.y + 7), 17, Palette.text);
}

/// What a guest says, or its name while the pointer rests on it.
pub fn drawGuestBubble(state: *const guests.State, spot: rl.Vector2, scale: f32, noticed: bool) void {
    const kind = state.active orelse return;
    if (state.hello > 0) guestBubble(guests.quip(kind), spot, scale) else if (noticed) guestBubble(guests.name(kind), spot, scale);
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
            const age = 3.2 - state.hello - n * 0.22;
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
        tintTile(grid, pos, rl.Color.init(255, 206, 90, 85));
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
            plant_menu.drawBloom(textures, species, x + 10, @floatFromInt(r.y - 2), 36, 0.76);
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
    if (species) |flower| plant_menu.drawBloom(textures, flower, box.x + 8, box.y + (h - 36) / 2, 36, 0.76);
    const lines = rl.Rectangle.init(box.x + icon, box.y, w - icon, h);
    centered(line, lines, box.y + if (detail != null) @as(f32, 9) else (h - 15) / 2, color);
    if (detail) |d| centered(d, lines, box.y + 30, Palette.sky);
}

/// Returns whether the idle pointer is resting on a spent bloom.
pub fn drawFlower(world: *@import("../ecs/world.zig").World, textures: *const Textures, x: i32, y: i32) bool {
    const planned = meadow_plan.get(x, y);
    const next = if (planned) |species| rl.textFormat(tr("Next · %s", "Próxima · %s"), .{plant_menu.flowerName(species).ptr}) else null;
    const e = world.getFlowerAtGrid(x, y) orelse {
        if (next) |line| flowerTip(textures, planned, line, tr("Free when it sprouts", "Vai brotar aqui · Grátis"), Palette.text);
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

pub const BrushCursor = struct {
    brush: ?Flowers,
    showCard: bool,
    eraser: bool,
    remover: bool = false,
    x: i32,
    y: i32,
    /// Tile is a valid paint target (in bounds, not the hive).
    valid: bool,
    timing: meadow_plan.Timing,
    cost: f32,
};

/// Confirm the tile chosen before the picker opened, independent of pointer position.
pub fn drawReceipt(grid: *const Grid, x: i32, y: i32, flower: Flowers, paid: bool, w: f32) void {
    const name = plant_menu.flowerName(flower);
    const line = if (paid) rl.textFormat(tr("Planted %s · -%.0f honey", "Plantou %s · -%.0f mel"), .{ name.ptr, @as(f64, flower.stats().plantCost) }) else rl.textFormat(tr("Next · %s · Free", "Próxima · %s · Grátis"), .{name.ptr});
    const pos = utils.isoToXY(@floatFromInt(x), @floatFromInt(y), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
    tintTile(grid, pos, rl.Color.init(166, 227, 161, 125));
    const width: f32 = @floatFromInt(text.measure(line, 15) + 22);
    const left = std.math.clamp(pos.x + 16 * grid.scale - width / 2, 6, w - width - 6);
    const top = if (pos.y - 20 * grid.scale < 134) pos.y + 16 * grid.scale + 6 else pos.y - 20 * grid.scale - 28;
    const box = rl.Rectangle.init(left, top, width, 28);
    rl.drawRectangleRounded(box, 0.25, 4, Palette.mantle);
    centered(line, box, top + 6, Palette.green);
}

pub fn drawBrushCursor(grid: *const Grid, textures: *const Textures, cur: BrushCursor, screenW: f32, time: f32) void {
    const C = theme.Ui;
    const pos = utils.isoToXY(@floatFromInt(cur.x), @floatFromInt(cur.y), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
    if (cur.eraser or cur.remover) {
        tintTile(grid, pos, rl.Color.init(243, 139, 168, if (cur.valid) 100 else 40));
        labelAbove(grid, cur.x, cur.y, if (cur.remover) tr("Clear entire tile", "Limpar toda a célula") else tr("Cancel next flower", "Cancelar próxima flor"), 20, C.red, 8, screenW);
        return;
    }
    const brush = cur.brush orelse return;
    const tint: rl.Color = if (!cur.valid) rl.Color.init(243, 139, 168, 120) else if (cur.timing == .now) rl.Color.init(255, 255, 255, 170) else rl.Color.init(255, 255, 255, 110);
    tintTile(grid, pos, rl.Color.init(249, 226, 175, if (cur.valid) 80 else 30));
    if (cur.timing != .after_clear) {
        const tex = textures.getFlowerTexture(brush);
        const bob = 1.5 * @sin(time * 3.0) * grid.scale / 3.0;
        const s = 2.0 * grid.scale / 3.0;
        const dw = 32 * s;
        const dst = rl.Rectangle.init(pos.x + (32 * grid.scale - dw) / 2, pos.y + 32 * grid.scale * 0.25 - dw + bob, dw, dw);
        rl.drawTexturePro(tex, rl.Rectangle.init(128, 0, 32, 32), dst, rl.Vector2.init(0, 0), 0, tint);
    }

    if (!cur.valid) {
        labelAbove(grid, cur.x, cur.y, tr("Can't plant here", "Não dá para plantar aqui"), 20, C.red, 20, screenW);
        return;
    }
    var cbuf: [32]u8 = undefined;
    const price = format.formatShort(cur.cost, &cbuf);
    const name = plant_menu.flowerName(brush);
    const label = plant_menu.timingLabel(cur.timing);
    if (cur.timing == .after_clear) {
        const action = rl.textFormat("%s · %s", .{ label.ptr, name.ptr });
        flowerTip(textures, brush, action, if (cur.showCard) tr("Free once cleared", "Grátis após a limpeza") else tr("Free", "Grátis"), C.text);
    } else if (cur.showCard) {
        const status = if (cur.timing == .now)
            rl.textFormat(tr("Plant now · %s honey", "Plantar agora · %s de mel"), .{price.ptr})
        else
            tr("Plant next · Free", "Plantar depois · Grátis");
        card(textures, name, brush.stats().pollenMul, adjacency.preview(cur.x, cur.y, brush), null, status, if (cur.timing == .now) .none else .{ .price = price });
    } else {
        const amount = if (cur.timing == .now) price else tr("Free", "Grátis");
        const line = rl.textFormat("%s · %s · %s", .{ name.ptr, label.ptr, amount.ptr });
        labelAbove(grid, cur.x, cur.y, line, 18, if (cur.timing == .now) C.yellow else C.sky, 20, screenW);
    }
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

pub fn guidance(w: f32, h: f32, tool: *const plant_menu.State, intro: bool, delivered: bool, shifted: bool, compact: bool) bool {
    const pad = input.gamepadActive();
    const active = tool.brushActive();
    const stacked = (active or intro) and shifted and w < 880;
    const left: f32 = if (compact) 14 else 256;
    if (active or intro) {
        const right = w - (if (shifted and !stacked) @as(f32, 214) else 14);
        const width = @min(right - left, if (active) @as(f32, 365) else 510);
        const box = rl.Rectangle.init(@max(left, (right + 14 - width) / 2), h - 72, width, 56);
        input.registerBlock(box);
        rl.drawRectangleRounded(box, 0.2, 4, Palette.mantle);
        if (active) {
            const name = if (tool.remover) tr("Remove flowers", "Remover flores") else if (tool.eraser) tr("Cancel next flower", "Cancelar próxima flor") else plant_menu.flowerName(tool.brush.?);
            centered(rl.textFormat(tr("Brush · %s", "Pincel · %s"), .{name.ptr}), box, box.y + 8, Palette.green);
            centered(if (pad) tr("Hold A to paint · B to stop", "Segure A para pintar · B para sair") else tr("Drag to paint · Esc to stop", "Arraste para pintar · Esc para sair"), box, box.y + 31, Palette.text);
        } else {
            centered(if (delivered) tr("First delivery! The hive is in business.", "Primeira entrega! A colmeia abriu as portas.") else tr("Once flowers bloom, bees collect pollen.", "As flores crescem. As abelhas coletam pólen."), box, box.y + 8, Palette.yellow);
            centered(if (delivered) tr("Spend honey on bees or Research.", "Gaste mel em abelhas ou Pesquisa.") else tr("Each delivery makes honey for bees and Research.", "Entregas dão mel para abelhas e Pesquisa."), box, box.y + 31, Palette.text);
        }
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
