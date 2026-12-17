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

fn card(name: [:0]const u8, base: f32, b: adjacency.Bonus, life: ?f32, status: [:0]const u8, plan: ?Flowers) void {
    const p = @import("../input.zig").pointerPos();
    const scale = @import("../ui_scale.zig");
    const w = 270;
    const count: i32 = @as(i32, @intFromBool(b.cluster)) + @as(i32, @intFromBool(b.pair)) + @as(i32, @intFromBool(b.meadow)) + @as(i32, @intFromBool(b.rings > 0));
    const h: f32 = @floatFromInt(117 + 40 * @as(i32, @intFromBool(plan != null)) + 21 * count + @as(i32, if (life != null) 30 else 0));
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
    if (plan) |species| {
        text.draw(rl.textFormat(tr("Next · %s", "Próxima · %s"), .{plant_menu.flowerName(species).ptr}), r.x + 13, r.y, 14, Palette.green);
        text.draw(tr("Free regrowth once cleared", "Rebrota grátis após a limpeza"), r.x + 13, r.y + 19, 12, Palette.subtext1);
        r.y += 40;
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

/// Returns whether the idle pointer is resting on a spent bloom.
pub fn drawFlower(world: *@import("../ecs/world.zig").World, x: i32, y: i32) bool {
    const e = world.getFlowerAtGrid(x, y) orelse return false;
    const g = world.getFlowerGrowth(e) orelse return false;
    const planned = @import("../meadow_plan.zig").get(x, y);
    if (g.isRotten) {
        const scale = @import("../ui_scale.zig");
        const pointer = input.pointerPos();
        const line = if (input.gamepadActive()) tr("Withered · A to clear", "Murcha · A para limpar") else tr("Withered · Click to clear", "Murcha · Clique para limpar");
        const w: f32 = @max(226, @as(f32, @floatFromInt(text.measure(line, 15))) + 22);
        const box = rl.Rectangle.init(std.math.clamp(pointer.x - w / 2, 8, scale.width() - w - 8), if (pointer.y > 175) pointer.y - 78 else pointer.y + 26, w, if (planned == null) 34 else 54);
        rl.drawRectangleRounded(box, 0.2, 4, Palette.mantle);
        centered(line, box, box.y + 9, Palette.peach);
        if (planned) |species| centered(rl.textFormat(tr("Next · %s", "Próxima · %s"), .{plant_menu.flowerName(species).ptr}), box, box.y + 30, Palette.green);
        return true;
    }
    const pos = world.getGridPosition(e) orelse return false;
    const life = if (world.getLifespan(e)) |l| std.math.clamp(1 - l.totalTimeAlive / @max(0.001, l.timeSpan), 0, 1) else null;
    const name = plant_menu.flowerName(g.flowerType);
    const status = if (g.hasPollen) locale.tr("Ready", "Pronta") else if (g.state < 4) locale.tr("Growing", "Crescendo") else locale.tr("Refilling pollen", "Repondo pólen");
    card(if (g.isSuper) rl.textFormat("SUPER %s", .{name.ptr}) else name, g.pollenMultiplier, adjacency.bonusAt(@intFromFloat(pos.x), @intFromFloat(pos.y)), life, status, planned);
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
    /// Something already grows there (the plan still applies).
    occupied: bool,
    planned: bool,
    cost: f32,
    afford: bool,
};

/// Confirm the tile chosen before the picker opened, independent of pointer position.
pub fn drawReceipt(grid: *const Grid, x: i32, y: i32, flower: Flowers, paid: bool, w: f32) void {
    const name = plant_menu.flowerName(flower);
    const line = if (paid) rl.textFormat(tr("Planted %s · -%.0f honey", "Plantou %s · -%.0f mel"), .{ name.ptr, @as(f64, flower.stats().plantCost) }) else rl.textFormat(tr("Planned %s · Free", "Plano de %s · Grátis"), .{name.ptr});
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
        std.fmt.bufPrintZ(&lbuf, "{s} · {s}", .{ name, locale.tr("Queue · Free when clear", "Grátis ao liberar a célula") }) catch name
    else if (cur.afford)
        std.fmt.bufPrintZ(&lbuf, "{s} · {s} · {s}", .{ name, locale.tr("Plant now", "Plantar agora"), format.formatShort(cur.cost, &cbuf) }) catch name
    else
        std.fmt.bufPrintZ(&lbuf, "{s} · {s} ({s})", .{ name, locale.tr("plan only", "só o plano"), format.formatShort(cur.cost, &cbuf) }) catch name;
    const color = if (!cur.valid) C.red else if (cur.afford or cur.occupied) C.yellow else C.peach;
    if (cur.showCard and cur.valid and !cur.occupied) {
        const price = rl.textFormat(locale.tr("Plant now · %s honey", "Plantar agora · %s de mel"), .{format.formatShort(cur.cost, &cbuf).ptr});
        card(name, brush.stats().pollenMul, adjacency.preview(cur.x, cur.y, brush), null, if (cur.afford) price else rl.textFormat(locale.tr("Plan only · Need %s honey", "Só plano · Custa %s de mel"), .{format.formatShort(cur.cost, &cbuf).ptr}), null);
    } else labelAbove(grid, cur.x, cur.y, what, 20, color, 20, screenW);
}

const input = @import("../input.zig");
const tr = locale.tr;

fn centered(line: [:0]const u8, box: rl.Rectangle, y: f32, color: rl.Color) void {
    var size: i32 = 15;
    while (size > 10 and text.measure(line, size) > @as(i32, @intFromFloat(box.width - 16))) size -= 1;
    text.draw(line, @as(i32, @intFromFloat(box.x + box.width / 2)) - @divFloor(text.measure(line, size), 2), @intFromFloat(y), size, color);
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
            const name = if (tool.remover) tr("Remove flowers", "Remover flores") else if (tool.eraser) tr("Erase plans", "Apagar planos") else plant_menu.flowerName(tool.brush.?);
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
