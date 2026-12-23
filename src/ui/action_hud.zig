//! Overlay action HUD that replaced the shop side panel: the meadow gets the
//! full window, and the controls float over it, cursor-first.
//!
//! - Bottom-left: boxed vertical bee purchases. Each
//!   row preserves its d-pad direction; the quantity button shows and
//!   cycles the buy quantity (x1/x10/x25, also LB/RB).
//! - Below the bees: boxed upgrade-tree button (Y / T).
//! - Top-right: Instant Grow, Prestige and Discoveries.
//!
//! Every element registers an input block region so clicks on it never fall
//! through to the meadow (camera drag / tile clicks).

const rl = @import("raylib");
const paint_color = @import("../color.zig");
const reporters = @import("reporters.zig");
const std = @import("std");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const format = @import("../format.zig");
const locale = @import("../localization.zig");
const icons = @import("icons.zig");
const prompt_icons = @import("prompt_icons.zig");
const input = @import("../input.zig");
const spawners = @import("../spawners.zig");
const bee_ai_system = @import("../ecs/systems/bee_ai_system.zig");
const upgrade_tree = @import("../upgrade_tree.zig");
const prestige_mod = @import("../prestige.zig");
const actions = @import("../actions.zig");
const Textures = @import("../textures.zig").Textures;
const Resources = @import("../resources.zig").Resources;

/// The shop and the toolbar warn at this many bees or fewer.
pub const FEW_BEES = 3;

pub const Context = struct {
    calendar: *const @import("../almanac.zig").State,
    screenWidth: f32,
    screenHeight: f32,
    resources: *const Resources,
    // Owned bees per type, indexed by @intFromEnum(components.BeeType).
    beeTypeCounts: [4]usize,
    affordable: usize,
    treeState: *const upgrade_tree.State,
    prestige: *const prestige_mod.PrestigeState,
    textures: *const Textures,
    prestigeCostMul: f32,
    /// Unlocked / total achievements, for the Discoveries row.
    discoveries: usize,
    discoveriesTotal: usize,
    // False while a modal (tree, pause, prestige) covers the HUD: it still
    // draws underneath, but must not react to clicks aimed at the modal —
    // the tree's Close button sits on the same corner as the tree button.
    inputEnabled: bool = true,
    compact: bool = false,
    busyFooter: bool = false,
    previewNews: bool = false,
};

pub const Action = union(enum) {
    none,
    open_tree,
    toggle_shop,
    open_garden,
    open_book,
    open_paper,
    pause,
    buy_storage,
    open_prestige,
    open_discoveries,
    buy: struct { action: actions.BuyAction, qty: u32 },
};

/// Bee buy quantity, cycled by the quantity button or LB/RB (persists
/// for the session). Holding Shift while buying still bulk-buys x10+.
/// The x50/x100/x500/x1000 steps unlock via the Bulk Order tree node, one
/// per level; the Royal Shop's Wholesale Contract adds one more step per
/// level on top of that (x5000 ... x100000 with both maxed), and being a
/// prestige perk it survives every run.
pub const BUY_QTYS = [_]u32{ 1, 10, 25, 50, 100, 500, 1000, 5000, 10000, 50000, 100000 };
pub const BASE_QTY_COUNT: usize = 3;
/// Steps reachable from the tree alone (base + Bulk Order levels).
pub const TREE_QTY_COUNT: usize = 7;
var treeTier: u16 = 0;
var shopTier: u16 = 0;
var unlockedQtyCount: usize = BASE_QTY_COUNT;
var buyQtyIndex: usize = 0;

/// Sync the unlocked quantity steps with the Bulk Order node level
/// (purchase, load, and run reset all funnel through here).
pub fn setBulkTier(level: u16) void {
    treeTier = level;
    refreshUnlocked();
}

/// Sync with the Wholesale Contract shop level (purchase, load, run start).
pub fn setShopTier(level: u16) void {
    shopTier = level;
    refreshUnlocked();
}

fn refreshUnlocked() void {
    unlockedQtyCount = unlockedCountFor(treeTier, shopTier);
    if (buyQtyIndex >= unlockedQtyCount) buyQtyIndex = 0;
}

fn unlockedCountFor(tree: u16, shop: u16) usize {
    return @min(BUY_QTYS.len, BASE_QTY_COUNT + @as(usize, tree) + @as(usize, shop));
}

/// Largest quantity step available at the current tree level with `shop`
/// Wholesale Contract levels (the shop's "Now / Next" line).
pub fn topQtyWithShopLevel(shop: u16) u32 {
    return BUY_QTYS[unlockedCountFor(treeTier, shop) - 1];
}

/// Quantity label: "x1000", "x10K", "x100K" — keeps the biggest steps
/// readable on the quantity button.
pub fn qtyLabel(qty: u32, buf: []u8) [:0]const u8 {
    if (qty >= 10_000) return std.fmt.bufPrintZ(buf, "x{d}K", .{qty / 1000}) catch "x?";
    return std.fmt.bufPrintZ(buf, "x{d}", .{qty}) catch "x?";
}

test "quantity steps: tree and shop levels stack, capped at the table" {
    try std.testing.expectEqual(@as(usize, 3), unlockedCountFor(0, 0));
    try std.testing.expectEqual(@as(usize, 7), unlockedCountFor(4, 0));
    try std.testing.expectEqual(@as(usize, 7), unlockedCountFor(0, 4));
    try std.testing.expectEqual(BUY_QTYS.len, unlockedCountFor(4, 4));
    try std.testing.expectEqual(BUY_QTYS.len, unlockedCountFor(9, 9));
    var buf: [16]u8 = undefined;
    try std.testing.expectEqualStrings("x1000", qtyLabel(1000, &buf));
    try std.testing.expectEqualStrings("x5000", qtyLabel(5000, &buf));
    try std.testing.expectEqualStrings("x100K", qtyLabel(100000, &buf));
}

