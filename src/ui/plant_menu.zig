//! Compact "plant a flower" chooser that opens when the player clicks an
//! meadow tile. Eight rows (one per flower type) with sprite, name and
//! cost, plus "Clear plan"; clicking outside or pressing Esc closes it.
//!
//! Picking a type plants it on the tile and arms it as a brush: dragging
//! across the meadow then paints the plan (and plants where honey allows)
//! until a right-click / Esc / B drops the brush.

const rl = @import("raylib");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const input = @import("../input.zig");
const format = @import("../format.zig");
const locale = @import("../localization.zig");
const utils = @import("../utils.zig");
const icons = @import("icons.zig");
const spawners = @import("../spawners.zig");
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;
const Resources = @import("../resources.zig").Resources;

pub const Action = union(enum) {
    none,
    close,
    plant: Flowers,
    /// Arm the eraser: dragging clears planned cells.
    erase,
    clear_here,
    remove_flowers,
};

pub const State = struct {
    open: bool = false,
    // The toolbar opens a palette without a target tile. Choosing a brush
    // here must not plant or clear a cell behind the HUD.
    palette: bool = false,
    focusFirst: bool = false,
    pickerPointer: ?rl.Vector2 = null,
    receipt: ?struct { x: i32, y: i32, flower: Flowers, paid: bool, until: f64 } = null,

    tileX: i32 = 0,
    tileY: i32 = 0,
    /// Armed flower brush (paint the plan / plant on drag).
    brush: ?Flowers = null,
    eraser: bool = false,
    remover: bool = false,
    waitForRelease: bool = false,
    /// Last tile painted this drag, so holding still doesn't re-paint.
    lastPaintX: i32 = -1,
    lastPaintY: i32 = -1,

    pub fn suppressPreview(self: *@This(), pos: rl.Vector2) bool {
        const origin = self.pickerPointer orelse return false;
        if (@abs(origin.x - pos.x) < 2 and @abs(origin.y - pos.y) < 2) return true;
        self.pickerPointer = null;
        return false;
    }

    pub fn openPalette(self: *@This()) void {
        self.openAt(0, 0);
        self.palette = true;
    }

    pub fn openAt(self: *@This(), x: i32, y: i32) void {
        self.receipt = null;
        self.palette = false;
        self.focusFirst = true;
        self.open = true;
        self.lastPaintX = -1;
        self.lastPaintY = -1;
        self.tileX = x;
        self.tileY = y;
    }

    pub fn brushActive(self: *const @This()) bool {
        return self.brush != null or self.eraser or self.remover;
    }

    pub fn dropBrush(self: *@This()) void {
        self.pickerPointer = null;
        self.brush = null;
        self.eraser = false;
        self.remover = false;
        self.waitForRelease = false;
        self.lastPaintX = -1;
        self.lastPaintY = -1;
    }
};

pub const Context = struct {
    screenWidth: f32,
    screenHeight: f32,
    gridOffset: rl.Vector2,
    gridScale: f32,
    resources: *const Resources,
    textures: *const Textures,
    occupied: bool = false,
    removalUnlocked: bool = false,
};

const ROW_H: f32 = 44;
const PANEL_W: f32 = 280;
const PAD: f32 = 8;
/// Garden planning is available in normal play.
pub var planningEnabled: bool = true;

const Entry = struct { flower: Flowers, cost: f32 };
const ENTRIES = [_]Entry{
    .{ .flower = .dandelion, .cost = spawners.FLOWER_COSTS.dandelion },
    .{ .flower = .rose, .cost = spawners.FLOWER_COSTS.rose },
    .{ .flower = .tulip, .cost = spawners.FLOWER_COSTS.tulip },
    .{ .flower = .pink_tulip, .cost = Flowers.pink_tulip.stats().plantCost },
    .{ .flower = .poppy, .cost = Flowers.poppy.stats().plantCost },
    .{ .flower = .hyacinth, .cost = Flowers.hyacinth.stats().plantCost },
    .{ .flower = .red_tulip, .cost = Flowers.red_tulip.stats().plantCost },
    .{ .flower = .iris, .cost = Flowers.iris.stats().plantCost },
};

pub fn flowerName(f: Flowers) [:0]const u8 {
    return switch (f) {
        .rose => locale.tr("Rose", "Rosa"),
        .tulip => locale.tr("Tulip", "Tulipa"),
        .dandelion => locale.tr("Dandelion", "Dente-de-leão"),
        .pink_tulip => locale.tr("Pink Tulip", "Tulipa Rosa"),
        .poppy => locale.tr("Poppy", "Papoula"),
        .hyacinth => locale.tr("Hyacinth", "Jacinto"),
        .red_tulip => locale.tr("Red Tulip", "Tulipa Vermelha"),
        .iris => locale.tr("Iris", "Íris"),
    };
}

