//! Branch browser with live prices, requirements and links to dependent upgrades.
const rl = @import("raylib");
const text = @import("../text.zig");
const std = @import("std");
const input = @import("../input.zig");
const widgets = @import("widgets.zig");

const theme = @import("../theme.zig");
const format = @import("../format.zig");
const icons = @import("icons.zig");
const upgrade_tree = @import("../upgrade_tree.zig");
const Resources = @import("../resources.zig").Resources;
const Textures = @import("../textures.zig").Textures;
const locale = @import("../localization.zig");
const labs = @import("../labs.zig");
const spawners = @import("../spawners.zig");
const bee_ai_system = @import("../ecs/systems/bee_ai_system.zig");
const lifespan_system = @import("../ecs/systems/lifespan_system.zig");
const flower_growth_system = @import("../ecs/systems/flower_growth_system.zig");

pub const TreeAction = union(enum) {
    none,
    close,
    prestige,
    purchase: upgrade_tree.NodeId,
};

pub const TreeContext = struct {
    screenWidth: f32,
    screenHeight: f32,
    state: *const upgrade_tree.State,
    resources: *const Resources,
    textures: *const Textures,
    /// PrestigeState.costMul() — scales displayed node prices.
    prestigeCostMul: f32,
    /// stats.prestigeCount — raises repeatable level caps.
    ascensions: u32,
    hasPrestige: bool,
};

const model = @import("../upgrade_browser.zig");
const tr = locale.tr;
const R = rl.Rectangle.init;
const Palette = theme.Ui;
const research = @import("research_board.zig");
var browser: model.Browser = .{ .here = .{ .branch = .map } };
var board = research.Board{};
var flash: ?model.Id = null;
var flashTime: f32 = 0;
var focusRow = true;
var scroll: Scroll = .{};
var firstRow: usize = 0;

const Scroll = struct {
    distance: f32 = 0,
    lastEvent: f64 = -1,
    lastStep: f64 = -1,

    fn move(self: *Scroll, index: usize, count: usize, delta: f32, now: f64) usize {
        if (delta == 0) return index;
        // Accumulate fractional trackpad motion, but never queue an inertial
        // burst for later frames. A single mouse detent still moves one row.
        if (now - self.lastEvent > 0.2 or self.distance * delta < 0) self.distance = 0;
        self.lastEvent = now;
        if (now - self.lastStep < 0.14) return index;
        self.distance += delta;
        if (@abs(self.distance) < 1) return index;
        self.distance = 0;
        self.lastStep = now;
        return if (delta > 0) index -| 1 else @min(index + 1, count - 1);
    }
};

test "wheel accumulates fine motion, limits a fling and stops at either end" {
    var wheel: Scroll = .{};
    try std.testing.expectEqual(1, wheel.move(1, 5, -0.25, 0));
    try std.testing.expectEqual(2, wheel.move(1, 5, -0.75, 0.02));
    try std.testing.expectEqual(2, wheel.move(2, 5, -30, 0.04));
    try std.testing.expectEqual(3, wheel.move(2, 5, -30, 0.18));
    try std.testing.expectEqual(3, wheel.move(3, 5, 0, 0.35));
    try std.testing.expectEqual(4, wheel.move(4, 5, -1, 0.5));
    try std.testing.expectEqual(0, wheel.move(0, 5, 1, 1));
    try std.testing.expectEqual(2, wheel.move(3, 5, 1, 1.2));
}

pub fn resetView() void {
    browser = .{ .here = .{ .branch = .map } };
    board = .{};
    open();
}

pub fn open() void {
    input.setStepMode(false);
    board.drag = null;
    browser.depth = 0;
    browser.orderLen = 0;
    scroll = .{};
    firstRow = 0;
    focusRow = true;
    flash = null;
}
pub fn back() bool {
    focusRow = true;
    return browser.back();
}
pub fn flashNode(id: model.Id) void {
    flash = id;
    flashTime = 1.6;
}

