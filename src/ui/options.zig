//! Options, opened from the pause menu or the title screen. Pure view: it
//! reports what the player changed and game.zig applies and saves it.
const std = @import("std");
const rl = @import("raylib");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const locale = @import("../localization.zig");
const settings = @import("../settings.zig");
const input = @import("../input.zig");
const menu = @import("menu.zig");
const tr = locale.tr;
const C = theme.Ui;

pub const Action = union(enum) {
    none,
    back,
    window_mode: settings.WindowMode,
    language: locale.Language,
    music_volume: f32,
    fx_volume: menu.Change,
    muted: bool,
    ui_scale: f32,
    cursor_snap: bool,
    flower_cards: settings.FlowerCards,
    compact_hud: bool,
    style: theme.Style,
    frame_rate: settings.FrameRate,
    light_effects: bool,
    offer_tour: bool,
    start_tour,
};

pub const Context = struct {
    screenWidth: f32,
    screenHeight: f32,
    windowMode: settings.WindowMode,
    language: locale.Language,
    musicVolume: f32,
    fxVolume: f32,
    muted: bool,
    uiScale: f32,
    /// Highest scale that still has an effect on this window (slider max).
    uiScaleMax: f32,
    cursorSnap: bool,
    flowerCards: settings.FlowerCards,
    compactHud: bool,
    style: theme.Style,
    frameRate: settings.FrameRate,
    lightEffects: bool,
    offerTour: bool,
    /// The tour needs a meadow, so the title screen only has the setting.
    canTour: bool,
};

pub const Tab = enum { game, sound, display, controls };
const tabs = std.enums.values(Tab);
/// Kept while the game runs, so Options reopens where you left it.
pub var tab: Tab = .game;
var list: menu.List = .{};

const top: f32 = 118;
const row_height: f32 = 48;
const style_height: f32 = 78;
const gap: f32 = 7;

pub fn open() void {
    list = .{};
    menu.release();
}

fn show(next: Tab) void {
    if (next == tab) return;
    tab = next;
    open();
}

fn turn(step: i32) void {
    show(@enumFromInt(@mod(@as(i32, @intFromEnum(tab)) + step, @as(i32, tabs.len))));
}

/// Hands out rows from the top of the panel down.
const Rows = struct {
    x: f32,
    y: f32,
    fn take(self: *Rows, h: f32) rl.Rectangle {
        defer self.y += h + gap;
        return rl.Rectangle.init(self.x, self.y, menu.inner, h);
    }
};

pub fn draw(ctx: Context) Action {
    const p = menu.panel(ctx.screenWidth, ctx.screenHeight, tr("Options", "Opções"));
    var action: Action = .none;
    if (menu.back(rl.Rectangle.init(p.x + menu.margin, p.y + 20, 92, 32))) return .back;

    turn(input.menuTab());
    // A page without settings has no use for Left and Right.
    if (tab == .controls) turn(input.takeMenuX());
    const names = [_][:0]const u8{ tr("Game", "Jogo"), tr("Sound", "Som"), tr("Display", "Imagem"), tr("Controls", "Controles") };
    if (menu.segments(rl.Rectangle.init(p.x + menu.margin, p.y + 66, menu.inner, 38), &names, @intFromEnum(tab))) |i| show(tabs[i]);

    var rows: Rows = .{ .x = p.x + menu.margin, .y = p.y + top };
    list.begin(input.menuNav().y);
    const about = switch (tab) {
        .game => game(ctx, &rows, &action),
        .sound => sound(ctx, &rows, &action),
        .display => display(ctx, &rows, &action),
        .controls => controls(p),
    };
    list.end();

    const pad = input.gamepadActive();
    menu.footer(p, about, if (tab == .controls)
        (if (pad) tr("LB/RB  Sections    B  Back", "LB/RB  Seções    B  Voltar") else tr("Tab  Sections    Esc  Back", "Tab  Seções    Esc  Voltar"))
    else if (pad)
        tr("D-pad  Move and change    LB/RB  Sections    B  Back", "Direcional  Mover e mudar    LB/RB  Seções    B  Voltar")
    else
        tr("Up/Down  Move    Left/Right  Change    Tab  Sections    Esc  Back", "Cima/Baixo  Mover    Esq./Dir.  Mudar    Tab  Seções    Esc  Voltar"));
    return action;
}

fn onOff() [2][:0]const u8 {
    return .{ tr("On", "Ligado"), tr("Off", "Desligado") };
}

