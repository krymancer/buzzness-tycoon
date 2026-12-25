//! Immediate-mode button and segment drawn in a chunky pixel-art
//! style (2px black-ish outline with notched corners, flat face, darker
//! bottom lip) to match the Kenney prompt icons. These read the unified
//! input layer (mouse or gamepad virtual cursor) and register themselves as
//! d-pad hotspots, which raygui — polling the raw mouse internally — could
//! not do.

const rl = @import("raylib");
const std = @import("std");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const input = @import("../input.zig");

const BORDER: f32 = 2;
const LIP: f32 = 4;

fn darken(c: rl.Color, k: f32) rl.Color {
    return rl.Color.init(
        @intFromFloat(@as(f32, @floatFromInt(c.r)) * k),
        @intFromFloat(@as(f32, @floatFromInt(c.g)) * k),
        @intFromFloat(@as(f32, @floatFromInt(c.b)) * k),
        c.a,
    );
}

/// Pixel-key panel: notched-corner outline, flat face, darker bottom lip.
/// `pressed` drops the lip so the key reads as pushed in.
fn pixelPanel(rect: rl.Rectangle, face: rl.Color, pressed: bool) void {
    const outline = theme.Ui.crust;
    const x = rect.x;
    const y = rect.y;
    const w = rect.width;
    const h = rect.height;
    // Outline strips (leave the 2x2 corners open — pixel "rounding").
    rl.drawRectangleRec(rl.Rectangle.init(x + BORDER, y, w - 2 * BORDER, BORDER), outline);
    rl.drawRectangleRec(rl.Rectangle.init(x + BORDER, y + h - BORDER, w - 2 * BORDER, BORDER), outline);
    rl.drawRectangleRec(rl.Rectangle.init(x, y + BORDER, BORDER, h - 2 * BORDER), outline);
    rl.drawRectangleRec(rl.Rectangle.init(x + w - BORDER, y + BORDER, BORDER, h - 2 * BORDER), outline);
    // Face and bottom lip.
    rl.drawRectangleRec(rl.Rectangle.init(x + BORDER, y + BORDER, w - 2 * BORDER, h - 2 * BORDER), face);
    if (!pressed) {
        rl.drawRectangleRec(rl.Rectangle.init(x + BORDER, y + h - BORDER - LIP, w - 2 * BORDER, LIP), darken(face, 0.72));
    }
}

pub const ButtonOpts = struct {
    enabled: bool = true,
    textColor: ?rl.Color = null,
    fontSize: i32 = 19,
    /// Key face color override (e.g. red for a destructive confirm); hover
    /// darkens it slightly instead of switching to peach.
    face: ?rl.Color = null,
};

fn same(a: rl.Color, b: rl.Color) bool {
    return a.r == b.r and a.g == b.g and a.b == b.b;
}

/// Honey-coloured pixel-key action button. True when clicked.
pub fn button(rect: rl.Rectangle, label: [:0]const u8) bool {
    return buttonEx(rect, label, .{});
}

pub fn buttonEx(rect: rl.Rectangle, label: [:0]const u8, opts: ButtonOpts) bool {
    const C = theme.Ui;
    if (opts.enabled) input.registerHotspot(rect);

    const hovered = opts.enabled and rl.checkCollisionPointRec(input.pointerPos(), rect);
    const pressed = hovered and input.confirmDown();

    // Yellow is an ink. As a button face it becomes honey.
    const sweet = if (opts.face) |f| same(f, C.yellow) else true;
    const face = if (!opts.enabled)
        C.surface0
    else if (sweet)
        (if (!hovered) C.honey else if (opts.face == null and theme.style != .picnic) C.peach else darken(C.honey, 0.88))
    else
        (if (hovered) darken(opts.face.?, 0.88) else opts.face.?);
    const labelColor = if (!opts.enabled) C.subtext0 else opts.textColor orelse if (sweet) C.onHoney else C.base;

    const off: f32 = if (pressed) 2 else 0;
    const r = rl.Rectangle.init(rect.x, rect.y + off, rect.width, rect.height - off);
    pixelPanel(r, face, pressed);

    const tw = text.measure(label, opts.fontSize);
    const tx = @as(i32, @intFromFloat(r.x + r.width / 2)) - @divFloor(tw, 2);
    const ty = @as(i32, @intFromFloat(r.y + (r.height - LIP - @as(f32, @floatFromInt(opts.fontSize))) / 2 + 1));
    text.draw(label, tx, ty, opts.fontSize, labelColor);

    const clicked = hovered and opts.enabled and input.confirmPressed();
    if (clicked) input.consumeConfirm();
    return clicked;
}

/// Segmented toggle chip (used for option rows). True when clicked.
pub fn segment(rect: rl.Rectangle, label: [:0]const u8, selected: bool) bool {
    const C = theme.Ui;
    input.registerHotspot(rect);
    const hovered = rl.checkCollisionPointRec(input.pointerPos(), rect);
    const face = if (selected) C.honey else if (hovered) C.surface2 else C.surface1;
    pixelPanel(rect, face, false);
    const tw = text.measure(label, 17);
    text.draw(
        label,
        @as(i32, @intFromFloat(rect.x + rect.width / 2)) - @divFloor(tw, 2),
        @as(i32, @intFromFloat(rect.y + (rect.height - LIP - 17) / 2 + 1)),
        17,
        if (selected) C.onHoney else C.text,
    );
    const clicked = hovered and input.confirmPressed();
    if (clicked) input.consumeConfirm();
    return clicked;
}
