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
const Grid = @import("../grid.zig").Grid;
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;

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

const Palette = theme.CatppuccinMocha.Color;
const Row = struct {
    x: i32,
    y: i32,
    fn add(self: *Row, label: [:0]const u8, value: [:0]const u8, color: rl.Color) void {
        text.draw(label, self.x + 13, self.y, 15, Palette.text);
        text.draw(value, self.x + 257 - text.measure(value, 15), self.y, 15, color);
        self.y += 21;
    }
};

fn card(name: [:0]const u8, base: f32, b: adjacency.Bonus, life: ?f32, status: [:0]const u8) void {
    const p = @import("../input.zig").pointerPos();
    const scale = @import("../ui_scale.zig");
    const w = 270;
    const count: i32 = @as(i32, @intFromBool(b.cluster)) + @as(i32, @intFromBool(b.pair)) + @as(i32, @intFromBool(b.meadow)) + @as(i32, @intFromBool(b.rings > 0));
    const h: f32 = @floatFromInt(117 + 21 * count + @as(i32, if (life != null) 30 else 0));
    const x = if (p.x + w + 34 < scale.width()) p.x + 24 else @max(250, p.x - w - 24);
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

pub fn drawFlower(world: *@import("../ecs/world.zig").World, x: i32, y: i32) void {
    const e = world.getFlowerAtGrid(x, y) orelse return;
    const g = world.getFlowerGrowth(e) orelse return;
    if (g.isRotten) return;
    const pos = world.getGridPosition(e) orelse return;
    const life = if (world.getLifespan(e)) |l| std.math.clamp(1 - l.totalTimeAlive / @max(0.001, l.timeSpan), 0, 1) else null;
    const name = plant_menu.flowerName(g.flowerType);
    const status = if (g.hasPollen) locale.tr("Ready", "Pronta") else if (g.state < 4) locale.tr("Growing", "Crescendo") else locale.tr("Refilling pollen", "Repondo pólen");
    card(if (g.isSuper) rl.textFormat("SUPER %s", .{name.ptr}) else name, g.pollenMultiplier, adjacency.bonusAt(@intFromFloat(pos.x), @intFromFloat(pos.y)), life, status);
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
    /// Something already grows there (the plan still applies).
    occupied: bool,
    planned: bool,
    cost: f32,
    afford: bool,
};

/// Ghost of the brush flower on the hovered tile with what it would earn.
pub fn drawBrushCursor(grid: *const Grid, textures: *const Textures, cur: BrushCursor, screenW: f32, time: f32) void {
    const C = theme.CatppuccinMocha.Color;
    const pos = utils.isoToXY(@floatFromInt(cur.x), @floatFromInt(cur.y), grid.tileWidth, grid.tileHeight, grid.offset.x, grid.offset.y, grid.scale);
    if (cur.eraser or cur.remover) {
        tintTile(grid, pos, rl.Color.init(243, 139, 168, if (cur.valid) 100 else 40));
        labelAbove(grid, cur.x, cur.y, if (cur.remover) locale.tr("Remove flower + plan", "Remover flor + plano") else locale.tr("Clear plan", "Limpar plano"), 20, C.red, 8, screenW);
        return;
    }
    const brush = cur.brush orelse return;
    const tint: rl.Color = if (!cur.valid) rl.Color.init(243, 139, 168, 120) else if (cur.afford) rl.Color.init(255, 255, 255, 170) else rl.Color.init(255, 255, 255, 110);
    tintTile(grid, pos, rl.Color.init(249, 226, 175, if (cur.valid) 80 else 30));
    if (!cur.occupied) {
        const tex = textures.getFlowerTexture(brush);
        const bob = 1.5 * @sin(time * 3.0) * grid.scale / 3.0;
        const s = 2.0 * grid.scale / 3.0;
        const dw = 32 * s;
        const dst = rl.Rectangle.init(pos.x + (32 * grid.scale - dw) / 2, pos.y + 32 * grid.scale * 0.25 - dw + bob, dw, dw);
        rl.drawTexturePro(tex, rl.Rectangle.init(128, 0, 32, 32), dst, rl.Vector2.init(0, 0), 0, tint);
    }

    var lbuf: [96]u8 = undefined;
    var cbuf: [32]u8 = undefined;
    const name = plant_menu.flowerName(brush);
    const what = if (!cur.valid)
        std.fmt.bufPrintZ(&lbuf, "{s}", .{locale.tr("can't plant here", "não dá para plantar aqui")}) catch name
    else if (cur.occupied)
        std.fmt.bufPrintZ(&lbuf, "{s} · {s}", .{ name, locale.tr("plan (replaces when it dies)", "plano (substitui quando morrer)") }) catch name
    else if (cur.afford)
        std.fmt.bufPrintZ(&lbuf, "{s} · {s} {s}", .{ name, format.formatShort(cur.cost, &cbuf), locale.tr("honey", "de mel") }) catch name
    else
        std.fmt.bufPrintZ(&lbuf, "{s} · {s} ({s})", .{ name, locale.tr("plan only", "só o plano"), format.formatShort(cur.cost, &cbuf) }) catch name;
    const color = if (!cur.valid) C.red else if (cur.afford or cur.occupied) C.yellow else C.peach;
    if (cur.showCard and cur.valid and !cur.occupied) {
        const price = rl.textFormat(locale.tr("%s honey", "%s de mel"), .{format.formatShort(cur.cost, &cbuf).ptr});
        card(name, brush.stats().pollenMul, adjacency.preview(cur.x, cur.y, brush), null, if (cur.afford) price else rl.textFormat(locale.tr("Plan only · %s", "Só o plano · %s"), .{price.ptr}));
    } else labelAbove(grid, cur.x, cur.y, what, 20, color, 20, screenW);
}
