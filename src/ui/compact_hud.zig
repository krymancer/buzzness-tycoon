//! The meadow keeps a small toolbar and a single newspaper entrance.
//! Buying still goes through action_hud and the normal transaction handler.
const std = @import("std");
const paint_color = @import("../color.zig");
const rl = @import("raylib");
const input = @import("../input.zig");
const text = @import("../text.zig");
const tr = @import("../localization.zig").tr;
const format = @import("../format.zig");
const C = @import("../theme.zig").Ui;
const tv = @import("../bee_tv.zig");
const icons = @import("icons.zig");
const art = @import("field_art.zig");
const hud = @import("action_hud.zig");
const reporters = @import("reporters.zig");
const R = rl.Rectangle.init;
const V = rl.Vector2.init;

const Tab = enum { bees, garden, research, manual };
const tabs = std.enums.values(Tab);
pub const dockSpace: f32 = 62;
pub fn bar(w: f32, h: f32) rl.Rectangle {
    const width = @min(594, w - 28);
    return R(@round((w - width) / 2), h - 64, width, 50);
}
pub fn honeyWidth(w: f32) f32 {
    return @min(362, w - 309);
}

fn button(box: rl.Rectangle, selected: bool, accent: rl.Color) bool {
    input.registerBlock(box);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), box);
    const down = hot and input.confirmDown();
    rl.drawRectangleRounded(box, 0.2, 5, if (down or selected) C.surface1 else if (hot) C.surface0 else paint_color.fade(C.mantle, 0.94));
    rl.drawRectangleRoundedLinesEx(box, 0.2, 5, if (hot or selected) 2 else 1, if (hot or selected) accent else C.surface1);
    if (hot and input.confirmPressed()) {
        input.consumeConfirm();
        return true;
    }
    return false;
}

fn fit(value: [:0]const u8, x: f32, y: f32, w: f32, sz: i32, col: rl.Color) void {
    var size = sz;
    while (size > 11 and @as(f32, @floatFromInt(text.measure(value, size))) > w) size -= 1;
    text.draw(value, @intFromFloat(x), @intFromFloat(y), size, col);
}