fn label(value: [:0]const u8, x: f32, y: f32, w: f32, size: i32, tint: rl.Color) void {
    var font = size;
    while (font > 11 and text.measure(value, font) > @as(i32, @intFromFloat(w))) font -= 1;
    text.draw(value, @intFromFloat(x), @intFromFloat(y), font, tint);
}
fn name(node: *const upgrade_tree.Node, buf: []u8) [:0]const u8 {
    return std.fmt.bufPrintZ(buf, "{s}", .{locale.nodeName(node.id, node.name)}) catch "?";
}
fn stateLabel(status: model.Status) [:0]const u8 {
    return switch (status) {
        .ready => tr("Ready", "Disponível"),
        .saving => tr("Saving", "Juntando mel"),
        .storage => tr("Storage needed", "Falta espaço"),
        .locked => tr("Locked", "Bloqueado"),
        .owned => tr("Owned", "Adquirido"),
        .maxed => tr("Max level", "Nível máximo"),
    };
}
fn stateColor(status: model.Status) rl.Color {
    return switch (status) {
        .ready => Palette.green,
        .saving => Palette.yellow,
        .storage => Palette.peach,
        .locked => Palette.flamingo,
        .owned, .maxed => Palette.sky,
    };
}
fn shift(index: usize, len: usize, d: i32) usize {
    return @intCast(@mod(@as(i32, @intCast(index)) + d, @as(i32, @intCast(len))));
}

fn drawOffer(ctx: TreeContext, entry: model.Offer, rect: rl.Rectangle, selected: bool) bool {
    const C = Palette;
    const hot = rl.checkCollisionPointRec(input.pointerPos(), rect);
    const color = stateColor(entry.status);
    const node = entry.node;
    rl.drawRectangleRounded(rect, 0.15, 5, if (selected) C.surface1 else if (hot) C.surface0 else C.base);
    if (selected or hot) rl.drawRectangleRoundedLinesEx(rect, 0.15, 5, 2, if (selected) C.mauve else C.overlay1);
    const mid = rect.y + rect.height / 2;
    research.drawNodeIcon(ctx.textures, node, rect.x + 24, mid, 1.65, entry.status != .locked);
    const x = rect.x + 47;
    const w = rect.width - 60;
    var buf: [96]u8 = undefined;
    const repeat = node.repeat != null;
    label(name(node, &buf), x, mid - 22, w - if (repeat) @as(f32, 75) else 0, 19, C.text);
    if (node.repeat) |r| {
        const cap = r.capAt(ctx.ascensions);
        const levels = rl.textFormat("%d/%d", .{ @as(c_int, entry.level), @as(c_int, cap) });
        label(levels, x + w - 70, mid - 20, 70, 15, C.subtext1);
        const progress = @min(1, @as(f32, @floatFromInt(entry.level)) / @as(f32, @floatFromInt(cap)));
        rl.drawRectangleRec(R(x, mid + 22, w, 3), C.surface2);
        if (progress > 0) rl.drawRectangleRec(R(x, mid + 22, w * progress, 3), C.mauve);
    }
    label(stateLabel(entry.status), x, mid + 1, w * 0.56, 15, color);
    if (!entry.done()) {
        const price = format.formatShort(entry.cost, &buf);
        const priceW: f32 = @floatFromInt(text.measure(price, 15));
        icons.drawHoneyDrop(x + w - priceW - 12, mid + 10, 5, C.honey);
        label(price, x + w - priceW, mid + 1, priceW, 15, C.yellow);
    }
    input.registerHotspot(rect);
    if (hot and input.confirmPressed()) {
        input.consumeConfirm();
        return true;
    }
    return false;
}

