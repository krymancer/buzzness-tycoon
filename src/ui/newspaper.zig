const golden = @import("../golden_flower.zig");
const paint_color = @import("../color.zig");
const std = @import("std");
const rl = @import("raylib");
const input = @import("../input.zig");
const C = @import("../theme.zig").Ui;
const text = @import("../text.zig");
const tr = @import("../localization.zig").tr;
const widgets = @import("widgets.zig");
const guests = @import("../guests.zig");
const guest_art = @import("../guest_art.zig");
const calendar = @import("../almanac.zig");
const reporters = @import("reporters.zig");
const lesson_view = @import("lesson_view.zig");
const patterns = @import("../patterns.zig");
const plant_menu = @import("plant_menu.zig");
const weather = @import("../weather.zig");
const Sky = @import("../sky.zig").Sky;
const fmt = @import("../format.zig").formatShort;
const R = rl.Rectangle.init;
pub const Page = enum { today, market, garden, guests, stats, archive };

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

/// Something a visitor will give the player right now, or null. Only this
/// brings the newspaper up on the meadow.
pub fn offer(a: *const calendar.State) ?[:0]const u8 {
    if (a.merchant() and !a.deal) return tr("Beetle Bazaar", "Bazar do Besouro");
    if (a.queen() and !a.royal and a.order >= 20) return tr("Royal reward", "Prêmio real");
    return null;
}

test "the newspaper only calls while a visitor has something left to give" {
    var a = calendar.State{};
    try std.testing.expect(offer(&a) == null);
    a.seconds = 100;
    try std.testing.expect(offer(&a) != null);
    a.deal = true;
    try std.testing.expect(offer(&a) == null);
    a.seconds = 210;
    try std.testing.expect(offer(&a) == null);
    a.order = 20;
    try std.testing.expect(offer(&a) != null);
    a.royal = true;
    try std.testing.expect(offer(&a) == null);
}

/// The same call for the expanded layout.
pub fn launcher(game: anytype, statusWidth: f32) bool {
    const call = offer(&game.calendar) orelse return false;
    const x = 20 + @min(440, @max(260, game.width * 0.48 - 20));
    const w = @min(196, game.width - x - statusWidth - 20);
    if (w < 52) return false;
    const rect = R(x, 12, w, 48);
    input.registerBlock(rect);
    input.registerHotspot(rect);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), rect);
    rl.drawRectangleRounded(rect, 0.18, 4, if (hot) C.surface1 else C.mantle);
    line(if (w < 116) tr("Offer", "Oferta") else call, x + 9, 18, w - 18, 16, C.yellow);
    line(if (input.gamepadActive()) tr("View  Open", "View  Abrir") else tr("J  Open", "J  Abrir"), x + 9, 38, w - 18, 14, C.green);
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

/// Harmless rumours for the front page.
fn gossip(n: u32) [:0]const u8 {
    return switch (n % 6) {
        0 => tr("Queen denies having a favorite worker. Again.", "Rainha nega ter operária favorita. De novo."),
        1 => tr("Local daisy still undecided after losing last petal", "Margarida perde última pétala e segue em dúvida"),
        2 => tr("Bees blame rush hour on one very slow butterfly", "Abelhas culpam borboleta pelo trânsito"),
        3 => tr("Hive votes to keep the six-sided floor plan", "Colmeia vota por manter a planta hexagonal"),
        4 => tr("Tulip wins best dressed without leaving bed", "Tulipa ganha prêmio de estilo sem sair do canteiro"),
        else => tr("Forecast calls for a light dusting of yellow", "Previsão indica uma leve camada de amarelo"),
    };
}

