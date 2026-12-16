const golden = @import("../golden_flower.zig");
const std = @import("std");
const rl = @import("raylib");
const input = @import("../input.zig");
const C = @import("../theme.zig").CatppuccinMocha.Color;
const text = @import("../text.zig");
const tr = @import("../localization.zig").tr;
const widgets = @import("widgets.zig");
const calendar = @import("../almanac.zig");
const reporters = @import("reporters.zig");
const fmt = @import("../format.zig").formatShort;
const R = rl.Rectangle.init;
pub const Page = enum { today, market, garden, stats, archive };

pub fn cyclePage(page: Page, direction: i32) Page {
    return @enumFromInt(@mod(@as(i32, @intFromEnum(page)) + direction, @as(i32, @typeInfo(Page).@"enum".fields.len)));
}

test "bumper navigation wraps through every Daily Buzz page" {
    try std.testing.expectEqual(Page.archive, cyclePage(.today, -1));
    try std.testing.expectEqual(Page.today, cyclePage(.archive, 1));
    try std.testing.expectEqual(Page.market, cyclePage(.today, 1));
    try std.testing.expectEqual(Page.stats, cyclePage(.archive, -1));
}

fn line(label: [:0]const u8, x: f32, y: f32, w: f32, size: i32, color: rl.Color) void {
    var s = size;
    while (s > 10 and text.measure(label, s) > @as(i32, @intFromFloat(w))) s -= 1;
    text.draw(label, @intFromFloat(x), @intFromFloat(y), s, color);
}

pub fn launcher(game: anytype, statusWidth: f32) bool {
    const x = 20 + @min(440, @max(260, game.width * 0.48 - 20));
    const w = @min(196, game.width - x - statusWidth - 20);
    if (w < 52) return false;
    const rect = R(x, 12, w, 48);
    input.registerBlock(rect);
    input.registerHotspot(rect);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), rect);
    rl.drawRectangleRounded(rect, 0.18, 4, if (hot) C.surface1 else C.mantle);
    const a = &game.calendar;
    line(if (w < 116) tr("News", "Jornal") else if (input.gamepadActive()) tr("News  [View]", "Jornal  [View]") else tr("Daily Buzz  [J]", "Jornal  [J]"), x + 9, 18, w - 18, 16, C.yellow);
    const status = if (w < 116) (if (a.migration()) "+50%" else tr("Open", "Abrir")) else switch (liveAction(game.broadcast.mode == .vote, golden.active, game.resources.isAtCapacity())) {
        .vote => tr("Vote now", "Vote agora"),
        .flower => tr("Find flower", "Localizar flor"),
        .full => tr("Storage full", "Armazém cheio"),
        .none => if (a.migration()) tr("Butterflies +50%", "Borboletas +50%") else a.season().name(),
    };
    line(status, x + 9, 38, w - 18, 14, C.green);
    if (hot and input.confirmPressed()) {
        input.consumeConfirm();
        return true;
    }
    return false;
}

fn button(a: *calendar.State, r: anytype, x: f32, y: f32, w: f32, label: [:0]const u8, action: calendar.State.Action, enabled: bool) void {
    if (widgets.buttonEx(R(x, y, w, 36), label, .{ .enabled = enabled, .fontSize = 15 })) {
        _ = a.act(action, r);
    }
}

pub const Result = enum { stay, close, find };

const Live = enum { none, vote, flower, full };

fn liveAction(vote: bool, flower: bool, full: bool) Live {
    if (flower) return if (full) .full else .flower;
    return if (vote) .vote else .none;
}

test "live actions keep full storage from wasting a flower" {
    try std.testing.expectEqual(Live.none, liveAction(false, false, false));
    try std.testing.expectEqual(Live.vote, liveAction(true, false, true));
    try std.testing.expectEqual(Live.flower, liveAction(false, true, false));
    try std.testing.expectEqual(Live.full, liveAction(false, true, true));
}