pub fn buyQty() u32 {
    return BUY_QTYS[buyQtyIndex];
}

/// Quantity a purchase should use right now: the selected qty, with Shift
/// held forcing at least x10. Shared by the bee rows and the d-pad /
/// number-key quick buys so every buy path honors the selector.
pub fn effectiveBuyQty() u32 {
    const shift = rl.isKeyDown(rl.KeyboardKey.left_shift) or rl.isKeyDown(rl.KeyboardKey.right_shift);
    return if (shift) @max(buyQty(), 10) else buyQty();
}

/// Step the quantity selection (center button click / gamepad LB/RB).
pub fn cycleBuyQty(delta: i32) void {
    const n: i32 = @intCast(unlockedQtyCount);
    buyQtyIndex = @intCast(@mod(@as(i32, @intCast(buyQtyIndex)) + delta, n));
}

const MARGIN: f32 = 14;
/// Prompt icons draw at 32px (2x the 16px tiles) — crisp and readable.
const PROMPT: f32 = 32;
/// Successful-buy glow duration per slot.
const FLASH_TIME: f32 = 0.3;

var slotFlash: [4]f32 = @splat(0);

/// Queen's Count: burst on a slot when its type just crossed a milestone.
const MILESTONE_FLASH_TIME: f32 = 0.9;
var milestoneFlash: [4]f32 = @splat(0);

pub fn flashMilestone(index: usize) void {
    if (index < milestoneFlash.len) milestoneFlash[index] = MILESTONE_FLASH_TIME;
}

/// Trigger the buy glow on a bee row (0 worker, 1 swift, 2 efficient,
/// 3 gardener). Also called from game.zig for d-pad/number quick buys.
pub fn flashSlot(index: usize) void {
    if (index < slotFlash.len) slotFlash[index] = FLASH_TIME;
}

const SlotSpec = struct {
    beeIndex: usize,
    buyAction: actions.BuyAction,
    cost: f32,
    accent: rl.Color,
    dpad: prompt_icons.Icon,
    unlocked: bool,
};

pub fn draw(ctx: Context) Action {
    var action = drawShop(ctx, MARGIN, 0);
    const mouse = input.pointerPos();
    drawTreeButton(ctx, mouse, &action);
    drawPassives(ctx, mouse, &action);
    return action;
}

pub fn drawShop(ctx: Context, left: f32, slide: f32) Action {
    var action: Action = .none;
    const dt = rl.getFrameTime();
    for (&slotFlash) |*f| f.* = @max(0, f.* - dt);
    for (&milestoneFlash) |*f| f.* = @max(0, f.* - dt);
    drawBeeColumn(ctx, input.pointerPos(), &action, left, slide);
    return action;
}

fn shopHeight(rows: usize, screenH: f32) f32 {
    const count: f32 = @floatFromInt(rows);
    return std.math.clamp(screenH - MARGIN - 62 - 152, 96 + 48 * count, 96 + 56 * count);
}

test "shop grows with available roles and clears the live vote" {
    try std.testing.expectEqual(@as(f32, 152), shopHeight(1, 800));
    for (1..5) |rows| {
        for ([_]f32{ 520, 600, 800 }) |h| {
            try std.testing.expect(h - MARGIN - 62 - shopHeight(rows, h) >= 144);
        }
    }
}

var hoverSlot: ?usize = null;
var hoverFor: f32 = 0;

