//! Bea's card for the guided tour: under the honey bar on the meadow, along
//! the bottom inside Research and the newspaper. Also the question that a new
//! game opens with.
const std = @import("std");
const rl = @import("raylib");
const text = @import("../text.zig");
const C = @import("../theme.zig").Ui;
const input = @import("../input.zig");
const paint_color = @import("../color.zig");
const clock = @import("../clock.zig");
const settings = @import("../settings.zig");
const lesson = @import("../lesson.zig");
const format = @import("../format.zig");
const spawners = @import("../spawners.zig");
const reporters = @import("reporters.zig");
const menu = @import("menu.zig");
const tr = @import("../localization.zig").tr;
const R = rl.Rectangle.init;

/// Room a menu gives up at the bottom while Bea talks inside it.
pub const strip: f32 = 100;
const strip_height: f32 = 90;
const portrait: f32 = 72;
const size: i32 = 16;

pub const Action = enum { none, next, end };

/// {key} stands for the button on the device in use, {cost} for the price of
/// a worker, which goes up with every ascension.
fn line(step: lesson.Step, pad: bool, compact: bool) [:0]const u8 {
    return switch (step) {
        .off, .ask => "",
        .welcome => tr("Bees carry pollen from open flowers to the hive. Each delivery turns into honey, shown at the top left.", "As abelhas coletam pólen das flores abertas e levam para a colmeia. Cada entrega vira mel, marcado no alto à esquerda."),
        .pick => if (compact)
            tr("Press {key} to take out the flower brush so you can plant. The Garden button does the same.", "Aperte {key} para pegar o pincel de flores e começar a plantar. O botão Jardim faz a mesma coisa.")
        else
            tr("Press {key} to take out the flower brush so you can plant.", "Aperte {key} para pegar o pincel de flores e começar a plantar."),
        .paint => if (pad)
            tr("Hold A over empty tiles to plant three flowers. A rose costs 10 honey, giving the bees more pollen.", "Segure A sobre espaços vazios para plantar três flores. Cada rosa custa 10 de mel e dá mais pólen às abelhas.")
        else
            tr("Click or drag over empty tiles to plant three flowers. A rose costs 10 honey, giving the bees more pollen.", "Clique ou arraste em espaços vazios para plantar três flores. Cada rosa custa 10 de mel e dá mais pólen às abelhas."),
        .putaway => tr("Press {key} to put the brush away. Then you can move around the meadow and use everything else.", "Aperte {key} para guardar o pincel. Assim você volta a circular pelo campo e usar todo o resto."),
        .withered => if (pad)
            tr("Flowers don't last. Point at a withered brown one and press A to clear it, free the tile and get a little honey.", "Flores não duram. Aponte para uma flor murcha e marrom e aperte A para limpar, liberar o espaço e ganhar um pouco de mel.")
        else
            tr("Flowers don't last forever. Click a withered brown one to clear it, free the tile and get a little honey.", "Flores não duram para sempre. Clique numa flor murcha e marrom para limpar, liberar o espaço e ganhar um pouco de mel."),
        .hire => tr("Bees live one or two minutes, so hiring never really stops. Press {key} to hire a worker for {cost} honey.", "Abelhas vivem só um ou dois minutos, então precisa repor sempre. Aperte {key} para contratar uma operária por {cost} de mel."),
        .research => tr("Press {key} to open Research. That's where honey buys upgrades for the meadow.", "Aperte {key} para abrir a Pesquisa. É lá que você usa mel para comprar melhorias para o campo."),
        .tree => tr("Storage holds more honey; Honey Doubler doubles what each delivery earns. Look around, then close with {key}.", "O Armazém guarda mais mel e o Duplicador de Mel dobra o ganho de cada entrega. Dê uma olhada e feche com {key}."),
        .paper => tr("Press {key} to open the newspaper. It has the forecast, visitors and the market, and I'm only slightly biased.", "Aperte {key} para abrir o jornal. Ele traz a previsão, visitantes e a Bolsa, mas confesso que sou suspeita."),
        .market => tr("Open the Market tab here in the paper to see how shares are doing.", "Abra a aba Bolsa aqui no jornal para acompanhar as ações."),
        .trade => tr("Share prices move every 30 seconds, so buy low and sell high. Close the paper with {key} whenever you're done.", "O preço das ações muda a cada 30 segundos: compre na baixa e venda na alta. Quando terminar, feche o jornal com {key}."),
        .patterns => tr("New varieties grow in empty gaps of rose and tulip patterns. Press {key} for handbook hints; the meadow is yours.", "Novas flores nascem nos vãos vazios de padrões de rosas e tulipas. {key} abre o manual com dicas; agora o campo é seu."),
    };
}