pub const State = struct {
    shop: bool = false,
    rise: f32 = 0,
    hover: ?Tab = null,
    hoverTime: f32 = 0,
    growTime: f32 = 0,
    newsTime: f32 = 0,

    pub fn dismiss(self: *State) void {
        self.* = .{};
    }

    pub fn toggleShop(self: *State) void {
        self.shop = !self.shop;
        self.rise = 0;
        self.hoverTime = 0;
    }

    pub fn draw(self: *State, ctx: hud.Context, broadcast: *const tv.State, painting: bool, unread: bool) hud.Action {
        if (!ctx.inputEnabled) return .none;
        const dt = @min(0.1, rl.getFrameTime());
        const pad = input.gamepadActive();
        const mouse = input.pointerPos();
        const w = ctx.screenWidth;
        const h = ctx.screenHeight;
        const dock = bar(w, h);
        const pitch = (dock.width + 6) / 4;
        const labels = [_][:0]const u8{ tr("Bees", "Abelhas"), tr("Garden", "Jardim"), tr("Research", "Pesquisa"), tr("Book", "Manual") };
        const colors = [_]rl.Color{ C.yellow, C.green, C.mauve, C.peach };
        var action: hud.Action = .none;
        var hover: ?Tab = null;
        var hoverBox: rl.Rectangle = undefined;
        var colony: u64 = 0;
        for (ctx.beeTypeCounts) |count| colony += count;
        const few = colony <= hud.FEW_BEES;
        input.registerBlock(dock);
        for (tabs, 0..) |tab, i| {
            const box = R(dock.x + @round(pitch * @as(f32, @floatFromInt(i))), dock.y, pitch - 6, dock.height);
            const selected = (self.shop and tab == .bees) or (painting and tab == .garden);
            if (button(box, selected, colors[i])) action = switch (tab) {
                .bees => .toggle_shop,
                .garden => .open_garden,
                .research => .open_tree,
                .manual => .open_book,
            };
            if (rl.checkCollisionPointRec(mouse, box)) {
                hover = tab;
                hoverBox = box;
            }
            var aux: [32]u8 = undefined;
            const extra: ?[:0]const u8 = switch (tab) {
                .bees => blk: {
                    const bulk = hud.effectiveBuyQty();
                    break :blk if (bulk > 1) hud.qtyLabel(bulk, &aux) else format.formatShort(@floatFromInt(colony), &aux);
                },
                .research => if (ctx.affordable > 0) rl.textFormat("%d", .{@as(c_int, @intCast(ctx.affordable))}) else null,
                else => null,
            };
            // Icon, label and badge sit together in the middle of the button.
            const badge: f32 = if (extra) |v| @min(54, @as(f32, @floatFromInt(text.measure(v, 14))) + 10) else 0;
            const room = box.width - 44 - (if (extra != null) badge + 8 else 0);
            const labelWidth = @min(room, @as(f32, @floatFromInt(text.measure(labels[i], 17))));
            const group = 34 + labelWidth + (if (extra != null) badge + 8 else 0);
            const left = @round(box.x + (box.width - group) / 2);
            const x = left + 12;
            const y = box.y + box.height / 2;
            switch (tab) {
                .bees => art.tab(ctx.textures, .bees, x, y, 1.08),
                .garden => art.tab(ctx.textures, .garden, x, y, 1.12),
                .research => icons.drawAura(x, y, 11, C.mauve),
                .manual => {
                    art.tinyBook(x, y, 1.6);
                    if (unread) rl.drawCircleV(V(box.x + box.width - 12, box.y + 11), 4, C.honey);
                },
            }
            if (extra) |v| {
                const right = left + group - badge;
                const alarm = few and tab == .bees;
                rl.drawRectangleRounded(R(right, y - 11, badge, 22), 0.25, 4, if (alarm) C.red else C.surface0);
                fit(v, right + 5, y - 7, badge - 9, 14, if (alarm) C.base else colors[i]);
            }
            fit(labels[i], left + 34, y - 8, labelWidth + 1, 17, colors[i]);
        }
        self.hoverTime = if (hover != null and self.hover == hover) self.hoverTime + dt else 0;
        self.hover = hover;
        if (hover != null and self.hoverTime >= 0.42 and !self.shop and !painting and !ctx.busyFooter) {
            const help = switch (hover.?) {
                .bees => if (pad) tr("D-pad · Hire    LB/RB · Qty", "Direcional · Comprar    LB/RB · Qtd.") else tr("Q · Shop    1-4 · Hire", "Q · Loja    1-4 · Comprar"),
                .garden => if (pad) tr("X · Plant on tile", "X · Plantar na célula") else tr("P · Plant    G · Brushes", "P · Plantar    G · Pincéis"),
                .research => if (pad) tr("Y · Research tree", "Y · Árvore de pesquisa") else tr("T · Research tree", "T · Árvore de pesquisa"),
                .manual => if (pad) tr("Start then Y · Handbook", "Start e Y · Manual") else tr("F1 · Handbook    B · Discoveries", "F1 · Manual    B · Descobertas"),
            };
            const length: f32 = @floatFromInt(text.measure(help, 14) + 22);
            const x = std.math.clamp(hoverBox.x + (hoverBox.width - length) / 2, 8, w - length - 8);
            rl.drawRectangleRounded(R(x, dock.y - 37, length, 31), 0.22, 4, C.mantle);
            fit(help, x + 11, dock.y - 29, length - 20, 14, C.text);
        }

        // Bees live a minute or two. Say so before the honey stops.
        if (few and !self.shop and !painting and !ctx.busyFooter and self.hoverTime < 0.42) {
            const n: c_int = @intCast(colony);
            const line = if (colony == 0 and ctx.resources.honey < @import("../spawners.zig").BEE_TYPE_COSTS.get(.worker))
                tr("No bees left · Clear withered flowers for honey", "Sem abelhas · Limpe flores murchas para ganhar mel")
            else if (colony == 0)
                (if (pad) tr("No bees left · Hire with D-pad up", "Sem abelhas · Compre com direcional cima") else tr("No bees left · Hire one with 1", "Sem abelhas · Compre com a tecla 1"))
            else if (colony == 1)
                (if (pad) tr("1 bee left · Hire with D-pad up", "Resta 1 abelha · Compre com direcional cima") else tr("1 bee left · Hire more with 1", "Resta 1 abelha · Compre com a tecla 1"))
            else
                rl.textFormat(if (pad) tr("%d bees left · Hire with D-pad up", "Restam %d abelhas · Compre com direcional cima") else tr("%d bees left · Hire more with 1", "Restam %d abelhas · Compre com a tecla 1"), .{n});
            const length: f32 = @floatFromInt(text.measure(line, 15) + 26);
            const box = R(std.math.clamp(dock.x, 8, @max(8, w - length - 8)), dock.y - 39, length, 32);
            if (button(box, false, C.red)) action = .toggle_shop;
            fit(line, box.x + 13, box.y + 8, length - 20, 15, C.red);
        }

        const pause = R(w - 56, 12, 44, 44);
        if (button(pause, false, C.text)) action = .pause;
        for ([_]f32{ 14, 25 }) |dx| rl.drawRectangleRec(R(pause.x + dx, 25, 6, 18), C.text);
        const launch = R(w - 241, 12, 178, 44);
        if (button(launch, false, C.yellow)) action = .open_paper;
        const a = ctx.calendar;
        const live = broadcast.mode == .vote or @import("../golden_flower.zig").active;
        const host: reporters.Host = if (live) .bea else if (a.migration()) .polly else @enumFromInt(a.local() / 15 % 4);
        reporters.draw(host, @intFromFloat(launch.x + 6), 16, 2, live);
        const logo = if (pad) tr("News  [View]", "Jornal  [View]") else tr("Bee TV  [J]", "TV Abelha  [J]");
        fit(logo, launch.x + 48, 17, 122, 15, C.yellow);
        const next = if (broadcast.challenge.pending) broadcast.remaining - 120 else broadcast.remaining;
        const preview = self.newsTime >= 0.38 and !live and broadcast.mode == .regular and broadcast.challenge.left <= 0;
        const status = if (preview) rl.textFormat(if (broadcast.challenge.pending) tr("Run in %ds", "Meta em %ds") else tr("Vote in %ds", "Voto em %ds"), .{@as(c_int, @intFromFloat(@ceil(@max(0, next))))}) else if (live) tr("Live now", "Ao vivo") else if (a.migration()) tr("Pollen +50%", "Pólen +50%") else a.season().name();
        // On narrow screens the cooldown borrows the second line instead
        // of covering a live vote or a weather bulletin.
        var sharedStatus = false;
        self.newsTime = if (rl.checkCollisionPointRec(mouse, launch)) self.newsTime + dt else 0;
        if (ctx.treeState.hasEffect(.growth_boost_unlock)) {
            const grow = R(w - 292, 12, 44, 44);
            input.registerBlock(grow);
            const ready = ctx.resources.canUseGrowthBoost();
            const center = V(grow.x + 22, 34);
            rl.drawCircleV(center, 21, paint_color.fade(C.mantle, 0.94));
            rl.drawRing(center, 17, 20, 0, 360, 40, C.surface1);
            const progress = std.math.clamp(1 - ctx.resources.getCooldownPercent(), 0, 1);
            if (progress > 0) rl.drawRing(center, 17, 20, -90, -90 + progress * 360, 40, C.green);
            icons.drawSprout(center.x, center.y + 9, 18, if (ready) C.green else C.subtext1);
            self.growTime = if (rl.checkCollisionPointRec(mouse, grow)) self.growTime + dt else 0;
            if (self.growTime >= 0.32) {
                const hint = if (ready) tr("Instant Grow · Ready", "Crescer · Pronto") else rl.textFormat(tr("Instant Grow · %.1fs", "Crescer · %.1fs"), .{ctx.resources.growthBoostCooldown});
                const len: f32 = @floatFromInt(text.measure(hint, 14) + 18);
                const tx = grow.x - len - 6;
                if (tx > honeyWidth(w) + 12) {
                    rl.drawRectangleRounded(R(tx, 19, len, 30), 0.25, 4, C.mantle);
                    fit(hint, tx + 9, 27, len - 14, 14, C.green);
                } else {
                    sharedStatus = true;
                    fit(hint, launch.x + 48, 36, 122, 13, C.green);
                }
            }
        }
        if (!sharedStatus) fit(status, launch.x + 48, 36, 122, 14, if (live) C.peach else C.green);
        if (self.shop) {
            self.rise = @min(1, self.rise + dt * 6);
            const slide = 12 * (1 - self.rise) * (1 - self.rise);
            const shopAction = hud.drawShop(ctx, dock.x, slide);
            if (shopAction != .none) action = shopAction;
        }
        return action;
    }
};

test "compact HUD keeps the top controls and four touch targets apart at every supported width" {
    for ([_]f32{ 660, 800, 960, 1152, 1280, 1920 }) |width| {
        const r = bar(width, 600);
        try std.testing.expect(12 + honeyWidth(width) < width - 292);
        try std.testing.expect(r.x >= 12 and r.x + r.width <= width - 12 and r.height >= 44);
        try std.testing.expect((r.width + 6) / 4 - 6 >= 128);
        try std.testing.expect(r.x + 228 + 8 + 290 < width);
    }
}
