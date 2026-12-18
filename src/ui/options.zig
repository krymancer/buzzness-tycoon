//! Options panel: window mode, language, volume, UI scale. Pure view — it
//! reports what the player changed and game.zig applies/persists it.

const rl = @import("raylib");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const locale = @import("../localization.zig");
const settings = @import("../settings.zig");
const input = @import("../input.zig");
const widgets = @import("widgets.zig");

pub const Action = union(enum) {
    none,
    back,
    window_mode: settings.WindowMode,
    language: locale.Language,
    music_volume: f32,
    fx_volume: f32,
    ui_scale: f32,
    cursor_snap: bool,
    flower_cards: settings.FlowerCards,
};

pub const Context = struct {
    screenWidth: f32,
    screenHeight: f32,
    windowMode: settings.WindowMode,
    language: locale.Language,
    musicVolume: f32,
    fxVolume: f32,
    uiScale: f32,
    /// Highest scale that still has an effect on this window (slider max).
    uiScaleMax: f32,
    cursorSnap: bool,
    flowerCards: settings.FlowerCards,
};

const PANEL_W: f32 = 604;
const PANEL_H: f32 = 560;
const ROW_H: f32 = 40;

/// Selected tab (session-sticky): 0 = General, 1 = Controls.
var tab: usize = 0;

pub fn draw(ctx: Context) Action {
    const C = theme.CatppuccinMocha.Color;
    rl.drawRectangle(0, 0, @intFromFloat(ctx.screenWidth), @intFromFloat(ctx.screenHeight), C.pauseOverlay);

    const px = (ctx.screenWidth - PANEL_W) / 2;
    const py = (ctx.screenHeight - PANEL_H) / 2;
    const panel = rl.Rectangle.init(px, py, PANEL_W, PANEL_H);
    rl.drawRectangleRounded(panel, 0.08, 10, C.surface0);
    rl.drawRectangleRoundedLinesEx(panel, 0.08, 10, 2, C.surface1);

    const title = locale.tr("Options", "Opções");
    text.draw(title, @as(i32, @intFromFloat(px + PANEL_W / 2)) - @divFloor(text.measure(title, 32), 2), @intFromFloat(py + 22), 32, C.text);

    const mouse = input.pointerPos();
    var action: Action = .none;

    // Tab strip
    {
        const names = [_][:0]const u8{ locale.tr("General", "Geral"), locale.tr("Controls", "Controles") };
        const tabsW: f32 = 300;
        if (drawSegments(px + (PANEL_W - tabsW) / 2, py + 70, tabsW, &names, tab, mouse)) |i| tab = i;
    }

    const startY = py + 132;
    switch (tab) {
        1 => drawControlsTab(ctx, px, startY, mouse, &action),
        else => drawGeneralTab(ctx, px, startY, mouse, &action),
    }

    // Back
    const bw: f32 = 200;
    const bh: f32 = 46;
    if (widgets.button(rl.Rectangle.init(px + (PANEL_W - bw) / 2, py + PANEL_H - bh - 22, bw, bh), locale.tr("Back", "Voltar"))) action = .back;

    return action;
}

fn drawGeneralTab(ctx: Context, px: f32, startY: f32, mouse: rl.Vector2, action: *Action) void {
    const C = theme.CatppuccinMocha.Color;
    const labelX = px + 28;
    const ctrlX = px + 200;
    const ctrlW = PANEL_W - 200 - 28;
    var y = startY;

    // Window mode
    drawLabel(locale.tr("Window", "Janela"), labelX, y);
    {
        const modes = [_]settings.WindowMode{ .windowed, .borderless, .fullscreen };
        const names = [_][:0]const u8{ locale.tr("Windowed", "Janela"), locale.tr("Borderless", "Sem bordas"), locale.tr("Fullscreen", "Tela cheia") };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromEnum(ctx.windowMode), mouse)) |i| action.* = .{ .window_mode = modes[i] };
    }
    y += ROW_H + 10;

    // Language
    drawLabel(locale.tr("Language", "Idioma"), labelX, y);
    {
        const langs = [_]locale.Language{ .english, .portuguese_br };
        const names = [_][:0]const u8{ "English", "Português" };
        const sel: usize = if (ctx.language == .portuguese_br) 1 else 0;
        if (drawSegments(ctrlX, y, ctrlW, &names, sel, mouse)) |i| action.* = .{ .language = langs[i] };
    }
    y += ROW_H + 10;

    // Music volume
    drawLabel(locale.tr("Music", "Música"), labelX, y);
    {
        var v = ctx.musicVolume;
        const pct = rl.textFormat("%d%%", .{@as(i32, @intFromFloat(@round(v * 100)))});
        _ = widgets.slider(rl.Rectangle.init(ctrlX, y + 8, ctrlW - 64, ROW_H - 16), pct, &v, 0, 1);
        if (@abs(v - ctx.musicVolume) > 0.001) action.* = .{ .music_volume = v };
    }
    y += ROW_H + 10;

    // Sound-effects volume
    drawLabel(locale.tr("Effects", "Efeitos"), labelX, y);
    {
        var v = ctx.fxVolume;
        const pct = rl.textFormat("%d%%", .{@as(i32, @intFromFloat(@round(v * 100)))});
        _ = widgets.slider(rl.Rectangle.init(ctrlX, y + 8, ctrlW - 64, ROW_H - 16), pct, &v, 0, 1);
        if (@abs(v - ctx.fxVolume) > 0.001) action.* = .{ .fx_volume = v };
    }
    y += ROW_H + 10;

    // UI scale
    drawLabel(locale.tr("UI scale", "Escala da UI"), labelX, y);
    {
        var s = @min(ctx.uiScale, ctx.uiScaleMax);
        const lbl = rl.textFormat("%.1fx", .{s});
        _ = widgets.slider(rl.Rectangle.init(ctrlX, y + 8, ctrlW - 64, ROW_H - 16), lbl, &s, 0.6, ctx.uiScaleMax);
        if (@abs(s - ctx.uiScale) > 0.001) action.* = .{ .ui_scale = s };
    }
    y += ROW_H + 10;
    drawLabel(locale.tr("Flower cards", "Info das flores"), labelX, y);
    {
        const names = [_][:0]const u8{ locale.tr("All", "Todas"), locale.tr("Planting", "Plantio"), locale.tr("Off", "Não") };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromEnum(ctx.flowerCards), mouse)) |i| action.* = .{ .flower_cards = @enumFromInt(i) };
    }
    y += ROW_H + 8;
    const hint = locale.tr("Alt+Enter: window/fullscreen   Cmd/Ctrl +/-: UI scale   N: mute", "Alt+Enter: janela/tela cheia   Cmd/Ctrl +/-: escala   N: mudo");
    text.draw(hint, @as(i32, @intFromFloat(px + PANEL_W / 2)) - @divFloor(text.measure(hint, 14), 2), @intFromFloat(y + 6), 14, C.overlay1);
}