fn button(step: lesson.Step, pad: bool) [:0]const u8 {
    return switch (step) {
        .pick => if (pad) "X" else "G",
        .putaway, .tree, .trade => if (pad) "B" else "Esc",
        .hire => if (pad) tr("D-pad up", "direcional cima") else "1",
        .research => if (pad) "Y" else "T",
        .paper => if (pad) "View" else "J",
        .patterns => if (pad) tr("Start then Y", "Start e Y") else "F1",
        else => "",
    };
}

fn fill(template: []const u8, mark: []const u8, value: []const u8, buf: []u8) []const u8 {
    const at = std.mem.indexOf(u8, template, mark) orelse return template;
    return std.fmt.bufPrint(buf, "{s}{s}{s}", .{ template[0..at], value, template[at + mark.len ..] }) catch template;
}

const Said = struct { key: [384]u8 = undefined, cost: [384]u8 = undefined };

fn say(step: lesson.Step, compact: bool, buf: *Said) []const u8 {
    const pad = input.gamepadActive();
    var price: [32]u8 = undefined;
    const cost = format.formatShort(spawners.BEE_TYPE_COSTS.get(.worker), &price);
    return fill(fill(line(step, pad, compact), "{key}", button(step, pad), &buf.key), "{cost}", cost, &buf.cost);
}

test "the button name lands in the sentence" {
    var buf: [64]u8 = undefined;
    try std.testing.expectEqualStrings("Press G to plant.", fill("Press {key} to plant.", "{key}", "G", &buf));
    try std.testing.expectEqualStrings("No button.", fill("No button.", "{key}", "G", &buf));
}

test "every step has something to say and names its button on both devices" {
    for (std.enums.values(lesson.Step)) |step| {
        if (step == .off or step == .ask) continue;
        for ([_]bool{ false, true }) |pad| for ([_]bool{ false, true }) |compact| {
            const said = line(step, pad, compact);
            try std.testing.expect(said.len > 0 and said.len < 180);
            try std.testing.expectEqual(std.mem.indexOf(u8, said, "{key}") != null, button(step, pad).len > 0);
        };
    }
}

/// On the meadow, with its top left corner at `at`.
pub fn card(state: *const lesson.State, screenW: f32, at: rl.Vector2, compact: bool) Action {
    const w = @min(430, screenW - at.x - 12);
    var buf: Said = .{};
    const said = say(state.step, compact, &buf);
    const room = w - portrait - 38;
    const words = text.wrappedHeight(said, room, size);
    const box = R(at.x, at.y, w, @max(portrait + 30, 34 + words + 44));
    frame(state, box);
    _ = text.wrapped(said, box.x + portrait + 24, at.y + 33, room, size, C.text, 6);
    const bottom = box.y + box.height - 39;
    const right = box.x + w - 12;
    const action = buttons(state, R(right - 128, bottom, 128, 28), R(box.x + portrait + 24, bottom, 104, 28));
    if (action != .none or !input.gamepadActive() or !state.step.talk()) return action;
    // The controller's cursor can rest on the card, so A works there too.
    if (!rl.checkCollisionPointRec(input.pointerPos(), box) or !input.confirmPressed()) return .none;
    input.consumeConfirm();
    return .next;
}

/// Inside a menu that left `strip` free at the bottom.
pub fn ribbon(state: *const lesson.State, screenW: f32, screenH: f32) Action {
    const w = @min(778, screenW - 26);
    const box = R(@round((screenW - w) / 2), screenH - strip_height - 6, w, strip_height);
    var buf: Said = .{};
    const said = say(state.step, true, &buf);
    const room = w - portrait - 38 - 128;
    var s = size;
    while (s > 13 and text.wrappedHeight(said, room, s) > 60) s -= 1;
    frame(state, box);
    _ = text.wrapped(said, box.x + portrait + 24, box.y + 29, room, s, C.text, 4);
    const right = box.x + w - 12;
    const action = buttons(state, R(right - 116, box.y + 12, 116, 30), R(right - 116, box.y + 48, 116, 30));
    input.drawMenuFocus();
    return action;
}