fn drawBeeColumn(ctx: Context, mouse: rl.Vector2, out: *Action, ox: f32, slide: f32) void {
    const C = theme.Ui;
    const specs = [_]SlotSpec{
        .{ .beeIndex = 0, .buyAction = .buy_worker_bee, .cost = spawners.BEE_TYPE_COSTS.get(.worker), .accent = C.text, .dpad = .dpad_up, .unlocked = true },
        .{ .beeIndex = 1, .buyAction = .buy_swift_bee, .cost = spawners.BEE_TYPE_COSTS.get(.swift), .accent = C.blue, .dpad = .dpad_left, .unlocked = ctx.treeState.hasEffect(.bee_unlock_swift) },
        .{ .beeIndex = 2, .buyAction = .buy_efficient_bee, .cost = spawners.BEE_TYPE_COSTS.get(.efficient), .accent = C.green, .dpad = .dpad_right, .unlocked = ctx.treeState.hasEffect(.bee_unlock_efficient) },
        .{ .beeIndex = 3, .buyAction = .buy_gardener_bee, .cost = spawners.BEE_TYPE_COSTS.get(.gardener), .accent = C.pink, .dpad = .dpad_down, .unlocked = ctx.treeState.hasEffect(.bee_unlock_gardener) },
    };
    const names = [_][:0]const u8{ locale.tr("Worker", "Operária"), locale.tr("Swift", "Veloz"), locale.tr("Efficient", "Eficiente"), locale.tr("Gardener", "Jardineira") };
    var rows: usize = 0;
    for (specs) |spec| rows += @intFromBool(spec.unlocked);
    const panelH = shopHeight(rows, ctx.screenHeight);
    const pitch = (panelH - 96) / @as(f32, @floatFromInt(rows));
    const oy = ctx.screenHeight - MARGIN - 62 - panelH + slide;
    const panel = rl.Rectangle.init(ox, oy, 228, panelH);
    input.registerBlock(panel);
    rl.drawRectangleRounded(panel, 0.08, 6, withAlpha(C.mantle, 235));
    rl.drawRectangleRoundedLinesEx(panel, 0.08, 6, 1, C.surface1);
    const low = @as(u64, ctx.beeTypeCounts[0]) + ctx.beeTypeCounts[1] + ctx.beeTypeCounts[2] + ctx.beeTypeCounts[3] <= FEW_BEES;
    text.draw(if (low) locale.tr("Low crew · Hire bees", "Poucas abelhas") else locale.tr("Buy bees", "Comprar abelhas"), @intFromFloat(ox + 12), @intFromFloat(oy + 12), if (low) 16 else 22, if (low) C.peach else C.yellow);

    var hoveredSpec: ?SlotSpec = null;
    var row: f32 = 0;
    const qty = effectiveBuyQty();
    for (specs, 0..) |spec, i| {
        if (!spec.unlocked) continue;
        const bee_type: @import("../ecs/components.zig").BeeType = @enumFromInt(i);
        const rect = rl.Rectangle.init(ox + 8, oy + 44 + row * pitch, 212, pitch - 4);
        row += 1;
        if (ctx.inputEnabled) input.registerHotspot(rect);
        const hovered = ctx.inputEnabled and rl.checkCollisionPointRec(mouse, rect);
        const cost = spec.cost * @as(f32, @floatFromInt(qty));
        const afford = ctx.resources.honey >= cost;
        rl.drawRectangleRounded(rect, 0.12, 6, if (hovered) C.surface1 else C.surface0);
        if (slotFlash[i] > 0 or milestoneFlash[i] > 0) rl.drawRectangleRoundedLinesEx(rect, 0.12, 6, 2, C.yellow);
        rl.drawTexturePro(ctx.textures.bee, rl.Rectangle.init(0, 0, 32, 32), rl.Rectangle.init(rect.x + 2, rect.y + 2, 46, 46), rl.Vector2.init(0, 0), 0, bee_type.getColor());
        text.draw(names[i], @intFromFloat(rect.x + 48), @intFromFloat(rect.y + 6), 18, spec.accent);
        var cb: [32]u8 = undefined;
        const label = format.formatShort(cost, &cb);
        icons.drawHoneyDrop(rect.x + 53, rect.y + 37, 4, if (afford) C.honey else C.overlay0);
        text.draw(label, @intFromFloat(rect.x + 62), @intFromFloat(rect.y + 28), 16, if (afford) C.yellow else C.subtext0);
        var ownedBuf: [32]u8 = undefined;
        const owned = format.formatShort(@floatFromInt(ctx.beeTypeCounts[i]), &ownedBuf);
        const count = rl.textFormat("x%s", .{owned.ptr});
        text.draw(count, @as(i32, @intFromFloat(rect.x + rect.width - 10)) - text.measure(count, 14), @intFromFloat(rect.y + 32), 14, C.subtext1);
        prompt_icons.draw(if (input.gamepadActive()) spec.dpad else prompt_icons.numberKey(i), rect.x + rect.width - 30, rect.y + 4, 24);
        if (hovered) hoveredSpec = spec;
        if (hovered and afford and input.confirmPressed()) {
            input.consumeConfirm();
            flashSlot(i);
            out.* = .{ .buy = .{ .action = spec.buyAction, .qty = qty } };
        }
    }
    const qtyRect = rl.Rectangle.init(ox + 8, oy + panelH - 48, 212, 38);
    if (ctx.inputEnabled) input.registerHotspot(qtyRect);
    const hovered = ctx.inputEnabled and rl.checkCollisionPointRec(mouse, qtyRect);
    rl.drawRectangleRounded(qtyRect, 0.16, 6, if (hovered) C.surface1 else C.base);
    var qbuf: [16]u8 = undefined;
    text.draw(qtyLabel(buyQty(), &qbuf), @intFromFloat(qtyRect.x + 12), @intFromFloat(qtyRect.y + 9), 20, C.yellow);
    if (input.gamepadActive()) {
        prompt_icons.draw(.pad_lb, qtyRect.x + 150, qtyRect.y + 6, 24);
        prompt_icons.draw(.pad_rb, qtyRect.x + 180, qtyRect.y + 6, 24);
    } else prompt_icons.draw(.key_tab, qtyRect.x + 178, qtyRect.y + 6, 24);
    if (hovered and input.confirmPressed()) {
        input.consumeConfirm();
        cycleBuyQty(1);
    }
    if (hoveredSpec) |spec| {
        hoverFor = if (hoverSlot == spec.beeIndex) hoverFor + rl.getFrameTime() else 0;
        hoverSlot = spec.beeIndex;
        if (hoverFor >= 0.28) drawBeeDetails(ctx, spec, ox + 236, @min(oy + 44, ctx.screenHeight - (if (ctx.compact) @as(f32, 244) else 178)), out);
    } else hoverSlot = null;
}

fn drawTreeButton(ctx: Context, mouse: rl.Vector2, out: *Action) void {
    const C = theme.Ui;
    const rect = rl.Rectangle.init(MARGIN, ctx.screenHeight - MARGIN - 52, 228, 52);
    input.registerBlock(rect);
    if (ctx.inputEnabled) input.registerHotspot(rect);
    const hovered = ctx.inputEnabled and rl.checkCollisionPointRec(mouse, rect);
    rl.drawRectangleRounded(rect, 0.12, 6, if (hovered) C.surface1 else C.mantle);
    rl.drawRectangleRoundedLinesEx(rect, 0.12, 6, 1, if (hovered) C.mauve else C.surface1);
    prompt_icons.draw(if (input.gamepadActive()) .pad_y else .key_t, rect.x + 8, rect.y + 12, 28);
    text.draw(locale.tr("Research", "Pesquisa"), @intFromFloat(rect.x + 42), @intFromFloat(rect.y + 17), 20, C.mauve);
    const affordable = ctx.affordable;
    if (affordable > 0) {
        const badge = rl.Rectangle.init(rect.x + rect.width - 38, rect.y + 14, 30, 24);
        rl.drawRectangleRec(badge, C.honey);
        const label = rl.textFormat("%d", .{@as(c_int, @intCast(affordable))});
        text.draw(label, @intFromFloat(badge.x + (30 - @as(f32, @floatFromInt(text.measure(label, 16)))) / 2), @intFromFloat(badge.y + 4), 16, C.onHoney);
    }
    if (hovered and input.confirmPressed()) {
        input.consumeConfirm();
        out.* = .open_tree;
    }
}

