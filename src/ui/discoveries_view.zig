//! Full-screen Discoveries book: every achievement as a card (silhouette
//! until earned, hidden ones show as "???"), with progress bars for the
//! milestone ones, and the profile's lifetime counters along the bottom.
//! Mirrors the Steam list 1:1 so goals are visible without the overlay.

const rl = @import("raylib");
const std = @import("std");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const locale = @import("../localization.zig");
const format = @import("../format.zig");
const icons = @import("icons.zig");
const input = @import("../input.zig");
const widgets = @import("widgets.zig");
const clock = @import("../clock.zig");
const achievements = @import("../achievements.zig");

pub const Action = enum { none, close };

pub const Context = struct {
    screenWidth: f32,
    screenHeight: f32,
    tracker: *const achievements.Tracker,
    stats: *const achievements.Stats,
    harvestCrew: [4]u32,
    harvestSupers: u32,
};

const MAX_CONTENT_W: f32 = 1400;
var scroll: f32 = 0;
const Filter = enum { all, remaining, earned };
var filter: Filter = .all;

fn cards(tracker: *const achievements.Tracker, mode: Filter, buf: *[achievements.COUNT]achievements.Id) []const achievements.Id {
    var n: usize = 0;
    for (achievements.DEFS) |d| {
        if (mode != .all and tracker.isUnlocked(d.id) != (mode == .earned)) continue;
        buf[n] = d.id;
        n += 1;
    }
    return buf[0..n];
}

test "book partitions cards in display order including secrets" {
    var tracker: achievements.Tracker = .{};
    var buf: [achievements.COUNT]achievements.Id = undefined;
    try std.testing.expectEqual(0, cards(&tracker, .earned, &buf).len);
    tracker.unlocked[@intFromEnum(achievements.Id.first_drop)] = true;
    try std.testing.expectEqualSlices(achievements.Id, &.{.first_drop}, cards(&tracker, .earned, &buf));
    const remaining = cards(&tracker, .remaining, &buf);
    try std.testing.expectEqual(achievements.COUNT - 1, remaining.len);
    for (remaining, achievements.DEFS[1..]) |id, d| try std.testing.expectEqual(d.id, id);
    tracker.unlocked = @splat(true);
    try std.testing.expectEqual(0, cards(&tracker, .remaining, &buf).len);
    try std.testing.expectEqual(achievements.COUNT, cards(&tracker, .all, &buf).len);
}
const ui_scale = @import("../ui_scale.zig");

fn lerpColor(a: rl.Color, b: rl.Color, t: f32) rl.Color {
    const lerp = struct {
        fn f(x: u8, y: u8, k: f32) u8 {
            return @intFromFloat(@as(f32, @floatFromInt(x)) + (@as(f32, @floatFromInt(y)) - @as(f32, @floatFromInt(x))) * k);
        }
    }.f;
    return rl.Color.init(lerp(a.r, b.r, t), lerp(a.g, b.g, t), lerp(a.b, b.b, t), 255);
}

/// Draw a line at `size`, stepping the font down (to a floor of 10) until it fits.
fn drawFitted(line: [:0]const u8, x: i32, y: i32, size: i32, maxW: i32, color: rl.Color) void {
    var s = size;
    while (s > 10 and text.measure(line, s) > maxW) s -= 1;
    text.draw(line, x, y + @divFloor(size - s, 2), s, color);
}