fn game(ctx: Context, rows: *Rows, action: *Action) [:0]const u8 {
    const langs = [_]locale.Language{ .english, .portuguese_br };
    if (menu.choice(&list, rows.take(row_height), tr("Language", "Idioma"), &.{ "English", "Português" }, @intFromBool(ctx.language == .portuguese_br))) |i| action.* = .{ .language = langs[i] };
    if (menu.choice(&list, rows.take(row_height), tr("Toolbar", "Interface"), &.{ tr("Compact", "Compacta"), tr("Expanded", "Expandida") }, @intFromBool(!ctx.compactHud))) |i| action.* = .{ .compact_hud = i == 0 };
    if (menu.choice(&list, rows.take(row_height), tr("Flower cards", "Info das flores"), &.{ tr("All", "Todas"), tr("Planting", "Plantio"), tr("Off", "Não") }, @intFromEnum(ctx.flowerCards))) |i| action.* = .{ .flower_cards = @enumFromInt(i) };
    if (menu.choice(&list, rows.take(row_height), tr("Tile snap", "Ímã de célula"), &onOff(), @intFromBool(!ctx.cursorSnap))) |i| action.* = .{ .cursor_snap = i == 0 };
    if (menu.choice(&list, rows.take(row_height), tr("New game tour", "Tour inicial"), &.{ tr("Ask me", "Perguntar"), tr("Don't ask", "Não perguntar") }, @intFromBool(!ctx.offerTour))) |i| action.* = .{ .offer_tour = i == 0 };
    if (ctx.canTour and menu.button(&list, rows.take(row_height), tr("Take the tour now", "Fazer o tour agora"), .{})) action.* = .start_tour;
    return switch (list.focus) {
        0 => tr("Changes right away.", "Muda na hora."),
        1 => if (input.gamepadActive()) tr("X in the pause menu switches it too.", "X no menu de pausa também troca.") else tr("U switches it from the meadow.", "U troca direto do campo."),
        2 => tr("What to show when you point at a flower.", "O que mostrar ao apontar para uma flor."),
        3 => tr("Helps the controller cursor settle on a tile.", "Ajuda o cursor do controle a parar na célula."),
        4 => tr("Whether Bea offers a tour when you start a new game.", "Se a Bia oferece um tour ao começar um jogo novo."),
        else => tr("Bea shows you the basics in this meadow.", "A Bia mostra o básico neste campo."),
    };
}

fn sound(ctx: Context, rows: *Rows, action: *Action) [:0]const u8 {
    if (menu.choice(&list, rows.take(row_height), tr("Sound", "Som"), &onOff(), @intFromBool(ctx.muted))) |i| action.* = .{ .muted = i == 1 };
    if (menu.slider(&list, rows.take(row_height), tr("Music", "Música"), ctx.musicVolume, 0, 1, 0.05, "%.0f%%", 100)) |c| action.* = .{ .music_volume = c.value };
    if (menu.slider(&list, rows.take(row_height), tr("Effects", "Efeitos"), ctx.fxVolume, 0, 1, 0.05, "%.0f%%", 100)) |c| action.* = .{ .fx_volume = c };
    return switch (list.focus) {
        0 => tr("N mutes from anywhere.", "N silencia em qualquer tela."),
        1 => tr("The seasonal tunes.", "As músicas das estações."),
        else => tr("Deliveries, purchases and hive pokes.", "Entregas, compras e cutucadas na colmeia."),
    };
}