pub const statusWidth: f32 = 250;

fn drawPassives(ctx: Context, mouse: rl.Vector2, out: *Action) void {
    const C = theme.Ui;
    const w: f32 = statusWidth;
    const h: f32 = 34;
    const x: f32 = ctx.screenWidth - w - 12;
    var y: f32 = 12;

    if (ctx.treeState.hasEffect(.growth_boost_unlock)) {
        const ready = ctx.resources.canUseGrowthBoost();
        const label = if (ready)
            locale.tr("Instant Grow: ready", "Crescer inst.: pronto")
        else
            rl.textFormat(locale.tr("Instant Grow: %.1fs", "Crescer inst.: %.1fs"), .{ctx.resources.growthBoostCooldown});
        drawPassiveRow(x, y, w, h, label, ready, 1.0 - ctx.resources.getCooldownPercent(), C.green);
        y += h + 6;
    }

    if (ctx.prestige.hasUnlockedPrestige) {
        const rect = rl.Rectangle.init(x, y, w, h);
        input.registerBlock(rect);
        if (ctx.inputEnabled) input.registerHotspot(rect);
        const hovered = rl.checkCollisionPointRec(mouse, rect);
        rl.drawRectangleRounded(rect, 0.4, 6, withAlpha(if (hovered) C.surface1 else C.surface0, 225));
        rl.drawRectangleRoundedLinesEx(rect, 0.4, 6, if (hovered) 2 else 1, if (hovered) C.pink else C.mauve);
        // crown-ish dots
        const cx = @as(i32, @intFromFloat(x + 16));
        const cy = @as(i32, @intFromFloat(y + h / 2));
        rl.drawCircle(cx - 6, cy + 2, 3, C.mauve);
        rl.drawCircle(cx, cy - 3, 3.5, C.pink);
        rl.drawCircle(cx + 6, cy + 2, 3, C.mauve);
        // Spendable jelly (what the shop reads) and the short-formatted
        // multiplier, which runs into the millions after a few prestiges.
        var jbuf: [32]u8 = undefined;
        var mbuf: [32]u8 = undefined;
        const jstr = format.formatShort(@floatFromInt(ctx.prestige.availableJelly()), &jbuf);
        const mul = ctx.prestige.globalMul();
        const mstr = if (mul < 1000.0) (std.fmt.bufPrintZ(&mbuf, "{d:.2}", .{mul}) catch "?") else format.formatShort(mul, &mbuf);
        const label = rl.textFormat(locale.tr("Prestige  RJ %s · x%s", "Prestígio  GR %s · x%s"), .{ jstr.ptr, mstr.ptr });
        text.draw(label, @intFromFloat(x + 32), @intFromFloat(y + 8), 16, if (hovered) C.pink else C.subtext1);
        if (ctx.inputEnabled and hovered and input.confirmPressed()) {
            input.consumeConfirm();
            out.* = .open_prestige;
        }
        y += h + 6;
    }

    // Discoveries: the achievement book (also on B).
    {
        const rect = rl.Rectangle.init(x, y, w, h);
        input.registerBlock(rect);
        if (ctx.inputEnabled) input.registerHotspot(rect);
        const hovered = rl.checkCollisionPointRec(mouse, rect);
        rl.drawRectangleRounded(rect, 0.4, 6, withAlpha(if (hovered) C.surface1 else C.surface0, 225));
        rl.drawRectangleRoundedLinesEx(rect, 0.4, 6, if (hovered) 2 else 1, if (hovered) C.yellow else C.surface1);
        // Little book: two pages and a spine.
        const bx = x + 16;
        const by = y + h / 2;
        const page = if (hovered) C.yellow else C.subtext0;
        rl.drawRectangleRounded(rl.Rectangle.init(bx - 8, by - 6, 7, 12), 0.3, 4, page);
        rl.drawRectangleRounded(rl.Rectangle.init(bx + 1, by - 6, 7, 12), 0.3, 4, page);
        rl.drawRectangleRec(rl.Rectangle.init(bx - 1, by - 7, 2, 14), C.mantle);
        const label = rl.textFormat(locale.tr("Discoveries  %d/%d", "Descobertas  %d/%d"), .{ @as(c_int, @intCast(ctx.discoveries)), @as(c_int, @intCast(ctx.discoveriesTotal)) });
        text.draw(label, @intFromFloat(x + 32), @intFromFloat(y + 8), 16, if (hovered) C.yellow else C.subtext1);
        if (ctx.inputEnabled and hovered and input.confirmPressed()) {
            input.consumeConfirm();
            out.* = .open_discoveries;
        }
    }
}