/// One-line niche per type so the choice is visible (#71); numbers live in
/// components.FlowerType.stats.
fn flowerHint(f: Flowers) [:0]const u8 {
    return switch (f) {
        .rose => locale.tr("balanced", "equilibrada"),
        .tulip => locale.tr("rich pollen · slow · lasting", "muito pólen · lenta · duradoura"),
        .dandelion => locale.tr("light pollen · quick · brief", "pouco pólen · rápida · breve"),
        .pink_tulip => locale.tr("quick · light pollen", "rápida · pouco pólen"),
        .poppy => locale.tr("rich pollen · brief", "muito pólen · breve"),
        .hyacinth => locale.tr("steady pollen · lasting", "pólen constante · duradoura"),
        .red_tulip => locale.tr("rich pollen · slow", "muito pólen · lenta"),
        .iris => locale.tr("richest pollen · slowest", "mais pólen · mais lenta"),
    };
}

/// Draw the menu anchored under its tile and return what the player did.
pub fn draw(state: *State, ctx: Context) Action {
    const C = theme.CatppuccinMocha.Color;
    const ERASE_H: f32 = 30;
    const HINT_H: f32 = 16;
    const plan = if (state.palette) null else @import("../meadow_plan.zig").get(state.tileX, state.tileY);
    const header: f32 = if (plan != null or ctx.occupied) 48 else 24;
    const panelH: f32 = PAD * 2 + header + ROW_H * ENTRIES.len + (if (planningEnabled) ERASE_H * 2 + HINT_H else 0);

    // Anchor just below the tile's diamond, clamped to the screen.
    const tilePos = utils.isoToXY(@floatFromInt(state.tileX), @floatFromInt(state.tileY), 32, 32, ctx.gridOffset.x, ctx.gridOffset.y, ctx.gridScale);
    var px = if (state.palette) (ctx.screenWidth - PANEL_W) / 2 else tilePos.x + 16 * ctx.gridScale - PANEL_W / 2;
    var py = if (state.palette) (ctx.screenHeight - panelH) / 2 else tilePos.y + 16 * ctx.gridScale + 6;
    px = @max(8, @min(px, ctx.screenWidth - PANEL_W - 8));
    py = @max(8, @min(py, ctx.screenHeight - panelH - 8));
    const panel = rl.Rectangle.init(px, py, PANEL_W, panelH);

    rl.drawRectangleRounded(panel, 0.12, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(panel, 0.12, 6, 2, C.green);
    const title = if (state.palette) locale.tr("Choose a brush", "Escolha um pincel") else if (plan) |species| rl.textFormat(locale.tr("Plan · %s", "Plano · %s"), .{flowerName(species).ptr}) else if (ctx.occupied) locale.tr("Queue replacement", "Agendar troca") else locale.tr("Plant", "Plantar");
    text.draw(title, @intFromFloat(px + PAD + 2), @intFromFloat(py + PAD), 17, C.green);
    if (header > 24) {
        const detail = if (ctx.occupied) locale.tr("Free regrowth once cleared", "Rebrota grátis após a limpeza") else locale.tr("Pay now or wait for free growth", "Pague agora ou espere de graça");
        text.draw(detail, @intFromFloat(px + PAD + 2), @intFromFloat(py + PAD + 23), 12, C.text);
    }

    if (state.focusFirst) {
        input.warpCursor(rl.Vector2.init(px + PANEL_W / 2, py + PAD + header + ROW_H / 2));
        state.focusFirst = false;
    }
    const mouse = input.pointerPos();
    const clicked = input.confirmPressed();
    var action: Action = .none;

    for (ENTRIES, 0..) |entry, i| {
        const ry = py + PAD + header + ROW_H * @as(f32, @floatFromInt(i));
        const row = rl.Rectangle.init(px + PAD, ry, PANEL_W - PAD * 2, ROW_H - 4);
        input.registerHotspot(row);
        const afford = ctx.occupied or ctx.resources.honey >= entry.cost;
        const hovered = rl.checkCollisionPointRec(mouse, row);

        rl.drawRectangleRounded(row, 0.25, 4, if (hovered and afford) C.surface1 else C.surface0);
        rl.drawRectangleRoundedLinesEx(row, 0.25, 4, 1, if (hovered and afford) C.green else C.surface2);

        // Grown-stage sprite (frame 4) as the icon.
        const tex = ctx.textures.getFlowerTexture(entry.flower);
        const src = rl.Rectangle.init(4 * 32, 0, 32, 32);
        const iconS: f32 = 30;
        const dst = rl.Rectangle.init(row.x + 6, row.y + (row.height - iconS) / 2, iconS, iconS);
        rl.drawTexturePro(tex, src, dst, rl.Vector2.init(0, 0), 0, if (afford) rl.Color.white else C.overlay0);

        text.draw(flowerName(entry.flower), @intFromFloat(row.x + 44), @intFromFloat(row.y + 5), 16, if (afford) C.text else C.overlay0);
        text.draw(if (ctx.occupied) (if (plan == entry.flower) locale.tr("Current plan", "Plano atual") else if (plan != null) locale.tr("Replace plan", "Trocar plano") else locale.tr("Queue for free", "Agendar grátis")) else if (!afford) locale.tr("Plan only · Need honey", "Só plano · Falta mel") else if (hovered and state.palette) locale.tr("Select brush", "Escolher pincel") else if (hovered) locale.tr("Plant now", "Plantar agora") else flowerHint(entry.flower), @intFromFloat(row.x + 44), @intFromFloat(row.y + 24), 11, if (afford) C.subtext0 else C.overlay0);

        var cbuf: [32]u8 = undefined;
        const cstr = format.formatShort(entry.cost, &cbuf);
        const costLabel = if (ctx.occupied) locale.tr("Free", "Grátis") else rl.textFormat("%s", .{cstr.ptr});
        const cw: f32 = @floatFromInt(text.measure(costLabel, 15));
        const dropR: f32 = 4.5;
        const cx = row.x + row.width - cw - 10;
        if (!ctx.occupied) icons.drawHoneyDrop(cx - dropR - 5, row.y + row.height / 2 + dropR * 0.65, dropR, if (afford) C.yellow else C.overlay0);
        text.draw(costLabel, @intFromFloat(cx), @intFromFloat(row.y + 12), 15, if (afford) C.yellow else C.overlay0);

        if (clicked and hovered and (afford or planningEnabled)) action = .{ .plant = entry.flower };
    }

    if (planningEnabled) {
        // "Clear plan" eraser row.
        const ey = py + PAD + header + ROW_H * ENTRIES.len;
        const erow = rl.Rectangle.init(px + PAD, ey, PANEL_W - PAD * 2, ERASE_H - 4);
        input.registerHotspot(erow);
        const ehov = rl.checkCollisionPointRec(mouse, erow);
        rl.drawRectangleRounded(erow, 0.25, 4, if (ehov) C.surface1 else C.surface0);
        rl.drawRectangleRoundedLinesEx(erow, 0.25, 4, 1, if (ehov) C.red else C.surface2);
        const elabel = if (plan != null) locale.tr("Clear this plan", "Apagar este plano") else locale.tr("Clear plan (eraser)", "Limpar plano (borracha)");
        text.draw(elabel, @intFromFloat(erow.x + 10), @intFromFloat(erow.y + 5), 14, if (ehov) C.red else C.subtext1);
        if (clicked and ehov) action = if (plan != null) .clear_here else .erase;

        const removeRow = rl.Rectangle.init(px + PAD, ey + ERASE_H, PANEL_W - PAD * 2, ERASE_H - 4);
        if (ctx.removalUnlocked) input.registerHotspot(removeRow);
        const removeHover = ctx.removalUnlocked and rl.checkCollisionPointRec(mouse, removeRow);
        rl.drawRectangleRounded(removeRow, 0.25, 4, if (removeHover) C.surface1 else C.surface0);
        rl.drawRectangleRoundedLinesEx(removeRow, 0.25, 4, 1, if (removeHover) C.red else C.surface2);
        const removalLabel = if (ctx.removalUnlocked) locale.tr("Remove flowers + plans", "Remover flores + planos") else locale.tr("Removal Brush · Research", "Pincel de Remoção · Pesquisa");
        text.draw(removalLabel, @intFromFloat(removeRow.x + 10), @intFromFloat(removeRow.y + 5), 14, if (removeHover) C.red else if (ctx.removalUnlocked) C.peach else C.overlay0);
        if (clicked and removeHover) action = .remove_flowers;

        // Brush hint.
        const hint = if (input.gamepadActive()) locale.tr("Hold A: use brush · B: stop", "Segure A: usar pincel · B: sair") else locale.tr("Drag: use brush · Esc: stop", "Arraste: usar pincel · Esc: sair");
        text.draw(hint, @intFromFloat(px + PAD + 2), @intFromFloat(ey + ERASE_H * 2 - 2), 11, C.overlay1);
    }

    // Click anywhere outside the panel closes it.
    if (clicked and action == .none and !rl.checkCollisionPointRec(mouse, panel)) action = .close;
    return action;
}

test "picker hover waits for intentional movement and stays active on return" {
    var tool: State = .{ .pickerPointer = .{ .x = 24, .y = 80 } };
    try @import("std").testing.expect(tool.suppressPreview(.{ .x = 24, .y = 80 }));
    try @import("std").testing.expect(!tool.suppressPreview(.{ .x = 27, .y = 80 }));
    try @import("std").testing.expect(!tool.suppressPreview(.{ .x = 24, .y = 80 }));
}

test "shop palette has no target and a later tile selection restores planting" {
    var state = State{};
    state.openPalette();
    try @import("std").testing.expect(state.palette and state.open and !state.brushActive());
    state.openAt(5, 6);
    try @import("std").testing.expect(!state.palette and state.tileX == 5 and state.tileY == 6);
}