fn display(ctx: Context, rows: *Rows, action: *Action) [:0]const u8 {
    if (menu.styles(&list, rows.take(style_height), tr("Style", "Estilo"), ctx.style)) |s| action.* = .{ .style = s };
    if (menu.choice(&list, rows.take(row_height), tr("Window", "Janela"), &.{ tr("Windowed", "Janela"), tr("Borderless", "Sem bordas"), tr("Fullscreen", "Tela cheia") }, @intFromEnum(ctx.windowMode))) |i| action.* = .{ .window_mode = @enumFromInt(i) };
    // Applied when the mouse lets go. Resizing the panel mid-drag would pull
    // the bar out from under the pointer.
    if (menu.slider(&list, rows.take(row_height), tr("UI scale", "Escala da UI"), @min(ctx.uiScale, ctx.uiScaleMax), 0.6, ctx.uiScaleMax, 0.1, "%.1fx", 1)) |c| {
        if (c.done) action.* = .{ .ui_scale = c.value };
    }
    if (menu.choice(&list, rows.take(row_height), tr("Frame rate", "Quadros/s"), &.{ tr("Display", "Monitor"), "60", "30" }, @intFromEnum(ctx.frameRate))) |i| action.* = .{ .frame_rate = @enumFromInt(i) };
    if (menu.choice(&list, rows.take(row_height), tr("Particles", "Partículas"), &.{ tr("Full", "Todas"), tr("Light", "Poucas") }, @intFromBool(ctx.lightEffects))) |i| action.* = .{ .light_effects = i == 1 };
    return switch (list.focus) {
        0 => tr("Colours for menus and panels.", "Cores dos menus e painéis."),
        1 => tr("Alt+Enter switches between window and fullscreen.", "Alt+Enter alterna entre janela e tela cheia."),
        2 => tr("Cmd/Ctrl and +, - or 0 work anywhere.", "Cmd/Ctrl com +, - ou 0 funciona em qualquer tela."),
        3 => tr("30 saves battery. The game rests at 30 in the background.", "30 poupa bateria. Em segundo plano o jogo descansa a 30."),
        else => tr("Light is easier on older graphics hardware.", "Poucas aliviam placas de vídeo antigas."),
    };
}

fn controls(p: rl.Vector2) [:0]const u8 {
    // Both devices stay visible: Steam Input can use a trackpad as a mouse.
    const row = [3][:0]const u8;
    const bindings = [_]row{
        .{ tr("Cursor", "Cursor"), "Mouse", tr("Left stick", "Analógico esq.") },
        .{ tr("Move camera", "Mover câmera"), tr("WASD / Drag", "WASD / Arrastar"), tr("Right stick", "Analógico dir.") },
        .{ "Zoom", tr("Wheel / +/-", "Roda / +/-"), "LT / RT" },
        .{ tr("Interact", "Interagir"), tr("Click", "Clique"), "A" },
        .{ tr("Paint / eraser", "Pincel / borracha"), "G / E", "X" },
        .{ tr("Hire bees", "Comprar abelhas"), tr("1-4 / Q shop", "1-4 / Q loja"), tr("D-pad", "Direcional") },
        .{ tr("Buy quantity", "Quantidade"), "Tab", "LB / RB" },
        .{ tr("Research", "Pesquisa"), "T", "Y" },
        .{ tr("Handbook", "Manual"), "F1", tr("Start then Y", "Start e Y") },
        .{ tr("Discoveries", "Descobertas"), "B", tr("Book then X", "Manual e X") },
        .{ tr("Daily Buzz", "Jornal"), "J", "View" },
        .{ tr("Inspect bees", "Ver abelhas"), "I", "L3" },
        .{ tr("Tour / hold", "Cinema / fixar"), tr("F6 / Space", "F6 / Espaço"), "R3 / Y" },
        .{ tr("Change toolbar", "Trocar interface"), "U", tr("Start then X", "Start e X") },
        .{ tr("Back / pause", "Voltar / pausa"), "Esc", "B / Start" },
    };
    const pad = input.gamepadActive();
    const columns = [_]f32{ 16, 206, 392 };
    const x = p.x + menu.margin;
    var y = p.y + top;
    const headings = row{ tr("Action", "Ação"), tr("Keys / mouse", "Teclas / mouse"), tr("Pad / Deck", "Controle / Deck") };
    for (headings, columns, 0..) |heading, dx, i| menu.fit(heading, x + dx, y, 160, 16, if (i == (if (pad) @as(usize, 2) else 1)) C.yellow else C.subtext0);
    y += 24;
    for (bindings, 0..) |cells, i| {
        if (i % 2 == 0) rl.drawRectangleRounded(rl.Rectangle.init(x, y - 3, menu.inner, 22), 0.3, 4, C.surface0);
        for (cells, columns, 0..) |cell, dx, col| menu.fit(cell, x + dx, y, 170, 16, if (col == 0) C.subtext1 else C.text);
        y += 22;
    }
    return tr("In menus, arrows or WASD move and Enter selects.", "Nos menus, setas ou WASD movem e Enter escolhe.");
}

test "every section fits above the footer" {
    const room = menu.height - 80;
    try std.testing.expect(top + style_height + 4 * (row_height + gap) <= room);
    try std.testing.expect(top + 6 * (row_height + gap) <= room);
    try std.testing.expect(top + 24 + 15 * 22 <= room);
}