fn drawPassiveRow(x: f32, y: f32, w: f32, h: f32, label: [:0]const u8, ready: bool, fill: f32, accent: rl.Color) void {
    const C = theme.Ui;
    const rect = rl.Rectangle.init(x, y, w, h);
    input.registerBlock(rect);
    rl.drawRectangleRounded(rect, 0.4, 6, withAlpha(C.surface0, 225));
    const fillW = (w - 6) * std.math.clamp(fill, 0, 1);
    if (fillW > 1) {
        const fillColor = if (ready) rl.Color.init(accent.r, accent.g, accent.b, 60) else rl.Color.init(88, 91, 112, 70);
        rl.drawRectangleRounded(rl.Rectangle.init(x + 3, y + 3, fillW, h - 6), 0.4, 6, fillColor);
    }
    rl.drawRectangleRoundedLinesEx(rect, 0.4, 6, 1, if (ready) accent else C.surface1);
    const midY = y + h / 2;
    const iconColor = if (ready) accent else C.overlay1;
    icons.drawSprout(x + 16, midY + 8, 16, iconColor);
    text.draw(label, @intFromFloat(x + 32), @intFromFloat(y + 8), 16, if (ready) accent else C.subtext1);
}

fn withAlpha(c: rl.Color, a: u8) rl.Color {
    return rl.Color.init(c.r, c.g, c.b, a);
}

/// Outline color for HUD text floating over the meadow.
const OUTLINE = @import("hud.zig").OUTLINE;

fn drawBeeDetails(ctx: Context, spec: SlotSpec, x: f32, y: f32, out: *Action) void {
    const C = theme.Ui;
    const names = [_][:0]const u8{ locale.tr("Worker", "Operária"), locale.tr("Swift", "Veloz"), locale.tr("Efficient", "Eficiente"), locale.tr("Gardener", "Jardineira") };
    const roles = [_][:0]const u8{ locale.tr("Collects pollen", "Coleta pólen"), locale.tr("Flies twice as fast", "Voa duas vezes mais rápido"), locale.tr("Collects twice as fast", "Coleta duas vezes mais rápido"), locale.tr("Collects and plants flowers", "Coleta e planta flores") };
    const rect = rl.Rectangle.init(x, @max(110, y), 290, 162);
    input.registerBlock(rect);
    rl.drawRectangleRounded(rect, 0.12, 6, withAlpha(C.mantle, 245));
    rl.drawRectangleRoundedLinesEx(rect, 0.12, 6, 1, spec.accent);
    const ix: i32 = @intFromFloat(rect.x + 12);
    const iy: i32 = @intFromFloat(rect.y + 10);
    text.draw(names[spec.beeIndex], ix, iy, 22, spec.accent);
    text.draw(roles[spec.beeIndex], ix, iy + 26, 16, C.subtext1);
    const cost = spec.cost * @as(f32, @floatFromInt(effectiveBuyQty()));
    var costBuf: [32]u8 = undefined;
    const costText = format.formatShort(cost, &costBuf);
    text.draw(rl.textFormat(locale.tr("Buy x%d · %s honey", "Comprar x%d · %s mel"), .{ @as(c_int, @intCast(effectiveBuyQty())), costText.ptr }), ix, iy + 49, 17, C.yellow);
    var ownedBuf: [32]u8 = undefined;
    var nextBuf: [32]u8 = undefined;
    const owned = ctx.beeTypeCounts[spec.beeIndex];
    const own = format.formatShort(@floatFromInt(owned), &ownedBuf);
    const next = format.formatShort(@floatFromInt(bee_ai_system.nextMilestone(owned)), &nextBuf);
    const label = if (bee_ai_system.milestonesUnlocked)
        rl.textFormat(locale.tr("Owned %s · next milestone %s", "Possui %s · próxima meta %s"), .{ own.ptr, next.ptr })
    else
        rl.textFormat(locale.tr("Owned %s", "Possui %s"), .{own.ptr});
    text.draw(label, ix, iy + 72, 15, C.subtext0);
    const span = rl.textFormat(locale.tr("Lifespan %.0f-%.0fs · Bee Vitality", "Vida %.0f-%.0fs · Vitalidade"), .{ @as(f64, spawners.beeLifespanMul * @as(f32, spawners.BEE_LIFESPAN_MIN_S)), @as(f64, spawners.beeLifespanMul * @as(f32, spawners.BEE_LIFESPAN_MAX_S)) });
    text.draw(span, ix, iy + 94, 13, C.sky);
    if (ctx.resources.needsStorage(cost)) {
        const storage = upgrade_tree.findNode(upgrade_tree.STORAGE_ID).?;
        var sb: [32]u8 = undefined;
        const storageCost = ctx.treeState.nextCost(storage, ctx.prestigeCostMul);
        text.draw(rl.textFormat(locale.tr("Click: storage + · %s honey", "Clique: armazém + · %s mel"), .{format.formatShort(storageCost, &sb).ptr}), ix, iy + 119, 15, C.peach);
        // Upgrade capacity without leaving the meadow.
        if (ctx.inputEnabled and input.confirmPressed()) {
            input.consumeConfirm();
            out.* = .buy_storage;
        }
    } else if (ctx.resources.purchaseWait(cost)) |secs| {
        if (secs > 0) {
            var b: [16]u8 = undefined;
            if (format.formatEta(secs, &b)) |eta| text.draw(rl.textFormat(locale.tr("About %s at current production", "Cerca de %s na produção atual"), .{eta.ptr}), ix, iy + 119, 15, C.peach);
        }
    }
}