pub fn draw(ctx: TreeContext) TreeAction {
    const C = Palette;
    const w = ctx.screenWidth;
    const h = ctx.screenHeight;
    const catalog: model.Catalog = .{ .state = ctx.state, .resources = ctx.resources, .ascensions = ctx.ascensions, .multiplier = ctx.prestigeCostMul };
    const pad = input.gamepadActive();
    flashTime = @max(0, flashTime - rl.getFrameTime());
    input.registerBlock(R(0, 0, w, h));
    rl.drawRectangleRec(R(0, 0, w, h), C.mantle);
    label(tr("Research", "Pesquisa"), 20, 17, 160, 28, C.mauve);
    var buf: [64]u8 = undefined;
    const amount = format.formatShort(ctx.resources.honey, &buf);
    const ready = ctx.state.affordableCount(ctx.resources.honey, ctx.prestigeCostMul, ctx.ascensions);
    const readyLabel = tr("ready", if (ready == 1) "disponível" else "disponíveis");
    const summary = if (w < 800)
        rl.textFormat(tr("%s honey · %d %s", "%s mel · %d %s"), .{ amount.ptr, @as(c_int, @intCast(ready)), readyLabel.ptr })
    else
        rl.textFormat(tr("%s honey    ·    %d %s    ·    %d/%d owned", "%s mel    ·    %d %s    ·    %d/%d obtidas"), .{ amount.ptr, @as(c_int, @intCast(ready)), readyLabel.ptr, @as(c_int, @intCast(ctx.state.ownedCount())), @as(c_int, upgrade_tree.NODE_COUNT) });
    label(summary, 183, 22, w - 455, 17, C.yellow);
    const prestige = widgets.buttonEx(R(w - 259, 12, 128, 38), tr("Prestige", "Prestígio"), .{ .fontSize = 16, .face = if (ctx.hasPrestige) C.mauve else C.surface0, .textColor = if (ctx.hasPrestige) C.crust else C.mauve }) or input.newspaperPressed();
    if (prestige) {
        if (ctx.hasPrestige) return .prestige;
        if (browser.here.branch != .map) browser.tab(.map);
        follow(upgrade_tree.PRESTIGE_ID);
    }
    if (widgets.buttonEx(R(w - 123, 12, 105, 38), tr("Close", "Fechar"), .{ .fontSize = 16, .face = C.surface1, .textColor = C.text })) return .close;
    const tabs = [_][:0]const u8{ tr("Tree", "Árvore"), tr("Next up", "Próximas"), tr("Bees", "Abelhas"), tr("Honey", "Mel"), tr("Meadow", "Campo"), tr("Colony", "Colônia"), tr("Labs", "Labs") };
    const cycle = input.shoulderCycle();
    if (cycle != 0) {
        browser.tab(model.branches[shift(@intFromEnum(browser.here.branch), tabs.len, cycle)]);
        focusRow = true;
    }
    const tabW = (w - 30) / tabs.len;
    for (tabs, model.branches, 0..) |title, b, i| {
        if (widgets.segment(R(18 + tabW * @as(f32, @floatFromInt(i)), 62, tabW - 6, 38), title, browser.here.branch == b)) {
            browser.tab(b);
            focusRow = true;
        }
    }

    const bodyH = h - 168;
    const onMap = browser.here.branch == .map;
    const listW = if (onMap) @round(w - 48 - std.math.clamp(w * 0.35, 300, 505)) else @round((w - 48) * 0.51);
    const leftArea = R(18, 114, listW, bodyH);
    if (onMap) {
        const id = browser.here.id orelse ctx.state.cheapestBuyable(ctx.prestigeCostMul, ctx.ascensions) orelse upgrade_tree.PRESTIGE_ID;
        browser.here.id = board.draw(catalog, ctx.textures, leftArea, id, focusRow);
        focusRow = false;
    } else {
        drawList(ctx, catalog, leftArea);
    }
    const detail = R(30 + listW, 114, w - listW - 48, bodyH);
    const action = if (browser.here.id) |id| drawDetails(ctx, catalog, catalog.offer(id), detail) else completed(ctx);
    if (browser.depth > 0) {
        const target = upgrade_tree.findNode(browser.path[browser.depth - 1].id.?).?;
        const value = rl.textFormat(tr("< Back to %s", "< Voltar a %s"), .{name(target, &buf).ptr});
        var size: i32 = 14;
        while (size > 10 and text.measure(value, size) > @as(i32, @intFromFloat(@min(340, listW) - 12))) size -= 1;
        if (widgets.buttonEx(R(18, h - 48, @min(340, listW), 36), value, .{ .fontSize = size, .face = C.mauve }) or rl.isKeyPressed(.backspace)) _ = back();
        label(if (pad) tr("X  Action    B  Back", "X  Ação    B  Voltar") else tr("Enter  Action    Esc  Back", "Enter  Ação    Esc  Voltar"), 380, h - 34, w - 398, 15, C.subtext1);
    } else {
        const controls = if (onMap)
            (if (pad) tr("D-pad  Move    X  Action    LB/RB  Tabs    LT/RT  Zoom    R3  Center    View  Prestige    B  Back", "Direcional  Mover    X  Ação    LB/RB  Abas    LT/RT  Zoom    R3  Centrar    View  Prestígio    B  Voltar") else tr("Arrows  Move    Enter  Action    Tab  Views    Drag  Pan    +/-  Zoom    Home  Center    Esc  Back", "Setas  Mover    Enter  Ação    Tab  Abas    Arraste o mapa    +/-  Zoom    Home  Centrar    Esc  Voltar"))
        else if (pad) tr("LB/RB  Branches    D-pad  Browse    A  Select    X  Action    B  Close", "LB/RB  Abas    Direcional  Navegar    A  Selecionar    X  Ação    B  Fechar") else tr("Tab  Branches     Up / Down  Browse     Enter  Action     Esc  Close", "Tab  Abas     Cima / Baixo  Navegar     Enter  Ação     Esc  Fechar");
        label(controls, 18, h - 34, w - 36, 15, C.subtext1);
    }
    input.drawMenuFocus();
    return action;
}

