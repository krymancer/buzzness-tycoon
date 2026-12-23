const rl = @import("raylib");
const text = @import("../text.zig");
const std = @import("std");
const theme = @import("../theme.zig");
const assets = @import("../assets.zig");
const locale = @import("../localization.zig");
const build_options = @import("build_options");

pub const TitleScreenAction = enum {
    none,
    /// Resume the loaded save (or start fresh when there is none).
    play,
    /// Wipe progress and start over. Only emitted after a confirm click.
    new_game,
    quit,
    options,
};

const input = @import("../input.zig");
const menu = @import("menu.zig");
var confirming = false;
var list: menu.List = .{};
/// The New Game question. Starts on Cancel.
var question: menu.List = .{};

fn confirmReset(cx: f32, cy: f32) TitleScreenAction {
    const C = theme.Ui;
    const tr = locale.tr;
    const x = cx - 300;
    // Keep both choices below the New Game button so a double-click cannot overwrite a save.
    const y = cy - 94;
    rl.drawRectangleRounded(rl.Rectangle.init(x, y, 600, 256), 0.08, 6, C.mantle);
    rl.drawRectangleRoundedLinesEx(rl.Rectangle.init(x, y, 600, 256), 0.08, 6, 2, C.peach);
    text.draw(tr("Replace your save?", "Substituir o jogo salvo?"), @intFromFloat(x + 22), @intFromFloat(y + 20), 23, C.peach);
    _ = text.wrapped(tr("New Game erases this meadow, bees, honey, upgrades and Prestige progress, including Royal Jelly.", "Novo Jogo apaga o campo, as abelhas, o mel, as melhorias e o Prestígio, incluindo a Geleia Real."), x + 22, y + 60, 556, 16, C.text, 3);
    _ = text.wrapped(tr("You keep Discoveries, handbook notes and lifetime records for honey earned, wilted flowers cleared and peak bee count.", "Ficam as Descobertas, as notas do manual e os recordes de mel ganho, flores murchas limpas e pico de abelhas."), x + 22, y + 126, 556, 15, C.green, 3);
    const nav = input.menuNav();
    question.begin(nav.x + nav.y);
    defer question.end();
    const cancel = menu.button(&question, rl.Rectangle.init(x + 22, y + 194, 262, 42), tr("Cancel", "Cancelar"), .{ .center = true });
    const replace = menu.button(&question, rl.Rectangle.init(x + 316, y + 194, 262, 42), tr("Replace save", "Substituir jogo"), .{ .center = true, .face = C.red });
    if (cancel or rl.isKeyPressed(.escape) or input.cancelPressed()) {
        confirming = false;
    } else if (replace) {
        confirming = false;
        return .new_game;
    }
    return .none;
}

// Module-level texture storage for background bees
var beeTexture: ?rl.Texture = null;

pub fn init() void {
    if (beeTexture == null) {
        beeTexture = assets.loadTextureFromMemory(assets.bee_png) catch null;
    }
}

pub fn deinit() void {
    if (beeTexture) |tex| {
        rl.unloadTexture(tex);
        beeTexture = null;
    }
}