/// Keep urgent weather fixed while the crawl moves beneath the station logo.
pub fn drawNews(ctx: Context, phase: f32, tv: *Broadcast) bool {
    const weather = @import("../weather.zig");
    const Sky = @import("../sky.zig").Sky;
    const scale = @import("../ui_scale.zig");
    const C = theme.Ui;
    const tr = locale.tr;
    const width = if (ctx.compact) @min(920, ctx.screenWidth - 24) else ctx.screenWidth - statusWidth - 32;
    if (width < 280 or ctx.screenHeight < 490) return false;
    const wet = weather.raining(phase);
    const snow = ctx.calendar.season() == .winter;
    var buf: [64]u8 = undefined;
    const countdown = if (Sky.phaseOverride == null) weather.secondsLeft(phase, Sky.dayLengthOverride orelse Sky.DAY_LENGTH) else null;
    const chip = rl.Rectangle.init(12, 62, 252, 38);
    const golden = @import("../golden_flower.zig").active;
    const full = @import("../config.zig").honey_cap_enabled and ctx.resources.isAtCapacity();
    const hovering = rl.checkCollisionPointRec(input.pointerPos(), chip);
    const headlines = [_][:0]const u8{
        tr("Bea Buzz · Queen denies having a favorite worker. Again.", "Bia Zum · Rainha nega ter operária favorita. De novo."),
        tr("Bud Bloom · Local daisy still undecided after losing last petal", "Flor Lima · Margarida perde última pétala e segue em dúvida"),
        tr("Polly Pollen · Bees blame rush hour on one very slow butterfly", "Poli Pólen · Abelhas culpam borboleta pelo trânsito"),
        tr("Bea Buzz · Hive votes to keep the six-sided floor plan", "Bia Zum · Colmeia vota por manter a planta hexagonal"),
        tr("Bud Bloom · Tulip wins best dressed without leaving bed", "Flor Lima · Tulipa ganha prêmio de estilo sem sair do canteiro"),
        tr("Polly Pollen · Forecast calls for a light dusting of yellow", "Poli Pólen · Previsão indica uma leve camada de amarelo"),
    };

    const notice = ctx.calendar.notice > 0 and (!ctx.compact or ctx.calendar.archive[0] != .award);
    const live = tv.onAir(golden, wet or countdown != null, notice, !ctx.compact and full);
    const alpha = if (ctx.compact) tv.fade(live or ctx.previewNews, @import("../clock.zig").frameTime()) else 1;
    if (alpha <= 0) {
        tv.reporter = ctx.calendar.local() / 15 % headlines.len;
        return false;
    }
    if (!ctx.compact and !live and !hovering) {
        // Rotate the off-air host without formatting or scrolling any hidden headlines.
        tv.reporter = ctx.calendar.local() / 15 % headlines.len;
        tv.offset = 0;
        input.registerBlock(chip);
        rl.drawRectangleRounded(chip, 0.2, 4, withAlpha(C.mantle, 231));
        reporters.onAir(@enumFromInt(tv.reporter % 3), false, false);
        text.draw("BEE TV", 60, 73, 16, C.yellow);
        const next = if (tv.challenge.pending) tv.remaining - 120 else tv.remaining;
        const label = rl.textFormat(if (tv.challenge.pending) tr("Run in %ds", "Meta em %ds") else tr("Vote in %ds", "Voto em %ds"), .{@as(c_int, @intFromFloat(@ceil(@max(0, next))))});
        text.draw(label, 123, 74, 14, C.subtext1);
        return false;
    }
    const bar = rl.Rectangle.init(12, 66, width, 30);
    input.registerBlock(bar);
    input.registerBlock(chip);
    const focus = drawEvent(ctx, tv, width);
    if (tv.mode != .regular) drawVote(tv, width);
    rl.drawRectangleRounded(bar, 0.24, 4, paint_color.fade(C.mantle, alpha));
    const logo = if (width < 580) "BEE TV" else tr("BEE-REAKING NEWS", "PLANTÃO DO MEL");
    const logoW = text.measure(logo, 16) + 65;
    const station = rl.Rectangle.init(12, 66, @floatFromInt(logoW), 30);
    rl.drawRectangleRounded(station, 0.24, 4, paint_color.fade(C.honey, alpha));
    rl.drawCircle(63, 81, 5, paint_color.fade(C.mantle, alpha));
    rl.drawCircle(63, 81, 3, paint_color.fade(C.red, alpha));
    text.draw(logo, 73, 73, 16, paint_color.fade(C.onHoney, alpha));

    const forecast = if (countdown) |secs|
        std.fmt.bufPrintZ(&buf, "{s} {d}s", .{ if (snow) (if (wet) tr("Snow", "Neve") else tr("Snow in", "Neve em")) else if (wet) tr("Rain", "Chuva") else tr("Rain in", "Chuva em"), secs }) catch return focus
    else if (wet) (if (snow) tr("Snow", "Neve") else tr("Rain", "Chuva")) else tr("Clear", "Sem chuva");
    const right = @as(i32, @intFromFloat(12 + width)) - text.measure(forecast, 16) - 12;
    text.draw(forecast, right, 73, 16, paint_color.fade(C.sky, alpha));
    rl.drawRectangle(right - 11, 72, 2, 18, paint_color.fade(C.surface2, alpha));

    const story = if (full) tr("Storage full! Spend honey to make room", "Armazém cheio! Gaste mel para liberar espaço") else if (ctx.treeState.hasEffect(.growth_boost_unlock) and ctx.resources.canUseGrowthBoost()) tr("Instant Grow is ready", "Crescimento instantâneo disponível") else if (ctx.affordable > 0) tr("Research ready! Check the prices", "Pesquisa disponível! Confira os preços") else tr("Plant three matching flowers together for a cluster bonus", "Junte três flores iguais para ganhar um bônus");
    const voteNews = tr("Viewer vote · Double flower growth and pollen refill or earn 50% more honey for 20s", "Vote · Dobre o crescimento e a reposição de pólen ou ganhe 50% mais mel por 20s");
    const a = ctx.calendar;
    const news = @import("../almanac.zig").headline;

    const weatherDesk = wet or countdown != null;
    const special: ?[:0]const u8 = if (golden and @import("../golden_flower.zig").rainbow)
        news(.rainbow)
    else if (golden)
        tr("Bud Bloom · Follow the glow and pick the golden flower!", "Flor Lima · Siga o brilho e colha a flor dourada!")
    else if (tv.challenge.left > 0)
        (if (tv.challenge.won()) tr("Polly Pollen · The hive takes gold!", "Poli Pólen · Ouro para a colmeia!") else tr("Polly Pollen · Every delivery counts!", "Poli Pólen · Cada entrega conta!"))
    else switch (tv.mode) {
        .regular => if (a.notice > 0 and a.archive[0] != null) news(a.archive[0].?) else if (weatherDesk) (if (snow) tr("Misty · Snow boots sold in packs of six", "Garoa · Botas de neve em pacotes de seis") else tr("Misty · Hive dry. Reporter less so.", "Garoa · Colmeia seca. Repórter nem tanto.")) else if (a.migration()) news(.migration) else null,
        .vote => voteNews,
        .honey => tr("Bea Buzz · Honey Rush wins the vote!", "Bia Zum · Festa do mel vence a votação!"),
        .bloom => tr("Bea Buzz · Super Bloom wins the vote!", "Bia Zum · Superflor vence a votação!"),
    };
    // A new bulletin should start with its first word even mid-scroll.
    const activeLead = if (special) |s| s.ptr else null;
    if (tv.lastLead != activeLead) {
        tv.lastLead = activeLead;
        tv.offset = 0;
    }
    const lead = special orelse headlines[tv.reporter];
    const quote = rl.textFormat(tr("Honey Exchange · %d honey per share · See Market", "Bolsa · %d mel por ação · Veja o jornal"), .{@as(c_int, a.market())});
    const bulletin = if (a.notice > 0 and a.archive[0] == .award and a.achievement != null) a.achievement.? else if (weatherDesk) tr("Growth and pollen refill +25% during showers", "Crescimento e reposição de pólen +25% durante a precipitação") else if (full) story else if (a.merchant() and !a.deal) tr("Ad · Beetle Bazaar! Studio upgrades 20% off · Market", "Anúncio · Bazar! Estúdio com 20% de desconto · Bolsa") else if (a.queen() and !a.royal) news(.queen) else if (ctx.resources.honeyPerSec == 0 and a.local() > 10 and std.mem.allEqual(usize, &ctx.beeTypeCounts, 0)) tr("Investigation · Empty hive! Hire a worker", "Investigação · Colmeia vazia! Contrate uma operária") else if (a.local() / 30 % 2 == 1) quote else story;
    const left = 22 + logoW;
    const limit = right - 20;
    if (limit <= left) return focus;

    const first = text.measure(lead, 16) + 42;
    const period = first + text.measure(bulletin, 16) + 42;
    const host: reporters.Host = if (golden) .bud else if (tv.challenge.left > 0) .polly else if (tv.mode != .regular) .bea else if (weatherDesk) .misty else if (special != null) .bea else @enumFromInt(tv.reporter % 3);
    rl.drawRectangleRounded(rl.Rectangle.init(12, 62, 42, 38), 0.22, 4, paint_color.fade(C.surface1, alpha));
    if (alpha > 0.4) reporters.onAir(host, a.celebration > 0 or tv.challenge.won(), full);
    if (alpha >= 0.8 and rl.checkCollisionPointRec(input.pointerPos(), rl.Rectangle.init(12, 62, 42, 38))) reporters.cast(host, width, ctx.screenHeight, golden or tv.challenge.left > 0 or tv.mode != .regular);
    // A short story stays still when it fits. Never repeat it across a wide screen.
    if (period <= limit - left + 42) {
        tv.offset = 0;
        text.draw(lead, left, 73, 16, paint_color.fade(C.text, alpha));
        rl.drawCircle(left + first - 21, 81, 3, paint_color.fade(C.yellow, alpha));
        text.draw(bulletin, left + first, 73, 16, paint_color.fade(if (full) C.peach else C.green, alpha));
        return focus;
    }
    if (!live or !rl.checkCollisionPointRec(input.pointerPos(), bar)) tv.offset += @import("../clock.zig").frameTime() * 46;
    if (tv.offset >= @as(f32, @floatFromInt(period))) {
        tv.offset = 0;
        if (special == null) tv.reporter = (tv.reporter + 1) % headlines.len;
    }
    scale.beginScissor(@floatFromInt(left), 66, @floatFromInt(limit - left), 30);
    defer scale.endScissor();
    var x = left - @as(i32, @intFromFloat(tv.offset));
    var index = tv.reporter;
    while (x < limit) {
        const headline = special orelse headlines[index];
        text.draw(headline, x, 73, 16, paint_color.fade(C.text, alpha));
        x += text.measure(headline, 16) + 42;
        rl.drawCircle(x - 21, 81, 3, paint_color.fade(C.yellow, alpha));
        text.draw(bulletin, x, 73, 16, paint_color.fade(if (full) C.peach else C.green, alpha));
        x += text.measure(bulletin, 16) + 42;
        rl.drawCircle(x - 21, 81, 3, paint_color.fade(C.yellow, alpha));
        index = (index + 1) % headlines.len;
    }
    return focus;
}