// An empty Next up is a completed run. Stay on the selected tab and let
// the player choose whether to preview Prestige.
fn completed(ctx: TreeContext) TreeAction {
    const cx = ctx.screenWidth / 2;
    const cy = ctx.screenHeight / 2 + 25;
    icons.drawCrown(cx, cy - 103, 60, Palette.honey, Palette.mauve);
    const title = tr("All research complete!", "Pesquisa concluída!");
    const quip = tr("The lab is on a well-earned honey break.", "O laboratório saiu para um merecido café com mel.");
    text.draw(title, @intFromFloat(cx - @as(f32, @floatFromInt(text.measure(title, 26))) / 2), @intFromFloat(cy - 49), 26, Palette.green);
    text.draw(quip, @intFromFloat(cx - @as(f32, @floatFromInt(text.measure(quip, 17))) / 2), @intFromFloat(cy - 3), 17, Palette.text);
    const button = R(cx - 151, cy + 48, 302, 48);
    if (focusRow) input.warpCursor(.{ .x = button.x + 14, .y = button.y + 24 });
    focusRow = false;
    if (widgets.buttonEx(button, tr("Preview Prestige", "Ver Prestígio"), .{ .enabled = ctx.hasPrestige, .face = Palette.mauve }) or
        (ctx.hasPrestige and (input.plantPressed() or (rl.isKeyPressed(.enter) and !rl.isKeyDown(.left_alt))))) return .prestige;
    return .none;
}

fn drawList(ctx: TreeContext, catalog: model.Catalog, area: rl.Rectangle) void {
    const C = Palette;
    const listW = area.width;
    const bodyH = area.height;
    const h = ctx.screenHeight;
    var entries: [upgrade_tree.NODE_COUNT]model.Offer = undefined;
    const rows = browser.offers(catalog, &entries);
    if (rows.len == 0) {
        browser.here.id = null;
        return;
    }
    var index: usize = 0;
    for (rows, 0..) |entry, i| if (browser.here.id == entry.node.id) {
        index = i;
        break;
    };

    const pageSize = @max(1, @as(usize, @intFromFloat(@floor((bodyH - 44) / 65))));
    const pitch = @min(82, (bodyH - 44) / @as(f32, @floatFromInt(pageSize)));
    const pageCount = (rows.len + pageSize - 1) / pageSize;
    const controlsY = h - 94;
    const up = input.dpadPressed(.up) or rl.isKeyPressed(.up);
    const down = input.dpadPressed(.down) or rl.isKeyPressed(.down);
    if (up or down) {
        index = shift(index, rows.len, if (up) -1 else 1);
        focusRow = true;
    } else if (focusRow) {
        scroll = .{};
        firstRow = index / pageSize * pageSize;
    } else {
        index = scroll.move(index, rows.len, rl.getMouseWheelMoveV().y, rl.getTime());
    }
    const maxStart = rows.len -| pageSize;
    firstRow = @min(maxStart, std.math.clamp(firstRow, index + 1 -| pageSize, index));
    if (pageCount > 1) {
        const opts: widgets.ButtonOpts = .{ .face = C.surface0, .textColor = C.text, .fontSize = 16 };
        var prevOpts = opts;
        var nextOpts = opts;
        prevOpts.enabled = firstRow > 0;
        nextOpts.enabled = firstRow < maxStart;
        const prev = widgets.buttonEx(R(18, controlsY, 82, 36), tr("< Prev", "< Ant."), prevOpts) or rl.isKeyPressed(.page_up);
        const next = widgets.buttonEx(R(18 + listW - 82, controlsY, 82, 36), tr("Next >", "Próx. >"), nextOpts) or rl.isKeyPressed(.page_down);
        if ((prev and prevOpts.enabled) or (next and nextOpts.enabled)) {
            index = if (prev) firstRow -| pageSize else firstRow + pageSize;
            firstRow = @min(index, maxStart);
            focusRow = true;
        }
        const range = rl.textFormat("%d-%d / %d", .{ @as(c_int, @intCast(firstRow + 1)), @as(c_int, @intCast(firstRow + pageSize)), @as(c_int, @intCast(rows.len)) });
        label(range, 18 + listW / 2 - 50, controlsY + 9, 110, 16, C.subtext1);
    }
    const start = firstRow;
    const end = @min(rows.len, start + pageSize);
    for (rows[start..end], start..) |entry, i| {
        const rect = R(18, 114 + @as(f32, @floatFromInt(i - start)) * pitch, listW, pitch - 6);
        if (focusRow and index == i) input.warpCursor(.{ .x = rect.x + rect.width / 2, .y = rect.y + rect.height / 2 });
        if (drawOffer(ctx, entry, rect, index == i)) index = i;
    }
    focusRow = false;
    browser.here.id = rows[index].node.id;
}