/// Draw title screen and return action taken by user
pub fn draw(screenWidth: f32, screenHeight: f32, hasSave: bool) TitleScreenAction {
    // Lazy init texture on first draw
    if (beeTexture == null) {
        init();
    }
    const centerX = screenWidth / 2;
    const centerY = screenHeight / 2;

    // Animated background - subtle pulsing
    const time = @as(f32, @floatCast(rl.getTime()));

    // Draw some decorative animated bees in background
    drawBackgroundBees(screenWidth, screenHeight, time);

    // Title text with shadow
    if (confirming and hasSave) return confirmReset(centerX, centerY);
    const titleText = "Buzzness Tycoon";
    const titleFontSize: i32 = 64;
    const titleWidth = text.measure(titleText, titleFontSize);
    const titleX = @as(i32, @intFromFloat(centerX)) - @divFloor(titleWidth, 2);
    const titleY = @as(i32, @intFromFloat(centerY)) - 150;

    // Shadow
    text.draw(titleText, titleX + 3, titleY + 3, titleFontSize, theme.CatppuccinMocha.Color.crust);
    // Main title with animated color
    const titlePulse = 0.8 + @sin(time * 2.0) * 0.2;
    const titleColor = rl.Color.init(
        @intFromFloat(@as(f32, @floatFromInt(theme.CatppuccinMocha.Color.yellow.r)) * titlePulse),
        @intFromFloat(@as(f32, @floatFromInt(theme.CatppuccinMocha.Color.yellow.g)) * titlePulse),
        @intFromFloat(@as(f32, @floatFromInt(theme.CatppuccinMocha.Color.yellow.b)) * titlePulse),
        255,
    );
    text.draw(titleText, titleX, titleY, titleFontSize, titleColor);

    // Subtitle
    const subtitleText = locale.tr("A Bee Idle Game", "Um jogo idle de abelhas");
    const subtitleFontSize: i32 = 24;
    const subtitleWidth = text.measure(subtitleText, subtitleFontSize);
    const subtitleX = @as(i32, @intFromFloat(centerX)) - @divFloor(subtitleWidth, 2);
    text.draw(subtitleText, subtitleX, titleY + 70, subtitleFontSize, theme.CatppuccinMocha.Color.subtext0);

    // Buttons
    const buttonWidth: f32 = 270;
    const buttonHeight: f32 = 50;
    const buttonX = centerX - buttonWidth / 2;
    const buttonSpacing: f32 = 62;
    // Keep the column centred whether it has 3 or 4 buttons.
    const buttonCount: f32 = if (hasSave) 4 else 3;
    const buttonStartY = centerY + 5 - (buttonCount - 3) * buttonSpacing / 2;
    var by = buttonStartY;

    var action: TitleScreenAction = .none;
    list.begin(input.menuNav().y);
    const playLabel = if (hasSave) locale.tr("Continue", "Continuar") else locale.tr("Play", "Jogar");
    if (menu.button(&list, rl.Rectangle.init(buttonX, by, buttonWidth, buttonHeight), playLabel, .{ .center = true })) action = .play;
    by += buttonSpacing;

    // New Game (only when there is something to overwrite)
    if (hasSave) {
        if (menu.button(&list, rl.Rectangle.init(buttonX, by, buttonWidth, buttonHeight), locale.tr("New Game", "Novo Jogo"), .{ .center = true })) {
            confirming = true;
            question = .{};
        }
        by += buttonSpacing;
    }

    if (menu.button(&list, rl.Rectangle.init(buttonX, by, buttonWidth, buttonHeight), locale.tr("Options", "Opções"), .{ .center = true })) action = .options;
    by += buttonSpacing;
    if (menu.button(&list, rl.Rectangle.init(buttonX, by, buttonWidth, buttonHeight), locale.tr("Quit", "Sair"), .{ .center = true })) action = .quit;
    list.end();

    // Version text
    const versionText = if (build_options.beta) "DAILY BUZZ BETA · " ++ build_options.version else "v" ++ build_options.version;
    const versionFontSize: i32 = 16;
    if (build_options.beta) {
        text.drawOutline(versionText, 10, @as(i32, @intFromFloat(screenHeight)) - 26, versionFontSize, theme.CatppuccinMocha.Color.yellow, theme.CatppuccinMocha.Color.crust);
    } else text.draw(versionText, 10, @as(i32, @intFromFloat(screenHeight)) - 26, versionFontSize, theme.CatppuccinMocha.Color.overlay0);

    text.draw("BoldPixels by YukiPixels | CC BY-SA 4.0", 10, @as(i32, @intFromFloat(screenHeight)) - 48, 12, theme.CatppuccinMocha.Color.overlay0);

    // Controls hint
    const hintText = locale.tr("Alt+Enter: Toggle Fullscreen", "Alt+Enter: Alternar tela cheia");
    const hintWidth = text.measure(hintText, 16);
    text.draw(hintText, @as(i32, @intFromFloat(screenWidth)) - hintWidth - 10, @as(i32, @intFromFloat(screenHeight)) - 26, 16, theme.CatppuccinMocha.Color.overlay0);

    return action;
}

/// Draw animated bees flying in the background using actual bee sprite
fn drawBackgroundBees(screenWidth: f32, screenHeight: f32, time: f32) void {
    const tex = beeTexture orelse return;

    const beeCount = 8;
    const beeScale: f32 = 0.4; // Scale down the bee sprite

    for (0..beeCount) |i| {
        const fi = @as(f32, @floatFromInt(i));
        const speed = 30.0 + fi * 10.0;
        const yOffset = fi * (screenHeight / @as(f32, @floatFromInt(beeCount)));

        // Each bee has different phase and path
        const phase = fi * 1.5;
        const x = @mod(time * speed + fi * 200.0, screenWidth + 100.0) - 50.0;
        const y = yOffset + @sin(time * 2.0 + phase) * 30.0;

        // Calculate rotation based on movement (slight wobble)
        const rotation = @sin(time * 4.0 + phase) * 10.0;

        // Draw bee sprite with transparency
        const texWidth = @as(f32, @floatFromInt(tex.width)) * beeScale;
        const texHeight = @as(f32, @floatFromInt(tex.height)) * beeScale;

        rl.drawTexturePro(
            tex,
            rl.Rectangle.init(0, 0, @floatFromInt(tex.width), @floatFromInt(tex.height)),
            rl.Rectangle.init(x, y, texWidth, texHeight),
            rl.Vector2.init(texWidth / 2, texHeight / 2),
            rotation,
            rl.Color.init(255, 255, 255, 120), // Semi-transparent
        );
    }
}