fn forecast(game: anytype) [:0]const u8 {
    const phase = game.sky.timeOfDay();
    const snow = game.calendar.season() == .winter;
    if (weather.raining(phase)) return if (snow) tr("Snow now · Growth and pollen refill +25%", "Neve agora · Crescimento e pólen +25%") else tr("Rain now · Growth and pollen refill +25%", "Chuva agora · Crescimento e pólen +25%");
    if (Sky.phaseOverride == null) if (weather.secondsLeft(phase, Sky.dayLengthOverride orelse Sky.DAY_LENGTH)) |secs| {
        return rl.textFormat(if (snow) tr("Snow in %ds · It speeds up growth", "Neve em %ds · Acelera o crescimento") else tr("Rain in %ds · It speeds up growth", "Chuva em %ds · Acelera o crescimento"), .{@as(c_int, @intCast(secs))});
    };
    return tr("Clear skies · Rain speeds up growth", "Céu limpo · A chuva acelera o crescimento");
}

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
    const title = if (vote) tr("Viewer vote · Choose a 20s boost", "Votação · Escolha um bônus de 20s") else if (golden.rainbow) tr("Rainbow · +25% honey reward", "Arco-íris · +25% de mel na coleta") else tr("Golden flower", "Flor dourada");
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

/// Who has visited, how well you know them, and what brings the others.
fn drawGuestBook(state: *const guests.State, l: f32, top: f32, w: f32) void {
    const cell = w / 2 - 4;
    for (guests.kinds, 0..) |kind, i| {
        const left = l + @as(f32, @floatFromInt(i % 2)) * (w + 8) / 2;
        const row = top + @as(f32, @floatFromInt(i / 2)) * 76;
        const visits = state.visits[i];
        const met = visits > 0;
        rl.drawRectangleRounded(R(left, row, cell, 69), 0.12, 4, C.surface0);
        if (visits >= guests.best) rl.drawRectangleRoundedLinesEx(R(left, row, cell, 69), 0.12, 4, 1, C.pink);
        // Strangers are a silhouette. The hint is never hidden.
        guest_art.draw(kind, left + 34, row + 60, 3, false, if (met) rl.Color.white else paint_color.fade(rl.Color.black, 0.55));
        line(if (met) guests.name(kind) else tr("Not met yet", "Ainda não apareceu"), left + 67, row + 8, cell - 72, 17, if (met) C.yellow else C.subtext0);
        line(guests.hint(kind), left + 67, row + 29, cell - 72, 14, C.text);
        for (0..guests.best) |n| {
            const full = n < visits;
            guest_art.drawHeart(left + 67 + @as(f32, @floatFromInt(n)) * 18, row + 49, 2, if (full) rl.Color.white else paint_color.fade(rl.Color.black, 0.3));
        }
    }
    const friends = state.friends();
    line(if (input.gamepadActive()) tr("Point at a guest and press A. Three hellos make a best friend.", "Aponte para a visita e aperte A. Três ois fazem um melhor amigo.") else tr("Click a guest to say hello. Three hellos make a best friend.", "Clique na visita para dar um oi. Três ois fazem um melhor amigo."), l, top + 312, w, 16, C.green);
    line(rl.textFormat(tr("Best friends %d/8 · +%d%% honey per delivery, kept when you ascend", "Melhores amigos %d/8 · +%d%% de mel por entrega, mesmo ao ascender"), .{ @as(c_int, @intCast(friends)), @as(c_int, @intCast(friends)) }), l, top + 339, w, 15, C.subtext1);
}