const Link = struct { id: model.Id, level: u16, current: u16 };
fn follow(id: model.Id) void {
    browser.follow(id);
    focusRow = true;
}

fn drawDetails(ctx: TreeContext, catalog: model.Catalog, entry: model.Offer, r: rl.Rectangle) TreeAction {
    const C = Palette;
    const node = entry.node;
    const x = r.x + 16;
    const w = r.width - 32;
    const compact = r.height < 500 or w < 350;
    const y = r.y;
    const bottom = r.y + r.height;
    const color = stateColor(entry.status);
    rl.drawRectangleRounded(r, 0.06, 6, C.base);
    var buf: [256]u8 = undefined;
    research.drawNodeIcon(ctx.textures, node, x + 15, y + 28, 1.6, true);
    label(name(node, &buf), x + 38, y + 16, w - 38, if (compact) 22 else 26, C.text);
    const badge = if (flash == node.id and flashTime > 0) tr("Purchased!", "Comprado!") else stateLabel(entry.status);
    label(badge, x, y + 51, w * 0.52, 16, if (flash == node.id and flashTime > 0) C.green else color);
    if (node.repeat) |rep| {
        const lvl = rl.textFormat(tr("Level %d / %d", "Nível %d / %d"), .{ @as(c_int, entry.level), @as(c_int, rep.capAt(ctx.ascensions)) });
        label(lvl, x + w * 0.54, y + 51, w * 0.46, 16, C.mauve);
    }
    rl.drawRectangleRec(R(x, y + 79, w, 2), C.surface1);
    const desc = locale.nodeDesc(node.id);
    const descHeight = text.wrapped(desc, x, y + 94, w, if (compact) 15 else 18, C.text, if (node.id == 40) 8 else 4);
    var afterDesc = y + 101 + descHeight;
    if (nodeStatus(ctx, node, entry.level, &buf)) |status| {
        afterDesc += text.wrapped(status, x, afterDesc, w, if (compact) 14 else 16, C.teal, 2);
    }

    // A closed gate lists every requirement, including those already met.
    // Once open, show which upgrades this one leads to instead.
    var links: [upgrade_tree.NODE_COUNT]Link = undefined;
    var n: usize = 0;
    var firstMissing: ?model.Id = null;
    if (entry.status != .locked) {
        for (&upgrade_tree.NODES) |*child| for (child.prereqs) |p| {
            if (p.id != node.id) continue;
            links[n] = .{ .id = child.id, .level = p.level, .current = entry.level };
            n += 1;
        };
    }
    const requirements = n == 0;
    if (requirements) {
        for (node.prereqs) |p| {
            if (p.id == upgrade_tree.ROOT_ID) continue;
            links[n] = .{ .id = p.id, .level = p.level, .current = ctx.state.level(p.id) };
            if (firstMissing == null and !ctx.state.prereqMet(p)) firstMissing = p.id;
            n += 1;
        }
    }
    const linkH: f32 = if (compact) 34 else 42;
    const top = bottom - 112 - linkH * @as(f32, @floatFromInt(n));
    // Show the resource that actually gates this purchase. A honey meter
    // alone would tell a full hive to keep saving past its capacity.
    const meterBottom = if (n > 0) top - 48 else top - 6;
    if (!entry.done() and entry.cost > 0 and meterBottom - afterDesc >= 46) {
        const needRoom = ctx.resources.needsStorage(entry.cost);
        const have = if (needRoom) ctx.resources.honeyCapacity else ctx.resources.honey;
        const meterTint = if (needRoom) C.peach else if (have >= entry.cost) C.green else C.yellow;
        var b1: [36]u8 = undefined;
        var b2: [36]u8 = undefined;
        const hint = if (needRoom) tr("Storage", "Armazém") else tr("Honey", "Mel");
        const counts = rl.textFormat("%s / %s", .{ format.formatShort(have, &b1).ptr, format.formatShort(entry.cost, &b2).ptr });
        const countW: f32 = @floatFromInt(text.measure(counts, 15));
        const meterY = @min(afterDesc + 28, meterBottom - 34);
        label(hint, x, meterY, w - countW - 4, 16, meterTint);
        label(counts, x + w - countW, meterY, countW, 15, C.text);
        rl.drawRectangleRec(R(x, meterY + 24, w, 6), C.surface1);
        rl.drawRectangleRec(R(x, meterY + 24, w * std.math.clamp(have / entry.cost, 0, 1), 6), meterTint);
    }
    if (n > 0) {
        label(if (requirements) tr("Requirements", "Requisitos") else tr("Leads to", "Abre caminho para"), x, top - 24, w, 16, C.subtext1);
    }
    const left = rl.isKeyPressed(.left) or input.dpadPressed(.left);
    const right = rl.isKeyPressed(.right) or input.dpadPressed(.right);
    const button = R(x, bottom - 58, w, 42);
    if (browser.here.branch != .map and input.gamepadActive() and (left or right)) {
        var spot: usize = n;
        for (0..n) |i| {
            if (rl.checkCollisionPointRec(input.pointerPos(), R(x, top + @as(f32, @floatFromInt(i)) * linkH, w, linkH))) spot = i;
        }
        spot = shift(spot, n + 1, if (left) -1 else 1);
        input.warpCursor(.{ .x = x + w / 2, .y = if (spot == n) button.y + 20 else top + linkH * (@as(f32, @floatFromInt(spot)) + 0.5) });
    }
    for (links[0..n], 0..) |link, i| {
        const rect = R(x, top + linkH * @as(f32, @floatFromInt(i)), w, linkH - 4);
        const hot = rl.checkCollisionPointRec(input.pointerPos(), rect);
        const met = link.current >= link.level;
        const target = upgrade_tree.findNode(link.id).?;
        input.registerHotspot(rect);
        rl.drawRectangleRounded(rect, 0.18, 4, if (hot) C.surface1 else C.surface0);
        const tag = if (requirements) (if (met) tr("Met", "Feito") else rl.textFormat("%d / %d", .{ @as(c_int, link.current), @as(c_int, link.level) })) else if (link.level > 1) rl.textFormat(tr("At Lv %d", "No Nv %d"), .{@as(c_int, link.level)}) else stateLabel(catalog.offer(link.id).status);
        const tagW = @min(115, w * 0.38);
        const ty = rect.y + (rect.height - 15) / 2;
        label(name(target, &buf), x + 9, ty, w - tagW - 34, 15, C.text);
        label(tag, x + w - tagW - 16, ty, tagW - 6, 14, if (requirements) (if (met) C.green else C.peach) else C.sky);
        label(">", x + w - 16, ty, 12, 15, C.subtext1);
        if (hot and input.confirmPressed()) {
            input.consumeConfirm();
            follow(link.id);
            return .none;
        }
    }
    const storage = entry.status == .storage and node.id != upgrade_tree.STORAGE_ID;
    const jump = if (storage) upgrade_tree.STORAGE_ID else firstMissing;
    const canAct = jump != null or entry.status == .ready;
    var priceBuf: [32]u8 = undefined;
    var diffBuf: [32]u8 = undefined;
    var etaBuf: [20]u8 = undefined;
    const price = format.formatShort(entry.cost, &priceBuf);
    const note = switch (entry.status) {
        .locked => rl.textFormat(tr("After requirements · %s honey", "Após requisitos · %s mel"), .{price.ptr}),
        .storage => rl.textFormat(tr("Capacity %s · Need %s", "Capacidade %s · Precisa de %s"), .{ format.formatShort(ctx.resources.honeyCapacity, &diffBuf).ptr, price.ptr }),
        .saving => blk: {
            const diff = format.formatShort(entry.cost - ctx.resources.honey, &diffBuf);
            if (ctx.resources.purchaseWait(entry.cost)) |secs| if (format.formatEta(secs, &etaBuf)) |eta| break :blk rl.textFormat(tr("%s more honey · About %s", "Faltam %s de mel · Cerca de %s"), .{ diff.ptr, eta.ptr });
            break :blk rl.textFormat(tr("Need %s more honey", "Faltam %s de mel"), .{diff.ptr});
        },
        .ready => rl.textFormat(tr("After purchase · %s honey left", "Após compra · Sobram %s de mel"), .{format.formatShort(ctx.resources.honey - entry.cost, &diffBuf).ptr}),
        .maxed => capHint(node),
        .owned => tr("Active in your colony", "Em uso na colônia"),
    };
    label(note, x, bottom - 91, w, 16, color);
    const actionLabel = if (jump) |id| rl.textFormat(tr("Go to %s", "Ver %s"), .{name(upgrade_tree.findNode(id).?, &buf).ptr}) else if (entry.done()) stateLabel(entry.status) else rl.textFormat(if (entry.level > 0) tr("Upgrade · %s honey", "Melhorar · %s mel") else tr("Buy · %s honey", "Comprar · %s mel"), .{price.ptr});
    var size: i32 = 18;
    while (size > 12 and text.measure(actionLabel, size) > @as(i32, @intFromFloat(w - 18))) size -= 1;
    const clicked = widgets.buttonEx(button, actionLabel, .{ .enabled = canAct, .fontSize = size, .face = if (jump != null) C.sky else C.yellow });
    if (canAct and (clicked or (rl.isKeyPressed(.enter) and !rl.isKeyDown(.left_alt)) or input.plantPressed())) {
        if (jump) |id| follow(id) else return .{ .purchase = node.id };
    }
    return .none;
}

