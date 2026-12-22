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
    style: theme.Style,
    frame_rate: settings.FrameRate,
    light_effects: bool,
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
    style: theme.Style,
    frameRate: settings.FrameRate,
    lightEffects: bool,
};

const PANEL_W: f32 = 604;
const PANEL_H: f32 = 560;
const ROW_H: f32 = 40;
const STYLE_H: f32 = 72;

/// Selected tab (session-sticky).
const Tab = enum { general, display, controls };
pub var tab: Tab = .general;

pub fn draw(ctx: Context) Action {
    const C = theme.Ui;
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
        const names = [_][:0]const u8{ locale.tr("General", "Geral"), locale.tr("Display", "Imagem"), locale.tr("Controls", "Controles") };
        const tabsW: f32 = 420;
        if (drawSegments(px + (PANEL_W - tabsW) / 2, py + 70, tabsW, &names, @intFromEnum(tab), mouse)) |i| tab = @enumFromInt(i);
    }

    const startY = py + 132;
    switch (tab) {
        .general => drawGeneralTab(ctx, px, startY, mouse, &action),
        .display => drawDisplayTab(ctx, px, startY, mouse, &action),
        .controls => drawControlsTab(ctx, px, startY, mouse, &action),
    }

    // Back
    const bw: f32 = 200;
    const bh: f32 = 46;
    if (widgets.button(rl.Rectangle.init(px + (PANEL_W - bw) / 2, py + PANEL_H - bh - 22, bw, bh), locale.tr("Back", "Voltar"))) action = .back;

    return action;
}

fn drawGeneralTab(ctx: Context, px: f32, startY: f32, mouse: rl.Vector2, action: *Action) void {
    const C = theme.Ui;
    const labelX = px + 28;
    const ctrlX = px + 200;
    const ctrlW = PANEL_W - 200 - 28;
    var y = startY;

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

    drawLabel(locale.tr("Flower cards", "Info das flores"), labelX, y);
    {
        const names = [_][:0]const u8{ locale.tr("All", "Todas"), locale.tr("Planting", "Plantio"), locale.tr("Off", "Não") };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromEnum(ctx.flowerCards), mouse)) |i| action.* = .{ .flower_cards = @enumFromInt(i) };
    }
    y += ROW_H + 8;
    const hint = locale.tr("N: mute", "N: mudo");
    text.draw(hint, @as(i32, @intFromFloat(px + PANEL_W / 2)) - @divFloor(text.measure(hint, 14), 2), @intFromFloat(y + 6), 14, C.subtext0);
}

/// Three little rooms to compare before choosing one. Applies at once.
fn drawStyles(ctx: Context, x: f32, y: f32, w: f32, action: *Action) void {
    const styles = @import("std").enums.values(theme.Style);
    const cardW = (w - 6 * @as(f32, @floatFromInt(styles.len - 1))) / @as(f32, @floatFromInt(styles.len));
    for (styles, 0..) |style, i| {
        const c = style.scheme();
        const card = rl.Rectangle.init(x + @as(f32, @floatFromInt(i)) * (cardW + 6), y, cardW, STYLE_H);
        input.registerHotspot(card);
        const hovered = rl.checkCollisionPointRec(input.pointerPos(), card);
        const selected = ctx.style == style;
        rl.drawRectangleRounded(card, 0.12, 6, c.mantle);
        rl.drawRectangleRoundedLinesEx(card, 0.12, 6, if (selected or hovered) 3 else 1, if (selected) theme.Ui.yellow else if (hovered) theme.Ui.peach else theme.Ui.surface2);
        text.draw(style.name(), @intFromFloat(card.x + 10), @intFromFloat(card.y + 9), 15, c.text);
        rl.drawRectangleRounded(rl.Rectangle.init(card.x + 10, card.y + 33, cardW - 20, 10), 0.5, 4, c.surface1);
        rl.drawRectangleRounded(rl.Rectangle.init(card.x + 10, card.y + 33, (cardW - 20) * 0.6, 10), 0.5, 4, c.honey);
        for ([_]rl.Color{ c.green, c.mauve, c.peach, c.sky }, 0..) |swatch, k| {
            rl.drawRectangleRounded(rl.Rectangle.init(card.x + 10 + @as(f32, @floatFromInt(k)) * 20, card.y + 51, 15, 12), 0.4, 4, swatch);
        }
        if (hovered and input.confirmPressed()) {
            input.consumeConfirm();
            action.* = .{ .style = style };
        }
    }
}

fn drawDisplayTab(ctx: Context, px: f32, startY: f32, mouse: rl.Vector2, action: *Action) void {
    const C = theme.Ui;
    const labelX = px + 28;
    const ctrlX = px + 200;
    const ctrlW = PANEL_W - 200 - 28;
    var y = startY;

    drawLabel(locale.tr("Style", "Estilo"), labelX, y + 16);
    drawStyles(ctx, ctrlX, y, ctrlW, action);
    y += STYLE_H + 12;

    // Window mode
    drawLabel(locale.tr("Window", "Janela"), labelX, y);
    {
        const modes = [_]settings.WindowMode{ .windowed, .borderless, .fullscreen };
        const names = [_][:0]const u8{ locale.tr("Windowed", "Janela"), locale.tr("Borderless", "Sem bordas"), locale.tr("Fullscreen", "Tela cheia") };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromEnum(ctx.windowMode), mouse)) |i| action.* = .{ .window_mode = modes[i] };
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

    drawLabel(locale.tr("Frame rate", "Quadros/s"), labelX, y);
    {
        const names = [_][:0]const u8{ locale.tr("Display", "Monitor"), "60", "30" };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromEnum(ctx.frameRate), mouse)) |i| action.* = .{ .frame_rate = @enumFromInt(i) };
    }
    y += ROW_H + 10;
    drawLabel(locale.tr("Particles", "Partículas"), labelX, y);
    {
        const names = [_][:0]const u8{ locale.tr("Full", "Todas"), locale.tr("Light", "Poucas") };
        if (drawSegments(ctrlX, y, ctrlW, &names, @intFromBool(ctx.lightEffects), mouse)) |i| action.* = .{ .light_effects = i == 1 };
    }
    y += ROW_H + 6;
    const hint = locale.tr("30 saves battery. The game rests at 30 in the background.", "30 poupa bateria. Em segundo plano o jogo descansa a 30.");
    text.draw(hint, @as(i32, @intFromFloat(px + PANEL_W / 2)) - @divFloor(text.measure(hint, 14), 2), @intFromFloat(y), 14, C.subtext0);
}

fn drawControlsTab(ctx: Context, px: f32, startY: f32, mouse: rl.Vector2, action: *Action) void {
    const C = theme.Ui;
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
    text.draw(label, @intFromFloat(x), @intFromFloat(y + 10), 19, theme.Ui.subtext1);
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