pub fn draw(game: anytype, page: *Page) Result {
    defer input.drawMenuFocus();
    const a = &game.calendar;
    const r = &game.resources;
    const w = @min(778, game.width - 26);
    const x = @floor((game.width - w) / 2);
    // Bea's strip may cover the key hints at the very bottom, nothing else.
    const strip: f32 = if (game.lessonInPaper()) lesson_view.strip else 0;
    const y = @max(4, @floor((game.height - strip - 538) / 2));
    const l = x + 24;
    const content = w - 48;
    rl.drawRectangleRec(R(0, 0, game.width, game.height), paint_color.fade(C.crust, 0.69));
    const rect = R(x, y, w, 538);
    input.registerBlock(rect);
    rl.drawRectangleRounded(rect, 0.045, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(rect, 0.045, 6, 2, C.surface2);
    line(tr("THE DAILY BUZZ", "O ZUMZUM DIÁRIO"), l, y + 17, content - 230, 32, C.yellow);
    line(a.season().name(), x + w - 218, y + 26, 120, 18, C.green);
    if (widgets.buttonEx(R(x + w - 83, y + 16, 60, 34), "X", .{ .fontSize = 16 })) return .close;
    const labels = [_][:0]const u8{ tr("Today", "Hoje"), tr("Market", "Bolsa"), tr("Flowers", "Flores"), tr("Guests", "Visitas"), tr("Colony", "Colônia"), tr("Archive", "Arquivo") };
    const col = (content + 6) / labels.len;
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
        const tab = R(l + col * @as(f32, @floatFromInt(i)), y + 63, col - 6, 37);
        if (widgets.segment(tab, label, @intFromEnum(page.*) == i)) page.* = @enumFromInt(i);
        if (game.lesson.step == .market and i == @intFromEnum(Page.market)) lesson_view.point(tab);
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
            line(edition, l + 115, top + 41, content - 115, 17, C.subtext1);
            line(gossip(a.local() / 30), l + 115, top + 70, content - 115, 15, C.lavender);
            rl.drawRectangleRec(R(l, top + 103, content, 2), C.surface1);
            if (live != .none) {
                const result = drawLive(game, live, l, top, content);
                if (result != .stay) return result;
            } else {
                line(tr("MEADOW REPORT", "BOLETIM DO CAMPO"), l, top + 118, content, 17, C.sky);
                line(forecast(game), l, top + 146, content, 17, C.text);
                line(if (a.migration()) calendar.headline(.migration) else if (a.local() < 15) tr("Butterflies gathering at the gate", "Borboletas na entrada") else tr("Next migration starts 15s into the next season", "Próxima migração 15s após a troca de estação"), l, top + 174, content, 17, C.text);
                line(if (a.merchant()) calendar.headline(.merchant) else if (a.queen()) calendar.headline(.queen) else tr("Beetle Bazaar at 95s · Royal visit at 205s", "Bazar aos 95s · Visita real aos 205s"), l, top + 202, content, 17, C.subtext1);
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
                const height = @as(f32, @floatFromInt(value)) * 0.48;
                const barX = l + @as(f32, @floatFromInt(i)) * content / 10;
                line(rl.textFormat("%d", .{@as(c_int, value)}), barX + 3, top + 119 - height, content / 10 - 6, 13, if (i == 9) C.yellow else C.text);
                rl.drawRectangleRec(R(barX, top + 135 - height, content / 10 - 6, height), if (i == 9) C.yellow else C.surface2);
            }
            const cost: f32 = @floatFromInt(price);
            const shares: f32 = @floatFromInt(a.shares);
            const summary = if (a.averageCost) |avg| rl.textFormat(tr("Avg %.1f · If sold now %+.1f honey", "Média %.1f · Se vender agora %+.1f mel"), .{ @as(f64, avg), @as(f64, (cost - avg) * shares) }) else if (a.shares > 0) rl.textFormat(tr("Value %.0f · Cost unknown", "Valor %.0f · Custo desconhecido"), .{@as(f64, cost * shares)}) else tr("No shares held", "Sem ações");
            line(summary, l, top + 61, content * 0.62, 14, C.teal);
            line(tr("30s per bar  >  Now", "30s por barra  >  Agora"), l + content * 0.64, top + 61, content * 0.36, 13, C.subtext1);
            const half = (content - 12) / 2;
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
                const f = patterns.order[i];
                const stats = f.stats();
                const left = l + @as(f32, @floatFromInt(i % 2)) * (content + 8) / 2;
                const row = top + @as(f32, @floatFromInt(i / 2)) * 76;
                const cell = content / 2 - 4;
                rl.drawRectangleRounded(R(left, row, cell, 69), 0.12, 4, C.surface0);
                const known = patterns.isKnown(f);
                if (known) plant_menu.drawBloom(&game.textures, f, left + 4, row + 4, 58, rl.Color.white) else {
                    plant_menu.drawUnknown(&game.textures, f, left + 4, row + 4, 58);
                    line("???", left + 67, row + 9, cell - 72, 17, C.subtext0);
                    const r2 = patterns.recipeFor(f).?;
                    line(rl.textFormat(tr("Grows in a %d x %d pattern", "Nasce em um padrão %d x %d"), .{ @as(c_int, @intCast(r2.width())), @as(c_int, @intCast(r2.height())) }), left + 67, row + 37, cell - 72, 14, C.text);
                }
                if (!known) continue;
                line(plant_menu.flowerName(f), left + 67, row + 9, cell - 72, 17, C.yellow);
                line(rl.textFormat(tr("%.0f honey · %.1fx pollen", "%.0f mel · %.1fx pólen"), .{ @as(f64, stats.plantCost), @as(f64, stats.pollenMul) }), left + 67, row + 37, cell - 72, 14, C.text);
            }
            line(tr("Plant flowers in patterns and leave gaps to grow new kinds.", "Plante flores em padrões e deixe espaços para criar novas."), l, top + 310, content, 15, C.green);
            line(if (input.gamepadActive()) tr("The handbook has hints. Start, then Y.", "O manual tem dicas. Start e depois Y.") else tr("The handbook has hints. Press F1.", "O manual tem dicas. Aperte F1."), l, top + 337, content, 15, C.subtext1);
        },
        .guests => drawGuestBook(&game.guests, l, top, content),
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
            const inspectLabel = if (input.gamepadActive()) tr("Inspect bees  [L3]", "Ver abelhas  [L3]") else tr("Inspect bees  [I]", "Ver abelhas  [I]");
            if (widgets.buttonEx(R(l, top + 328, half, 38), inspectLabel, .{ .fontSize = 16, .face = C.sky })) {
                game.inspecting = true;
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

/// The field guide reads a single representative. Slot numbers remain valid
/// even when the renderer changes its sample or a bee leaves the viewport.
fn cycleBee(current: usize, count: usize, direction: i32) usize {
    if (count == 0) return 0;
    const index = @min(current, count - 1);
    return if (direction < 0) (if (index == 0) count - 1 else index - 1) else if (direction > 0) (index + 1) % count else index;
}

test "field guide wraps, handles empty and shrinking colonies, and visits the last representative" {
    try std.testing.expectEqual(0, cycleBee(9, 0, -1));
    try std.testing.expectEqual(0, cycleBee(0, 1, 1));
    try std.testing.expectEqual(3, cycleBee(8, 4, 0));
    try std.testing.expectEqual(49999, cycleBee(0, 50000, -1));
    try std.testing.expectEqual(0, cycleBee(49999, 50000, 1));
    try std.testing.expectEqual(2, cycleBee(1, 4, 1));
}

pub fn inspect(game: anytype) void {
    const count = game.world.bees.list.len;
    const pad = input.gamepadActive();
    const x = @round((game.width - 464) / 2);
    const y = game.height - 210;
    const panel = R(x, y, 464, 192);
    input.registerBlock(panel);
    const prev = R(x + 16, y + 136, 136, 42);
    const next = R(x + 312, y + 136, 136, 42);
    const close = R(x + 164, y + 136, 136, 42);
    const cycle = input.shoulderCycle();
    const back = cycle < 0 or input.dpadPressed(.left) or rl.isKeyPressed(.left);
    const forward = cycle > 0 or input.dpadPressed(.right) or rl.isKeyPressed(.right);
    const pressed = input.confirmPressed();
    const mouse = input.pointerPos();
    const left = back or (pressed and rl.checkCollisionPointRec(mouse, prev));
    const right = forward or (pressed and rl.checkCollisionPointRec(mouse, next));
    game.inspectedSlot = cycleBee(game.inspectedSlot, count, if (left) -1 else if (right) 1 else 0);
    const i = game.inspectedSlot;
    const slice = game.world.bees.list.slice();
    if (count > 0) {
        const p = slice.items(.pos)[i];
        const delta = game.grid.scale * 16 / 3;
        const center = rl.Vector2.init(p.x + delta, p.y + delta);
        const radius = @max(14, delta + 2);
        // The selected bee may be outside the sprite budget. Draw one
        // magnified marker instead of searching the swarm for a match.
        rl.drawCircleV(center, radius, C.mantle);
        rl.drawRing(center, radius, radius + 2, 0, 360, 32, C.yellow);
        rl.drawTexturePro(game.textures.bee, R(0, 0, 32, 32), R(center.x - radius, center.y - radius, 2 * radius, 2 * radius), rl.Vector2.init(0, 0), 0, slice.items(.ai)[i].beeType.getColor());
    }
    rl.drawRectangleRounded(panel, 0.13, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(panel, 0.13, 6, 2, C.yellow);
    if (count == 0) {
        line(tr("No bees on duty", "Ninguém de plantão"), x + 20, y + 32, 420, 23, C.yellow);
        line(tr("Hire a worker to meet your first bee.", "Contrate uma operária para começar."), x + 20, y + 78, 420, 17, C.text);
    } else {
        const ai = slice.items(.ai)[i];
        const life = slice.items(.life)[i];
        const personality = @import("../bee_personality.zig");
        const scene = personality.situation(ai.carryingPollen, @import("../weather.zig").raining(game.sky.timeOfDay()), game.calendar.season() == .winter);
        const bee = personality.profile(i, scene);
        const role = switch (ai.beeType) {
            .worker => tr("Worker", "Operária"),
            .swift => tr("Swift", "Veloz"),
            .efficient => tr("Efficient", "Eficiente"),
            .gardener => tr("Gardener", "Jardineira"),
        };
        rl.drawRectangleRounded(R(x + 16, y + 16, 92, 102), 0.2, 5, C.surface0);
        rl.drawTexturePro(game.textures.bee, R(0, 0, 32, 32), R(x + 22, y + 27, 80, 80), rl.Vector2.init(0, 0), 0, ai.beeType.getColor());
        line(bee.name, x + 124, y + 15, 130, 23, C.yellow);
        const page = rl.textFormat(if (game.cachedBeeCount > count) tr("Sample %d / %d", "Amostra %d / %d") else "%d / %d", .{ @as(c_int, @intCast(i + 1)), @as(c_int, @intCast(count)) });
        line(page, x + 266, y + 19, 182, 15, C.subtext1);
        line(rl.textFormat("%s · %s", .{ role.ptr, bee.trait.ptr }), x + 124, y + 45, 324, 17, C.sky);
        line(bee.line, x + 124, y + 72, 324, 17, C.text);
        line(tr("Life", "Vida"), x + 124, y + 100, 46, 15, C.green);
        rl.drawRectangleRec(R(x + 174, y + 105, 274, 6), C.surface2);
        rl.drawRectangleRec(R(x + 174, y + 105, 274 * std.math.clamp(1 - life.totalTimeAlive / @max(1, life.timeSpan), 0, 1), 6), C.green);
    }
    const options: widgets.ButtonOpts = .{ .fontSize = 16, .face = C.sky, .enabled = count > 1 };
    _ = widgets.buttonEx(prev, if (pad) tr("LB  Prev", "LB  Anterior") else tr("< Previous", "< Anterior"), options);
    _ = widgets.buttonEx(next, if (pad) tr("Next  RB", "Próxima  RB") else tr("Next  >", "Próxima  >"), options);
    if (widgets.buttonEx(close, if (pad) tr("Close  B", "Fechar  B") else tr("Close  Esc", "Fechar  Esc"), .{ .fontSize = 16, .face = C.yellow })) {
        game.inspecting = false;
        game.waitForWorldRelease = true;
    }
    input.drawMenuFocus();
}