/// Multiplier label: two decimals while small, short-suffixed when large.
fn fmtMul(v: f32, buf: []u8) [:0]const u8 {
    if (v < 1000.0) return std.fmt.bufPrintZ(buf, "{d:.2}", .{v}) catch "?";
    return format.formatShort(v, buf);
}

/// "Level cap reached — Ascend raises it" hint for maxed repeatables whose
/// cap grows with ascensions; a plain cap notice for the rest.
fn capHint(node: *const upgrade_tree.Node) [:0]const u8 {
    const r = node.repeat orelse return "";
    if (r.per_ascension > 0) return locale.tr("Ascend to raise the cap", "Ascenda para aumentar o limite");
    return locale.tr("Max level", "Nível máximo");
}

/// Live "Now → Next" line for the tooltip: what the node currently gives and
/// what the next level would give, using the same formulas the game applies.
/// Null for one-shot nodes whose static description already says it all.
fn nodeStatus(ctx: TreeContext, node: *const upgrade_tree.Node, lvl: u16, buf: []u8) ?[:0]const u8 {
    const now = locale.tr("Now", "Agora");
    const nxt = locale.tr("Next", "Próx.");
    const maxed = node.isMaxed(lvl, ctx.ascensions);
    switch (node.effect) {
        .honey_factor_mul => {
            // Both honey nodes are repeatable and accumulate a visible total.
            if (!node.isRepeatable()) return null;
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            const cur = std.math.pow(f32, node.value, @floatFromInt(lvl));
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}", .{ now, fmtMul(cur, &b1), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s}", .{ now, fmtMul(cur, &b1), nxt, fmtMul(cur * node.value, &b2) }) catch null;
        },
        .gardener_chance => {
            const cur = bee_ai_system.gardenerChanceForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {d}%", .{ now, cur }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {d}%  ·  {s}: {d}%", .{ now, cur, nxt, bee_ai_system.gardenerChanceForLevel(lvl + 1) }) catch null;
        },
        .growth_cd_sub => {
            const cur = ctx.resources.growthBoostMaxCooldown;
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {d:.0}s", .{ now, cur }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {d:.0}s  ·  {s}: {d:.0}s", .{ now, cur, nxt, @max(2.0, cur - node.value) }) catch null;
        },
        .storage_add => {
            var b1: [24]u8 = undefined;
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}", .{capHint(node)}) catch null;
            const add = node.value * std.math.pow(f32, upgrade_tree.STORAGE_CAPACITY_GROWTH, @floatFromInt(lvl));
            return std.fmt.bufPrintZ(buf, "{s}: +{s} {s}", .{ nxt, format.formatShort(add, &b1), locale.tr("capacity", "de capacidade") }) catch null;
        },
        .lab_aura => {
            const cur = labs.auraMultiplierForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{d:.2}  ·  {s}", .{ now, cur, capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{d:.2}  ·  {s}: x{d:.2}", .{ now, cur, nxt, labs.auraMultiplierForLevel(lvl + 1) }) catch null;
        },
        .aura_reach => {
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {d:.0} {s}  ·  {s}", .{ now, labs.auraReachForLevel(lvl), locale.tr("tiles", "células"), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {d:.0}  ·  {s}: {d:.0} {s}", .{ now, labs.auraReachForLevel(lvl), nxt, labs.auraReachForLevel(lvl + 1), locale.tr("tiles", "células") }) catch null;
        },
        .flower_growth_mul => {
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}", .{ now, fmtMul(flower_growth_system.growthMulForLevel(lvl), &b1), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s}", .{ now, fmtMul(flower_growth_system.growthMulForLevel(lvl), &b1), nxt, fmtMul(flower_growth_system.growthMulForLevel(lvl + 1), &b2) }) catch null;
        },
        .bee_lifespan_mul => {
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}", .{ now, fmtMul(spawners.beeLifespanMulForLevel(lvl), &b1), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s}", .{ now, fmtMul(spawners.beeLifespanMulForLevel(lvl), &b1), nxt, fmtMul(spawners.beeLifespanMulForLevel(lvl + 1), &b2) }) catch null;
        },
        .rot_chance_sub => {
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {d}%  ·  {s}", .{ now, lifespan_system.rotChanceForLevel(lvl), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {d}%  ·  {s}: {d}%", .{ now, lifespan_system.rotChanceForLevel(lvl), nxt, lifespan_system.rotChanceForLevel(lvl + 1) }) catch null;
        },
        .flower_removal_unlock => {
            const steps = [_][:0]const u8{ locale.tr("cancels plans", "cancela planos"), locale.tr("erases any flower", "tira qualquer flor"), locale.tr("erases what you pick", "tira o que você escolher") };
            const cur = steps[@min(lvl, 2)];
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {s}", .{ now, cur }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {s}  ·  {s}: {s}", .{ now, cur, nxt, steps[@min(lvl + 1, 2)] }) catch null;
        },
        .night_penalty_sub => {
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            const suffix = locale.tr("honey at night", "de mel à noite");
            const cur = bee_ai_system.nightHoneyMulForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s} {s}", .{ now, fmtMul(cur, &b1), suffix }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s} {s}", .{ now, fmtMul(cur, &b1), nxt, fmtMul(bee_ai_system.nightHoneyMulForLevel(lvl + 1), &b2), suffix }) catch null;
        },
        .bee_speed_mul => {
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            const cur = bee_ai_system.beeSpeedMulForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}", .{ now, fmtMul(cur, &b1), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s}", .{ now, fmtMul(cur, &b1), nxt, fmtMul(bee_ai_system.beeSpeedMulForLevel(lvl + 1), &b2) }) catch null;
        },
        .bee_training => {
            var b1: [24]u8 = undefined;
            var b2: [24]u8 = undefined;
            const cur = bee_ai_system.trainingMulForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}", .{ now, fmtMul(cur, &b1), capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: x{s}  ·  {s}: x{s}", .{ now, fmtMul(cur, &b1), nxt, fmtMul(bee_ai_system.trainingMulForLevel(lvl + 1), &b2) }) catch null;
        },
        .bee_carry_add => {
            const per = locale.tr("flowers per trip", "flores por viagem");
            const cur = bee_ai_system.bagCapacityForLevel(lvl);
            if (maxed) return std.fmt.bufPrintZ(buf, "{s}: {d} {s}  ·  {s}", .{ now, cur, per, capHint(node) }) catch null;
            return std.fmt.bufPrintZ(buf, "{s}: {d}  ·  {s}: {d} {s}", .{ now, cur, nxt, bee_ai_system.bagCapacityForLevel(lvl + 1), per }) catch null;
        },
        .bulk_buy_tier => {
            const hud = @import("action_hud.zig");
            const nextIdx = hud.BASE_QTY_COUNT + @as(usize, lvl);
            if (nextIdx >= hud.BUY_QTYS.len) return null;
            return std.fmt.bufPrintZ(buf, "{s}: {s} x{d}", .{ nxt, locale.tr("adds the option", "adiciona a opção"), hud.BUY_QTYS[nextIdx] }) catch null;
        },
        else => return null,
    }
}