fn liveButton(l: f32, top: f32, w: f32, index: usize) rl.Rectangle {
    const half = (w - 12) / 2;
    return R(l + @as(f32, @floatFromInt(index)) * (half + 12), top + 168, half, 43);
}

fn drawLive(game: anytype, live: Live, l: f32, top: f32, w: f32) Result {
    const vote = live == .vote;
    const seconds: c_int = @intFromFloat(@ceil(if (vote) game.broadcast.remaining else golden.lifeLeft));
    const title = if (vote) tr("Viewer vote · Choose a 20s boost", "Votação · Escolha um bônus de 20s") else if (golden.rainbow) tr("Rainbow flower", "Flor arco-íris") else tr("Golden flower", "Flor dourada");
    line(rl.textFormat(tr("%s   ·   %ds left (paused)", "%s   ·   %ds restantes (pausa)"), .{ title.ptr, seconds }), l, top + 123, w, 18, C.yellow);
    if (vote) {
        if (widgets.buttonEx(liveButton(l, top, w, 0), tr("+50% honey", "+50% mel"), .{ .fontSize = 16 })) {
            game.broadcast.choose(.honey);
            return .close;
        }
        if (widgets.buttonEx(liveButton(l, top, w, 1), tr("2x growth and refill", "2x crescimento e pólen"), .{ .fontSize = 16, .face = C.green })) {
            game.broadcast.choose(.bloom);
            return .close;
        }
    } else if (live == .full) {
        line(tr("Storage full. Spend honey in Market, then return here.", "Armazém cheio. Gaste mel na Bolsa e volte aqui."), l, top + 173, w, 17, C.peach);
    } else {
        if (widgets.buttonEx(liveButton(l, top, w, 0), tr("Find flower", "Localizar flor"), .{ .fontSize = 16, .face = C.green })) return .find;
        line(if (input.gamepadActive()) tr("Press A again to pick it", "Aperte A de novo para colher") else tr("Click the flower to pick it", "Clique na flor para colher"), l + w / 2 + 9, top + 180, w / 2 - 10, 16, C.text);
    }
    return .stay;
}