const Broadcast = @import("../bee_tv.zig").State;

fn drawVote(tv: *Broadcast, width: f32) void {
    const C = theme.Ui;
    const tr = locale.tr;
    const compact = width < 715;
    const panel = rl.Rectangle.init(12, 100, width, 44);
    input.registerBlock(panel);
    rl.drawRectangleRounded(panel, 0.2, 5, C.mantle);
    const seconds: c_int = @intFromFloat(@ceil(tv.remaining));
    const tint = if (tv.mode == .bloom) C.green else C.yellow;
    const fraction = tv.remaining / @as(f32, if (tv.mode == .vote) 25 else 20);
    rl.drawRectangleRec(rl.Rectangle.init(18, 141, (width - 12) * fraction, 2), tint);
    const start: i32 = 22;
    if (tv.mode != .vote) {
        const label = if (tv.mode == .honey) tr("Honey rush · +50% honey", "Festa do mel · +50% mel") else tr("Super bloom · 2x growth & refill", "Superflor · 2x crescimento e pólen");
        const line = rl.textFormat("%s   %ds", .{ label.ptr, seconds });
        text.draw(line, start, 112, if (compact) 14 else 18, tint);
        return;
    }
    const title = if (compact) tr("Vote", "Vote") else tr("Bea Buzz · Vote closes in", "Bia Zum · Votação termina em");
    text.draw(rl.textFormat("%s  %ds", .{ title.ptr, seconds }), start, 112, if (compact) 14 else 16, C.text);
    const buttonW = if (compact) @min(150, (width - 94) / 2) else @as(f32, 156);
    for ([_]@import("../bee_tv.zig").Mode{ .honey, .bloom }, 0..) |choice, i| {
        const x = 12 + width - (buttonW + 6) * @as(f32, @floatFromInt(2 - i));
        const button = rl.Rectangle.init(x, 105, buttonW, 32);
        input.registerHotspot(button);
        const hovered = rl.checkCollisionPointRec(input.pointerPos(), button);
        const color = if (choice == .honey) C.yellow else C.green;
        rl.drawRectangleRounded(button, 0.22, 5, if (hovered) color else C.surface0);
        rl.drawRectangleRoundedLinesEx(button, 0.22, 5, 1, color);
        const label = if (choice == .honey) if (compact) tr("+50% honey", "+50% mel") else tr("+50% honey · 20s", "+50% mel · 20s") else if (compact) tr("2x bloom", "2x flor") else tr("2x bloom · 20s", "2x flores · 20s");
        const size: i32 = if (compact) 13 else 15;
        text.draw(label, @as(i32, @intFromFloat(x + buttonW / 2)) - @divTrunc(text.measure(label, size), 2), 113, size, if (hovered) C.mantle else color);
        if (hovered and input.confirmPressed()) {
            input.consumeConfirm();
            tv.choose(choice);
        }
    }
}

