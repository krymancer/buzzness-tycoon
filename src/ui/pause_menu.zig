const build = @import("build_options");
const std = @import("std");
const rl = @import("raylib");
const theme = @import("../theme.zig");
const tr = @import("../localization.zig").tr;
const input = @import("../input.zig");
const menu = @import("menu.zig");

pub const PauseMenuAction = enum { none, continue_game, exit_game, options, book, newspaper, title_screen };

const Item = enum { resume_game, options, book, newspaper, title, feedback, quit };
const items = if (build.beta) [_]Item{ .resume_game, .options, .book, .newspaper, .title, .feedback, .quit } else [_]Item{ .resume_game, .options, .book, .newspaper, .title, .quit };
const top: f32 = 104;
const row_height: f32 = 46;
const gap: f32 = 6;

var list: menu.List = .{};

/// Start on Continue. Coming back from Options or the book keeps the place.
pub fn open() void {
    list = .{};
}

pub fn draw(w: f32, h: f32) PauseMenuAction {
    const pad = input.gamepadActive();
    const p = menu.panel(w, h, if (build.beta) "BETA · " ++ build.version else tr("Paused", "Pausado"));
    menu.centered(if (build.beta) tr("Separate beta save", "Save separado da beta") else tr("Progress saves automatically", "O progresso é salvo automaticamente"), p.x + menu.width / 2, p.y + 64, menu.inner, 16, theme.Ui.green);

    var action: PauseMenuAction = .none;
    list.begin(input.menuNav().y);
    for (items, 0..) |item, i| {
        const rect = rl.Rectangle.init(p.x + menu.margin, p.y + top + @as(f32, @floatFromInt(i)) * (row_height + gap), menu.inner, row_height);
        const hint: [:0]const u8 = switch (item) {
            .resume_game => if (pad) "B" else "Esc",
            .book => if (pad) "Y" else "F1",
            .newspaper => if (pad) "View" else "J",
            else => "",
        };
        if (menu.button(&list, rect, label(item), .{ .hint = hint })) switch (item) {
            .resume_game => action = .continue_game,
            .options => action = .options,
            .book => action = .book,
            .newspaper => action = .newspaper,
            .title => action = .title_screen,
            .feedback => feedback(),
            .quit => action = .exit_game,
        };
    }
    list.end();
    menu.footer(p, about(items[list.focus]), if (pad) tr("D-pad  Move    A  Select    B  Continue", "Direcional  Mover    A  Escolher    B  Continuar") else tr("Up / Down  Move    Enter  Select    Esc  Continue", "Cima / Baixo  Mover    Enter  Escolher    Esc  Continuar"));
    return action;
}

fn label(item: Item) [:0]const u8 {
    return switch (item) {
        .resume_game => tr("Continue", "Continuar"),
        .options => tr("Options", "Opções"),
        .book => tr("Handbook", "Manual"),
        .newspaper => tr("The Daily Buzz", "O Zumzum Diário"),
        .title => tr("Main menu", "Menu principal"),
        .feedback => tr("Feedback on GitHub", "Feedback no GitHub"),
        .quit => tr("Quit game", "Sair do jogo"),
    };
}

fn about(item: Item) [:0]const u8 {
    return switch (item) {
        .resume_game => tr("Back to the meadow.", "De volta ao campo."),
        .options => tr("Game, sound, display and controls.", "Jogo, som, imagem e controles."),
        .book => tr("Tips and notes from the Beekeeper's Handbook.", "Dicas e notas do Manual do Apicultor."),
        .newspaper => tr("News, forecast, market and guests.", "Notícias, previsão, bolsa e visitas."),
        .title => tr("Saves first. Continue brings you back here.", "Salva antes. Continuar traz você de volta."),
        .feedback => tr("Opens a draft in your browser.", "Abre um rascunho no navegador."),
        .quit => tr("Saves and closes the game.", "Salva e fecha o jogo."),
    };
}

/// Open a draft only. No save data, logs or account details are sent.
fn feedback() void {
    const id = comptime blk: {
        for (build.version) |c| {
            if (!std.ascii.isAlphanumeric(c) and c != '-' and c != '.') break :blk "local";
        }
        break :blk build.version;
    };
    rl.openURL("https://github.com/krymancer/buzzness-tycoon/issues/new?title=Daily+Buzz+beta+" ++ id ++ "+" ++ @tagName(@import("builtin").os.tag) ++ "+feedback");
}

test "every pause row fits above the footer" {
    const n: f32 = 7;
    try std.testing.expect(top + n * (row_height + gap) - gap <= menu.height - 80);
}