pub fn draw(ctx: Context) Action {
    const C = theme.CatppuccinMocha.Color;
    const now: f32 = @floatCast(clock.time());
    const W = ctx.screenWidth;
    const H = ctx.screenHeight;
    input.registerBlock(rl.Rectangle.init(0, 0, W, H));

    rl.drawRectangle(0, 0, @intFromFloat(W), @intFromFloat(H), C.mantle);
    const breathe = 0.5 + 0.5 * @sin(now * 1.6);
    rl.drawRectangle(0, 0, @intFromFloat(W), 3, lerpColor(C.yellow, C.peach, breathe));

    const title = locale.tr("Discoveries", "Descobertas");
    text.draw(title, @as(i32, @intFromFloat(W / 2)) - @divFloor(text.measure(title, 32), 2), 10, 32, C.yellow);

    const found = ctx.tracker.unlockedCount();
    const countLabel = rl.textFormat(locale.tr("%d/%d found", "%d/%d encontradas"), .{ @as(c_int, @intCast(found)), @as(c_int, achievements.COUNT) });
    const cw: f32 = @floatFromInt(text.measure(countLabel, 19));
    const pill = rl.Rectangle.init(W - 16 - (cw + 28), 14, cw + 28, 36);
    rl.drawRectangleRounded(pill, 0.5, 8, C.surface0);
    rl.drawRectangleRoundedLinesEx(pill, 0.5, 8, 1, C.surface2);
    text.draw(countLabel, @intFromFloat(pill.x + 14), @intFromFloat(pill.y + 8), 19, C.subtext1);

    const modes = [_]Filter{ .all, .remaining, .earned };
    const labels = [_][:0]const u8{ locale.tr("All", "Todas"), locale.tr("Remaining", "Pendentes"), locale.tr("Found", "Encontradas") };
    const previous = filter;
    filter = modes[@intCast(@mod(@as(i32, @intFromEnum(filter)) + input.shoulderCycle(), 3))];
    for (modes, labels, 0..) |mode, label, i| {
        const rect = rl.Rectangle.init(16 + 130 * @as(f32, @floatFromInt(i)), H - 58, 122, 44);
        const active = mode == filter;
        if (widgets.buttonEx(rect, label, .{
            .fontSize = 16,
            .face = if (active) C.yellow else C.surface1,
            .textColor = if (active) C.base else C.text,
        })) filter = mode;
    }
    if (previous != filter) scroll = 0;
    var buf: [achievements.COUNT]achievements.Id = undefined;
    const visible = cards(ctx.tracker, filter, &buf);

    // Cards.
    const contentW: f32 = @min(W - 40, MAX_CONTENT_W);
    const contentX = (W - contentW) / 2;
    const contentY: f32 = 125;
    const left: i32 = @intFromFloat(contentX + 12);
    const available: i32 = @intFromFloat(contentW - 24);
    rl.drawRectangleRounded(rl.Rectangle.init(contentX, 61, contentW, 55), 0.14, 5, C.base);
    const points = ctx.stats.harvestPoints;
    const rate = achievements.harvestRate(ctx.harvestCrew, ctx.harvestSupers);
    const progress = rl.textFormat(locale.tr("Royal Harvest   %d / %d", "Colheita Real   %d / %d"), .{ @as(c_int, @intCast(points)), @as(c_int, achievements.HARVEST_GOAL) });
    text.draw(progress, left, 68, 17, C.yellow);
    const info = if (ctx.stats.prestigeCount == 0) locale.tr("Prestige once to start. Earn points by delivering pollen every 5s.", "Faça um prestígio para começar. Entregue pólen a cada 5s para ganhar pontos.") else if (points >= achievements.HARVEST_GOAL) locale.tr("Harvest complete!", "Colheita completa!") else locale.tr("Every 5s with deliveries: 2 pts   +1 for 100 of each bee   +1 for 8 SUPER flowers", "A cada 5s com entregas: 2 pts   +1 por 100 de cada abelha   +1 por 8 SUPERflores");
    drawFitted(info, left, 92, 14, available, C.subtext1);
    if (ctx.stats.prestigeCount > 0 and points < achievements.HARVEST_GOAL) {
        const rateText = rl.textFormat(locale.tr("+%d per harvest", "+%d por colheita"), .{@as(c_int, @intCast(rate))});
        text.draw(rateText, left + available - text.measure(rateText, 16), 69, 16, C.teal);
    }
    const statsH: f32 = 44;
    const contentH = H - contentY - 78 - statsH;
    const cols: usize = if (contentW >= 1000) 3 else 2;
    const gap: f32 = 12;
    const cardW = (contentW - gap * @as(f32, @floatFromInt(cols - 1))) / @as(f32, @floatFromInt(cols));
    const rows: usize = (visible.len + cols - 1) / cols;
    const cardH: f32 = 112;
    const totalH = @as(f32, @floatFromInt(rows)) * (cardH + gap) - gap;
    scroll = std.math.clamp(scroll - rl.getMouseWheelMoveV().y * 40 + input.cameraPan().y, 0, @max(0, totalH - contentH));
    ui_scale.beginScissor(contentX, contentY, contentW, contentH);
    const compact = cardH < 66;

    if (visible.len == 0) {
        const message = if (filter == .earned) locale.tr("Earn your first discovery by collecting honey.", "Colete mel para fazer sua primeira descoberta.") else locale.tr("You found every discovery!", "Você encontrou todas as descobertas!");
        text.draw(message, @divFloor(@as(i32, @intFromFloat(W)) - text.measure(message, 18), 2), @intFromFloat(contentY + contentH / 2 - 9), 18, C.yellow);
    }
    for (visible, 0..) |id, i| {
        const d = achievements.def(id);
        const col = i % cols;
        const row = i / cols;
        const x = contentX + @as(f32, @floatFromInt(col)) * (cardW + gap);
        const y = contentY + @as(f32, @floatFromInt(row)) * (cardH + gap) - scroll;
        if (y + cardH < contentY or y > contentY + contentH) continue;
        const rect = rl.Rectangle.init(x, y, cardW, cardH);
        const unlocked = ctx.tracker.isUnlocked(d.id);
        const secret = d.hidden and !unlocked;

        rl.drawRectangleRounded(rect, 0.12, 6, if (unlocked) C.surface0 else C.base);
        rl.drawRectangleRoundedLinesEx(rect, 0.12, 6, if (unlocked) 2 else 1, if (unlocked) C.yellow else C.surface1);

        // Badge: crown when found, a dim disc with "?" otherwise.
        const badge: f32 = @min(44, cardH - 12);
        const bx = x + 10;
        const by = y + (cardH - badge) / 2;
        rl.drawRectangleRounded(rl.Rectangle.init(bx, by, badge, badge), 0.3, 6, C.mantle);
        if (unlocked) {
            icons.drawCrown(bx + badge / 2, by + badge / 2, badge * 0.55, C.yellow, C.pink);
        } else {
            rl.drawCircleV(rl.Vector2.init(bx + badge / 2, by + badge / 2), badge * 0.3, C.surface1);
            const q = "?";
            text.draw(q, @as(i32, @intFromFloat(bx + badge / 2)) - @divFloor(text.measure(q, 18), 2), @intFromFloat(by + badge / 2 - 10), 18, C.overlay0);
        }

        const tx: i32 = @intFromFloat(bx + badge + 10);
        const avail: i32 = @intFromFloat(x + cardW - 12 - (bx + badge + 10));
        const nameY: f32 = if (compact) 5 else 9;
        const descY: f32 = if (compact) 24 else 32;
        const nameSize: i32 = if (compact) 16 else 18;
        const descSize: i32 = if (compact) 12 else 13;
        const nameText = if (secret) "???" else achievements.name(d.id);
        const descText = if (secret) locale.tr("Hidden until you stumble on it.", "Escondida até você tropeçar nela.") else achievements.description(d.id);
        drawFitted(nameText, tx, @intFromFloat(y + nameY), nameSize, avail, if (unlocked) C.yellow else C.subtext1);
        _ = text.wrapped(descText, @floatFromInt(tx), y + descY, @floatFromInt(avail), descSize, if (unlocked) C.subtext0 else C.overlay1, 4);

        // Progress strip for milestone achievements still in progress.
        if (!unlocked and !secret) {
            if (d.progress) |p| {
                const have = ctx.stats.get(p.stat);
                const frac: f32 = @floatCast(std.math.clamp(have / p.target, 0, 1));
                const sx = @as(f32, @floatFromInt(tx));
                const sw = @as(f32, @floatFromInt(avail));
                const sy = y + cardH - 9;
                rl.drawRectangleRounded(rl.Rectangle.init(sx, sy, sw, 4), 0.5, 4, C.surface1);
                if (frac > 0) rl.drawRectangleRounded(rl.Rectangle.init(sx, sy, sw * frac, 4), 0.5, 4, C.teal);
                var b1: [32]u8 = undefined;
                var b2: [32]u8 = undefined;
                const prog = rl.textFormat("%s / %s", .{ format.formatShort(have, &b1).ptr, format.formatShort(p.target, &b2).ptr });
                const pw = text.measure(prog, 11);
                text.draw(prog, @as(i32, @intFromFloat(x + cardW - 12)) - pw, @intFromFloat(y + nameY + 3), 11, C.teal);
            }
        }
    }

    ui_scale.endScissor();

    if (totalH > contentH) {
        const thumbH = contentH * contentH / totalH;
        const trackX = contentX + contentW + 7;
        rl.drawRectangleRec(rl.Rectangle.init(trackX, contentY, 4, contentH), C.surface1);
        rl.drawRectangleRec(rl.Rectangle.init(trackX, contentY + scroll * contentH / totalH, 4, thumbH), C.teal);
    }

    // Lifetime counters.
    {
        const sy = contentY + contentH + 10;
        var b1: [32]u8 = undefined;
        var b2: [32]u8 = undefined;
        var b3: [32]u8 = undefined;
        var b4: [32]u8 = undefined;
        var b5: [32]u8 = undefined;
        const line = rl.textFormat(
            locale.tr("All runs   ·   Honey %s   ·   Prestiges %s   ·   SUPER merges %s   ·   Gardener clears %s   ·   Peak bees %s", "Todas as partidas   ·   Mel %s   ·   Prestígios %s   ·   Fusões %s   ·   Limpezas das jardineiras %s   ·   Máx. de abelhas %s"),
            .{
                format.formatShort(ctx.stats.lifetimeHoney, &b1).ptr,
                format.formatShort(@floatFromInt(ctx.stats.prestigeCount), &b2).ptr,
                format.formatShort(@floatFromInt(ctx.stats.superFlowersMerged), &b3).ptr,
                format.formatShort(@floatFromInt(ctx.stats.rottenCleared), &b4).ptr,
                format.formatShort(@floatFromInt(ctx.stats.maxBeesAlive), &b5).ptr,
            },
        );
        drawFitted(line, @intFromFloat(contentX), @intFromFloat(sy + 8), 15, @intFromFloat(contentW), C.subtext0);
    }

    var action: Action = .none;
    const closeW: f32 = 140;
    const closeH: f32 = 44;
    if (widgets.button(rl.Rectangle.init(W - closeW - 14, H - closeH - 14, closeW, closeH), locale.tr("Close", "Fechar"))) {
        action = .close;
    }
    const hint = locale.tr("Scroll / right stick to browse", "Role / stick direito para navegar");
    if (W >= 860) text.draw(hint, 416, @intFromFloat(H - closeH - 14 + 14), 14, C.overlay1);
    if (W < 860) text.draw("Tab / LB / RB", 408, @intFromFloat(H - 42), 12, C.overlay1);
    return action;
}