/// Returns true when the player asks the camera to locate the flower.
fn drawEvent(ctx: Context, tv: *const Broadcast, width: f32) bool {
    const golden = @import("../golden_flower.zig");
    const c = tv.challenge;
    if (!golden.active and c.left <= 0) return false;
    const C = theme.Ui;
    const tr = locale.tr;
    const compact = width < 620;
    const panel = rl.Rectangle.init(12, 100, width, 44);
    input.registerBlock(panel);
    rl.drawRectangleRounded(panel, 0.2, 5, C.mantle);
    const tint = if (golden.active) C.yellow else if (c.won()) C.green else C.sky;
    const left = if (golden.active) golden.lifeLeft else c.left;
    const fraction = if (golden.active) left / golden.LIFETIME else if (c.won()) left / 20 else @as(f32, @floatFromInt(c.delivered)) / @as(f32, @floatFromInt(c.target));
    rl.drawRectangleRec(rl.Rectangle.init(19, 139, width - 14, 3), C.surface1);
    rl.drawRectangleRec(rl.Rectangle.init(19, 139, (width - 14) * fraction, 3), tint);
    var buf: [192]u8 = undefined;
    const seconds: u32 = @intFromFloat(@ceil(left));
    const label = if (golden.active) blk: {
        const msg = if (ctx.resources.isAtCapacity()) tr("Storage full! Spend honey", "Armazém cheio! Gaste mel") else if (golden.rainbow) tr("Rainbow · +25% honey reward", "Arco-íris · +25% de mel na coleta") else if (compact) tr("Golden flower", "Flor dourada") else tr("Bud Bloom · Pick the golden flower!", "Flor Lima · Colha a flor dourada!");
        break :blk std.fmt.bufPrintZ(&buf, "{s}   {d}s", .{ msg, seconds }) catch return false;
    } else if (c.won()) std.fmt.bufPrintZ(&buf, "{s}   {d}s", .{ tr("Won! +50% honey · 2x bloom", "Vitória! +50% mel · 2x flor"), seconds }) catch return false else std.fmt.bufPrintZ(&buf, "{s}  {d}/{d}    {d}s   {s}", .{ if (compact) tr("Deliveries", "Entregas") else tr("Hive Challenge · Deliveries", "Desafio · Entregas"), c.delivered, c.target, seconds, if (compact) tr("Win both boosts", "Ganhe os dois bônus") else tr("Win both boosts for 20s", "Ganhe os dois bônus por 20s") }) catch return false;
    var size: i32 = 16;
    const available: i32 = @as(i32, @intFromFloat(width)) - if (golden.active) @as(i32, 118) else 24;
    while (size > 10 and text.measure(label, size) > available) size -= 1;
    text.draw(label, 24, 120 - @divTrunc(size, 2), size, tint);
    if (!golden.active) return false;
    const button = rl.Rectangle.init(width - 82, 105, 88, 30);
    input.registerHotspot(button);
    const hovered = rl.checkCollisionPointRec(input.pointerPos(), button);
    rl.drawRectangleRounded(button, 0.2, 4, if (hovered) C.peach else C.honey);
    const find = tr("Find", "Localizar");
    text.draw(find, @as(i32, @intFromFloat(button.x)) + 44 - @divTrunc(text.measure(find, 14), 2), 113, 14, if (hovered) C.base else C.onHoney);
    if (hovered and input.confirmPressed()) {
        input.consumeConfirm();
        return true;
    }
    return false;
}