pub fn draw(game: anytype, page: *Page) Result {
    defer input.drawMenuFocus();
    const a = &game.calendar;
    const r = &game.resources;
    const w = @min(778, game.width - 26);
    const x = @floor((game.width - w) / 2);
    const y = @floor((game.height - 538) / 2);
    const l = x + 24;
    const content = w - 48;
    rl.drawRectangleRec(R(0, 0, game.width, game.height), rl.colorAlpha(C.crust, 0.69));
    const rect = R(x, y, w, 538);
    input.registerBlock(rect);
    rl.drawRectangleRounded(rect, 0.045, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(rect, 0.045, 6, 2, C.surface2);
    line(tr("THE DAILY BUZZ", "O ZUMZUM DIÁRIO"), l, y + 17, content - 230, 32, C.yellow);
    line(a.season().name(), x + w - 218, y + 26, 120, 18, C.green);
    if (widgets.buttonEx(R(x + w - 83, y + 16, 60, 34), "X", .{ .fontSize = 16 })) return .close;
    const labels = [_][:0]const u8{ tr("Today", "Hoje"), tr("Market", "Bolsa"), tr("Flowers", "Flores"), tr("Colony", "Colônia"), tr("Archive", "Arquivo") };
    const col = (content + 6) / 5;
    const top = y + 120;
    const live = liveAction(game.broadcast.mode == .vote, golden.active, r.isAtCapacity());
    if (game.focusPaper) {
        if (page.* == .today and (live == .vote or live == .flower)) {
            const first = liveButton(l, top, content, 0);
            input.warpCursor(.{ .x = first.x + first.width / 2, .y = first.y + first.height / 2 });
        } else {
            input.warpCursor(.{ .x = l + col * (@as(f32, @floatFromInt(@intFromEnum(page.*))) + 0.5) - 3, .y = y + 81 });
        }
        game.focusPaper = false;
    }
    for (labels, 0..) |label, i| {
        if (widgets.segment(R(l + col * @as(f32, @floatFromInt(i)), y + 63, col - 6, 37), label, @intFromEnum(page.*) == i)) page.* = @enumFromInt(i);
    }
    var buf: [64]u8 = undefined;
    var aux: [64]u8 = undefined;
    const price: c_int = a.market();
    const seconds: c_int = @intCast(300 - a.local());

    switch (page.*) {
        .today => {
            reporters.draw(if (golden.active) .bud else if (live == .vote) .bea else if (a.migration()) .polly else .bea, @intFromFloat(l + 8), @intFromFloat(top), 5, true);
            const headline = if (golden.active) tr("Bud Bloom · A rare bloom is calling!", "Flor Lima · Uma flor rara te espera!") else if (live == .vote) tr("Bea Buzz · The polls are open!", "Bia Zum · A votação começou!") else if (a.away >= 60) tr("The boss is back! Hide the tiny hammocks.", "A chefia voltou! Escondam as redes.") else if (a.migration()) tr("Butterflies take the scenic route", "Borboletas escolhem a rota panorâmica") else calendar.headline(a.archive[0] orelse @enumFromInt(@intFromEnum(a.season())));
            line(headline, l + 115, top + 6, content - 115, 22, C.text);
            const edition = if (a.away >= 60) rl.textFormat(tr("Away %lld min · Estimated +%s honey", "Ausência %lld min · Estimativa +%s mel"), .{ @as(c_longlong, @divTrunc(a.away, 60)), fmt(a.earned, &buf).ptr }) else rl.textFormat(tr("Season ends in %ds · Reputation %u", "Fim da estação em %ds · Reputação %u"), .{ seconds, a.reputation });
            line(edition, l + 115, top + 45, content - 115, 17, C.subtext1);
            rl.drawRectangleRec(R(l, top + 103, content, 2), C.surface1);
            if (live != .none) {
                const result = drawLive(game, live, l, top, content);
                if (result != .stay) return result;
            } else {
                line(tr("MEADOW REPORT", "BOLETIM DO CAMPO"), l, top + 124, content, 17, C.sky);
                line(if (a.migration()) calendar.headline(.migration) else if (a.local() < 15) tr("Butterflies gathering at the gate", "Borboletas na entrada") else tr("Next migration starts 15s into the next season", "Próxima migração 15s após a troca de estação"), l, top + 155, content, 18, C.text);
                line(if (a.merchant()) calendar.headline(.merchant) else if (a.queen()) calendar.headline(.queen) else tr("Beetle Bazaar at 95s · Royal visit at 205s", "Bazar aos 95s · Visita real aos 205s"), l, top + 190, content, 17, C.subtext1);
            }
            line(tr("NEIGHBORHOOD CONTRACT", "CONTRATO DA VIZINHANÇA"), l, top + 239, content, 17, C.green);
            line(rl.textFormat(tr("%d/20 deliveries · Earn one reputation each season", "%d/20 entregas · Ganhe reputação a cada estação"), .{@as(c_int, a.order)}), l, top + 268, content, 17, C.text);
            rl.drawRectangleRec(R(l, top + 301, content, 6), C.surface1);
            rl.drawRectangleRec(R(l, top + 301, content * @as(f32, @floatFromInt(a.order)) / 20, 6), C.green);
            line(tr("Every reputation point brings a cottage, up to three.", "Cada ponto traz uma casinha, até três."), l, top + 327, content, 16, C.subtext1);
        },
        .market => {
            line(rl.textFormat(tr("Honey Exchange   ·   %s honey   ·   %d/10 shares", "Bolsa de Mel   ·   %s mel   ·   %d/10 ações"), .{ fmt(r.honey, &buf).ptr, @as(c_int, a.shares) }), l, top, content, 21, C.text);
            line(rl.textFormat(tr("Price %d honey   ·   Next quote in %ds", "Preço %d mel   ·   Próxima cotação em %ds"), .{ price, @as(c_int, @intCast(30 - a.local() % 30)) }), l, top + 37, content, 17, C.sky);
            for (0..10) |i| {
                const current = a.local() / 30;
                const value = calendar.prices[(current + i + 1) % 10];
                const height = @as(f32, @floatFromInt(value)) * 0.86;
                rl.drawRectangleRec(R(l + @as(f32, @floatFromInt(i)) * content / 10, top + 135 - height, content / 10 - 6, height), if (i == 9) C.yellow else C.surface2);
            }
            const half = (content - 12) / 2;
            const cost: f32 = @floatFromInt(price);
            button(a, r, l, top + 146, half, tr("Buy one", "Comprar uma"), .buy, a.shares < 10 and r.honey >= cost);
            button(a, r, l + half + 12, top + 146, half, if (r.honeyCapacity - r.honey < cost) tr("Storage full", "Sem espaço") else tr("Sell one", "Vender uma"), .sell, a.shares > 0 and r.honeyCapacity - r.honey >= cost);
            line(rl.textFormat(tr("Bee TV Studio · Level %d/3 · +5%% honey per level", "Estúdio · Nível %d/3 · +5%% mel por nível"), .{@as(c_int, a.studio)}), l, top + 203, content, 17, C.text);
            button(a, r, l, top + 236, content, if (a.studio >= 3) tr("Studio complete", "Estúdio completo") else rl.textFormat(if (a.merchant()) tr("Studio sale · %d honey (-20%%)", "Promoção · %d mel (-20%%)") else tr("Upgrade studio · %d honey", "Ampliar estúdio · %d mel"), .{@as(c_int, @intFromFloat(a.upgradeCost()))}), .upgrade, a.studio < 3 and r.honey >= a.upgradeCost());
            line(tr("Visitors · Bonuses last until the season ends", "Visitantes · Bônus até o fim da estação"), l, top + 289, content, 16, C.peach);
            button(a, r, l, top + 317, half, if (a.deal) tr("Deal active +15%", "Oferta ativa +15%") else if (a.merchant()) tr("25 honey for +15%", "25 mel por +15%") else tr("Beetle away", "Besouro ausente"), .trade, a.merchant() and !a.deal and r.honey >= 25);
            button(a, r, l + half + 12, top + 317, half, if (a.royal) tr("Royal +10%", "Real +10%") else if (!a.queen()) tr("Queen away", "Rainha ausente") else if (a.order < 20) tr("Finish contract", "Conclua o contrato") else tr("Claim royal +10%", "Receber +10%"), .royal, a.queen() and !a.royal and a.order == 20);
        },
        .garden => {
            for (0..8) |i| {
                const f: @import("../textures.zig").Flowers = @enumFromInt(i);
                const stats = f.stats();
                const left = l + @as(f32, @floatFromInt(i % 2)) * (content + 8) / 2;
                const row = top + @as(f32, @floatFromInt(i / 2)) * 76;
                const cell = content / 2 - 4;
                rl.drawRectangleRounded(R(left, row, cell, 69), 0.12, 4, C.surface0);
                rl.drawTexturePro(game.textures.getFlowerTexture(f), R(128, 0, 32, 32), R(left + 4, row + 4, 58, 58), .{ .x = 0, .y = 0 }, 0, rl.Color.white);
                line(@import("plant_menu.zig").flowerName(f), left + 67, row + 9, cell - 72, 17, C.yellow);
                line(rl.textFormat(tr("%.0f honey · %.1fx pollen", "%.0f mel · %.1fx pólen"), .{ @as(f64, stats.plantCost), @as(f64, stats.pollenMul) }), left + 67, row + 37, cell - 72, 14, C.text);
            }
            line(tr("Leave a gap between a rose and tulip for a pink tulip.", "Deixe um espaço entre rosa e tulipa para uma tulipa rosa."), l, top + 310, content, 15, C.green);
            line(tr("Poppy + tulip can grow a red tulip. Plans take priority.", "Papoula + tulipa geram tulipa vermelha. Planos têm prioridade."), l, top + 337, content, 15, C.subtext1);
        },
        .stats => {
            line(rl.textFormat(tr("%s bees    ·    %s flowers", "%s abelhas    ·    %s flores"), .{ fmt(@floatFromInt(game.cachedBeeCount), &buf).ptr, fmt(@floatFromInt(game.cachedFlowerCount), &aux).ptr }), l, top, content, 23, C.text);
            line(rl.textFormat(tr("Lifetime honey   %s", "Mel total   %s"), .{fmt(game.stats.lifetimeHoney, &buf).ptr}), l, top + 43, content, 18, C.yellow);
            if (game.upgradeTree.hasEffect(.lab_aura)) {
                const aura = rl.textFormat(tr("Hive aura  x%.2f  ·  %.0f tiles", "Aura da colmeia  x%.2f  ·  %.0f células"), .{ game.labs.auraMul, game.labs.auraReach });
                line(aura, l, top + 69, content, 16, C.lavender);
            }
            line(rl.textFormat(tr("Last 60s   ·   %s honey/s", "Últimos 60s   ·   %s mel/s"), .{fmt(r.honeyPerSec, &buf).ptr}), l, top + 95, content, 17, C.green);
            rl.drawRectangleRounded(R(l, top + 130, content, 146), 0.06, 4, C.surface0);
            const max = @max(1, std.mem.max(f32, &a.history));
            for (a.history, 0..) |value, i| {
                const h = value / max * 131;
                rl.drawRectangleRec(R(l + content * @as(f32, @floatFromInt(i)) / 60, top + 270 - h, content / 60 - 2, @max(2, h)), C.green);
            }
            line(rl.textFormat(tr("Reputation %u   ·   %ds left this season", "Reputação %u   ·   %ds nesta estação"), .{ a.reputation, seconds }), l, top + 299, content, 18, C.text);
            const half = (content - 12) / 2;
            const inspectLabel = if (game.inspecting) tr("Stop inspecting", "Parar inspeção") else if (input.gamepadActive()) tr("Inspect bees  [L3]", "Ver abelhas  [L3]") else tr("Inspect bees", "Ver abelhas");
            if (widgets.buttonEx(R(l, top + 328, half, 38), inspectLabel, .{ .fontSize = 16, .face = C.sky })) {
                game.inspecting = !game.inspecting;
                input.warpCursor(.{ .x = game.width / 2, .y = game.height / 2 });
                return .close;
            }
            if (widgets.buttonEx(R(l + half + 12, top + 328, half, 38), if (input.gamepadActive()) tr("Cinematic  [R3]", "Cinema  [R3]") else tr("Cinematic  [F6]", "Cinema  [F6]"), .{ .fontSize = 16, .face = C.green })) {
                game.inspecting = false;
                game.cinematic = true;
                return .close;
            }
        },
        .archive => {
            line(tr("FROM THE NEWSROOM", "DA REDAÇÃO"), l, top, content, 19, C.yellow);
            if (a.archive[0] == null) line(tr("No news yet. The interns are still asleep.", "Sem notícias. Os estagiários ainda dormem."), l, top + 52, content, 17, C.text);
            for (a.archive, 0..) |entry, i| if (entry) |e| {
                line(calendar.headline(e), l, top + 44 + @as(f32, @floatFromInt(i)) * 40, content, 17, if (i == 0) C.green else C.text);
            };
        },
    }
    line(if (input.gamepadActive()) tr("LB/RB  Tabs    D-pad  Move    A  Select    B  Close", "LB/RB  Abas    Direcional  Mover    A  Escolher    B  Fechar") else tr("J / Esc   Close     ·     The colony keeps working", "J / Esc   Fechar     ·     A colmeia continua trabalhando"), l, y + 498, content, 15, C.subtext0);
    return .stay;
}

/// A field nickname follows a simulated slot. No ID table for dormant bees.
pub fn inspect(game: anytype) void {
    const mouse = input.pointerPos();
    const delta = game.grid.scale * 16 / 3;
    const slice = game.world.bees.list.slice();
    if (game.inspecting) {
        const hint = if (input.gamepadActive()) tr("Inspecting bees · L3 / B to exit", "Ver abelhas · L3 / B para sair") else tr("Inspecting bees · Esc to exit", "Ver abelhas · Esc para sair");
        const width = @min(game.width - 262, @as(f32, @floatFromInt(text.measure(hint, 16) + 30)));
        const left = @max(250, (game.width - width) / 2);
        rl.drawRectangleRounded(R(left, game.height - 46, width, 34), 0.25, 4, C.mantle);
        line(hint, left + 15, game.height - 37, width - 30, 16, C.sky);
    }
    if (input.pointerInUi()) {
        game.beeFocus = .{};
        return;
    }
    const hit = @import("../ecs/systems/render_system.zig").pickBee(&game.beeFocus, mouse, delta, game.inspecting) orelse return;
    const i = hit.slot;
    if (i >= slice.len) return;
    const ai = slice.items(.ai)[i];
    const life = slice.items(.life)[i];
    const center = hit.center;
    const radius = @max(11, delta);
    rl.drawRing(center, radius - 1, radius + 3, 0, 360, 32, C.mantle);
    rl.drawRing(center, radius, radius + 2, 0, 360, 32, C.yellow);
    const x = cardX(center.x, game.width, radius);
    const y = std.math.clamp(center.y - 50, 150, game.height - 155);
    rl.drawRectangleRounded(R(x, y, 240, 100), 0.12, 4, C.mantle);
    const personality = @import("../bee_personality.zig");
    const scene = personality.situation(ai.carryingPollen, @import("../weather.zig").raining(game.sky.timeOfDay()), game.calendar.season() == .winter);
    const bee = personality.profile(i, scene);
    const role = switch (ai.beeType) {
        .worker => tr("Worker", "Operária"),
        .swift => tr("Swift", "Veloz"),
        .efficient => tr("Efficient", "Eficiente"),
        .gardener => tr("Gardener", "Jardineira"),
    };
    line(rl.textFormat("%s #%d", .{ bee.name.ptr, @as(c_int, @intCast(i + 1)) }), x + 12, y + 10, 216, 18, C.yellow);
    line(rl.textFormat("%s · %s", .{ role.ptr, bee.trait.ptr }), x + 12, y + 36, 216, 16, C.sky);
    line(bee.line, x + 12, y + 59, 216, 15, C.text);
    rl.drawRectangleRec(R(x + 12, y + 84, 216, 4), C.surface2);
    rl.drawRectangleRec(R(x + 12, y + 84, 216 * std.math.clamp(1 - life.totalTimeAlive / @max(1, life.timeSpan), 0, 1), 4), C.green);
}

fn cardX(beeX: f32, width: f32, radius: f32) f32 {
    const gap = radius + 10;
    return if (beeX + gap + 248 <= width) beeX + gap else beeX - gap - 240;
}

test "inspection card clears the selected bee at both edges and the center" {
    for ([_]f32{ 660, 1150, 1280 }) |width| {
        for ([_]f32{ 0, width / 2, width - 1 }) |x| {
            const left = cardX(x, width, 24);
            try std.testing.expect(left >= 8 and left + 240 <= width - 8);
            try std.testing.expect(left > x + 24 or left + 240 < x - 24);
        }
    }
}