fn frame(state: *const lesson.State, box: rl.Rectangle) void {
    input.registerBlock(box);
    const radius = 14 / box.height;
    rl.drawRectangleRounded(box, radius, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(box, radius, 6, 2, C.pink);
    reporters.draw(.bea, @intFromFloat(box.x + 12), @intFromFloat(box.y + 10), 4, state.age < 3);
    const x = box.x + portrait + 24;
    text.draw(reporters.Host.bea.name(), @intFromFloat(x), @intFromFloat(box.y + 10), 16, C.pink);
    if (state.step == .paint) {
        const after: f32 = @floatFromInt(text.measure(reporters.Host.bea.name(), 16));
        const n: c_int = @min(state.painted, lesson.flowers_to_paint);
        text.draw(rl.textFormat("%d/%d", .{ n, @as(c_int, lesson.flowers_to_paint) }), @intFromFloat(x + after + 14), @intFromFloat(box.y + 10), 16, C.green);
    }
    const track = box.width - 28;
    rl.drawRectangleRec(R(box.x + 14, box.y + box.height - 5, track, 2), C.surface1);
    rl.drawRectangleRec(R(box.x + 14, box.y + box.height - 5, track * state.progress(), 2), C.pink);
}

fn buttons(state: *const lesson.State, primary: rl.Rectangle, quiet: rl.Rectangle) Action {
    const talk = state.step.talk();
    const pad = input.gamepadActive();
    const forward = if (state.step == .patterns)
        (if (pad) tr("Done  A", "Pronto  A") else tr("Done", "Pronto"))
    else if (talk)
        (if (pad) tr("Next  A", "Avançar  A") else tr("Next", "Avançar"))
    else
        tr("Skip step", "Pular etapa");
    if (push(primary, forward, talk)) return .next;
    if (state.step != .patterns and push(quiet, tr("End tour", "Encerrar"), false)) return .end;
    return .none;
}

fn push(rect: rl.Rectangle, label: [:0]const u8, bright: bool) bool {
    input.registerHotspot(rect);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), rect);
    rl.drawRectangleRounded(rect, 0.3, 5, if (bright) (if (hot) C.peach else C.honey) else if (hot) C.surface2 else C.surface0);
    menu.centered(label, rect.x + rect.width / 2, rect.y + rect.height / 2 - 8, rect.width - 12, 15, if (bright) C.onHoney else if (hot) C.text else C.subtext1);
    if (!hot or !input.confirmPressed()) return false;
    input.consumeConfirm();
    return true;
}

/// A slow pulse around the thing Bea is talking about.
pub fn point(rect: rl.Rectangle) void {
    const pulse: f32 = 0.5 + 0.5 * @sin(@as(f32, @floatCast(clock.time())) * 4);
    const grow = 3 + 3 * pulse;
    const box = R(rect.x - grow, rect.y - grow, rect.width + 2 * grow, rect.height + 2 * grow);
    rl.drawRectangleRoundedLinesEx(box, 0.22, 6, 3, paint_color.fade(C.pink, 0.55 + 0.45 * pulse));
}

pub const Answer = enum { none, yes, no };
var list: menu.List = .{};

pub fn openQuestion() void {
    list = .{};
}

/// Asked once per new game, unless the player turned it off.
pub fn question(w: f32, h: f32) Answer {
    const width: f32 = 520;
    const height: f32 = 330;
    rl.drawRectangle(0, 0, @intFromFloat(w), @intFromFloat(h), C.pauseOverlay);
    const p = rl.Vector2.init(@round((w - width) / 2), @round((h - height) / 2));
    const box = R(p.x, p.y, width, height);
    rl.drawRectangleRounded(box, 0.07, 8, C.mantle);
    rl.drawRectangleRoundedLinesEx(box, 0.07, 8, 2, C.pink);
    reporters.draw(.bea, @intFromFloat(p.x + 24), @intFromFloat(p.y + 24), 5, true);
    const x = p.x + 134;
    menu.fit(tr("Quick tour of the meadow?", "Uma volta pelo campo?"), x, p.y + 24, width - 158, 24, C.yellow);
    _ = text.wrapped(tr("I'm Bea Buzz from the meadow paper. I can show you the basics in about two minutes, and you can stop any time.", "Sou a Bia Zum, do jornal do campo. Posso mostrar o básico em uns dois minutos, e você pode parar quando quiser."), x, p.y + 58, width - 158, 16, C.text, 4);

    const inner = width - 48;
    list.begin(input.menuNav().y);
    defer list.end();
    const yes = menu.button(&list, R(p.x + 24, p.y + 158, inner, 44), tr("Show me around", "Pode mostrar"), .{ .center = true });
    const no = menu.button(&list, R(p.x + 24, p.y + 208, inner, 44), tr("I'll find my way", "Deixa que eu exploro"), .{ .center = true });
    if (menu.choice(&list, R(p.x + 24, p.y + 264, inner, 44), tr("Ask on new games", "Perguntar sempre"), &.{ tr("Yes", "Sim"), tr("No", "Não") }, @intFromBool(!settings.offerTour))) |i| settings.offerTour = i == 0;
    if (yes) return .yes;
    if (no or rl.isKeyPressed(.escape) or input.cancelPressed()) return .no;
    return .none;
}