fn drawControlsTab(ctx: Context, px: f32, startY: f32, mouse: rl.Vector2, action: *Action) void {
    const C = theme.CatppuccinMocha.Color;
    const labelX = px + 28;
    const ctrlX = px + 276;
    const ctrlW = PANEL_W - 276 - 28;
    var y = startY;

    // Tile snap for the gamepad cursor
    drawLabel(locale.tr("Tile snap (gamepad)", "Ímã de célula (controle)"), labelX, y);
    {
        const names = [_][:0]const u8{ locale.tr("On", "Ligado"), locale.tr("Off", "Desligado") };
        const sel: usize = if (ctx.cursorSnap) 0 else 1;
        if (drawSegments(ctrlX, y, ctrlW, &names, sel, mouse)) |i| action.* = .{ .cursor_snap = i == 0 };
    }
    y += ROW_H + 10;

    // Each device gets its own column. The pad controls stay visible even
    // when Steam Input is using the trackpad as a mouse.
    const tr = locale.tr;
    const row = [3][:0]const u8;
    const bindings = [_]row{
        .{ tr("Action", "Ação"), tr("Keys / mouse", "Teclas / mouse"), tr("Pad / Deck", "Controle / Deck") },
        .{ tr("Cursor", "Cursor"), "Mouse", tr("Left stick", "Analógico esq.") },
        .{ tr("Move camera", "Mover câmera"), tr("WASD / Drag", "WASD / Arrastar"), tr("Right stick", "Analógico dir.") },
        .{ "Zoom", tr("Wheel / +/-", "Roda / +/-"), "LT / RT" },
        .{ tr("Interact", "Interagir"), tr("Click", "Clique"), "A" },
        .{ tr("Plant / brush", "Plantar / pincel"), "P / G", "X" },
        .{ tr("Hire bees", "Comprar abelhas"), tr("1-4 / Q shop", "1-4 / Q loja"), tr("D-pad", "Direcional") },
        .{ tr("Buy quantity", "Quantidade"), "Tab", "LB / RB" },
        .{ tr("Research", "Pesquisa"), "T", "Y" },
        .{ tr("Handbook", "Manual"), "F1", tr("Start then Y", "Start e Y") },
        .{ tr("Discoveries", "Descobertas"), "B", tr("Book then X", "Manual e X") },
        .{ tr("Daily Buzz", "Jornal"), "J", "View" },
        .{ tr("Inspect bees", "Ver abelhas"), "I", "L3" },
        .{ tr("Tour / hold", "Cinema / fixar"), tr("F6 / Space", "F6 / Espaço"), "R3 / Y" },
        .{ tr("Change HUD", "Trocar interface"), "U", tr("Start then X", "Start e X") },
        .{ tr("Back / pause", "Voltar / pausa"), "Esc", "B / Start" },
    };
    for (bindings, 0..) |cells, i| {
        for (cells, 0..) |value, col| {
            const x = labelX + @as(f32, @floatFromInt(col)) * 184;
            const tint = if (i == 0) C.yellow else if (col == 0) C.subtext1 else C.text;
            text.draw(value, @intFromFloat(x), @intFromFloat(y), 16, tint);
        }
        y += if (i == 0) @as(f32, 23) else 18;
    }
}

fn drawLabel(label: [:0]const u8, x: f32, y: f32) void {
    text.draw(label, @intFromFloat(x), @intFromFloat(y + 10), 19, theme.CatppuccinMocha.Color.subtext1);
}

/// Row of equal-width toggle chips; returns the index clicked this frame.
fn drawSegments(x: f32, y: f32, w: f32, names: []const [:0]const u8, selected: usize, mouse: rl.Vector2) ?usize {
    _ = mouse;
    const n: f32 = @floatFromInt(names.len);
    const gap: f32 = 6;
    const segW = (w - gap * (n - 1)) / n;
    var clicked: ?usize = null;
    for (names, 0..) |name, i| {
        const sx = x + @as(f32, @floatFromInt(i)) * (segW + gap);
        if (widgets.segment(rl.Rectangle.init(sx, y, segW, ROW_H), name, i == selected)) clicked = i;
    }
    return clicked;
}
