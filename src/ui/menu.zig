//! The shared look and controls of the pause menu, Options and title screen.
//!
//! Every menu is a list with one focused row. Up/Down moves the focus,
//! Left/Right changes a setting and Enter or A activates. Arrow keys, WASD,
//! the D-pad and the left stick all do the same thing. The mouse takes the
//! focus when it moves, so there is never a second highlight.
//!
//! Honey marks what Enter would press, or a setting's current value.
const std = @import("std");
const rl = @import("raylib");
const text = @import("../text.zig");
const theme = @import("../theme.zig");
const input = @import("../input.zig");
const paint_color = @import("../color.zig");
const tr = @import("../localization.zig").tr;

const R = rl.Rectangle.init;
const C = theme.Ui;

/// Pause and Options share one frame, so nothing jumps between them. It fits
/// the smallest canvas in ui_scale.zig.
pub const width: f32 = 604;
pub const height: f32 = 560;
pub const margin: f32 = 24;
pub const inner: f32 = width - 2 * margin;

pub const List = struct {
    focus: usize = 0,
    count: usize = 0,
    next: usize = 0,

    /// Call before drawing rows. Uses last frame's count, like the hotspots.
    pub fn begin(self: *List, step: i32) void {
        self.focus = move(self.focus, self.count, step);
        self.next = 0;
    }

    pub fn end(self: *List) void {
        self.count = self.next;
        if (self.focus >= self.count) self.focus = 0;
    }

    fn move(focus: usize, count: usize, step: i32) usize {
        if (count == 0) return 0;
        const n: i32 = @intCast(count);
        return @intCast(@mod(@as(i32, @intCast(@min(focus, count - 1))) + step, n));
    }

    const Row = struct { index: usize, focused: bool, clicked: bool, confirmed: bool };

    fn row(self: *List, rect: rl.Rectangle) Row {
        const index = self.next;
        self.next += 1;
        const hovered = input.mouseOver(rect);
        if (hovered and (input.mouseMoved() or input.mousePressed())) self.focus = index;
        const focused = self.focus == index;
        return .{ .index = index, .focused = focused, .clicked = hovered and input.mousePressed(), .confirmed = focused and input.menuNav().confirm };
    }
};

/// Dim the game and draw the frame. Returns its top left corner.
pub fn panel(w: f32, h: f32, title: [:0]const u8) rl.Vector2 {
    rl.drawRectangle(0, 0, @intFromFloat(w), @intFromFloat(h), C.pauseOverlay);
    const p = rl.Vector2.init(@round((w - width) / 2), @round((h - height) / 2));
    rl.drawRectangleRounded(R(p.x, p.y, width, height), 0.05, 8, C.mantle);
    rl.drawRectangleRoundedLinesEx(R(p.x, p.y, width, height), 0.05, 8, 2, C.surface2);
    centered(title, p.x + width / 2, p.y + 20, width - 220, 30, C.yellow);
    return p;
}

/// One line about the focused row, then the controls for the active device.
pub fn footer(p: rl.Vector2, about: [:0]const u8, controls: [:0]const u8) void {
    rl.drawRectangleRec(R(p.x + margin, p.y + height - 80, inner, 1), C.surface1);
    centered(about, p.x + width / 2, p.y + height - 68, inner, 16, C.text);
    centered(controls, p.x + width / 2, p.y + height - 36, inner, 15, C.subtext0);
}

pub const Button = struct { hint: [:0]const u8 = "", face: ?rl.Color = null, center: bool = false };

/// A row that does something. True when clicked or confirmed.
pub fn button(list: *List, rect: rl.Rectangle, label: [:0]const u8, opts: Button) bool {
    const row = list.row(rect);
    const face = if (!row.focused) C.surface0 else opts.face orelse C.honey;
    const ink = if (!row.focused) C.text else if (opts.face != null) C.base else C.onHoney;
    rl.drawRectangleRounded(rect, 0.18, 5, face);
    const y = rect.y + (rect.height - 20) / 2;
    if (opts.center) {
        centered(label, rect.x + rect.width / 2, y, rect.width - 20, 20, ink);
    } else {
        fit(label, rect.x + 20, y, rect.width - 150, 20, ink);
        const w: f32 = @floatFromInt(text.measure(opts.hint, 16));
        text.draw(opts.hint, @intFromFloat(rect.x + rect.width - w - 20), @intFromFloat(y + 2), 16, if (row.focused) ink else C.subtext0);
    }
    if (!row.clicked and !row.confirmed) return false;
    input.consumeConfirm();
    return true;
}

const control_x: f32 = 210;

fn setting(rect: rl.Rectangle, label: [:0]const u8, focused: bool) rl.Rectangle {
    rl.drawRectangleRounded(rect, @min(0.2, 9 / rect.height), 5, if (focused) C.surface1 else C.surface0);
    if (focused) rl.drawRectangleRoundedLinesEx(rect, @min(0.2, 9 / rect.height), 5, 2, C.honey);
    fit(label, rect.x + 16, rect.y + rect.height / 2 - 9, control_x - 26, 18, if (focused) C.text else C.subtext1);
    return R(rect.x + control_x, rect.y + 6, rect.width - control_x - 8, rect.height - 12);
}

/// Pick one of a few named values. Returns the new index when it changes.
pub fn choice(list: *List, rect: rl.Rectangle, label: [:0]const u8, names: []const [:0]const u8, current: usize) ?usize {
    const row = list.row(rect);
    const area = setting(rect, label, row.focused);
    return segments(area, names, current) orelse stepped(row, names.len, current);
}

fn stepped(row: List.Row, count: usize, current: usize) ?usize {
    if (!row.focused) return null;
    const nav = input.menuNav();
    // Enter goes around. Left and Right stop at the ends.
    const to = nextValue(count, current, nav.x, nav.confirm);
    if (nav.confirm) input.consumeConfirm();
    return if (to == current) null else to;
}

fn nextValue(count: usize, current: usize, step: i32, wrap: bool) usize {
    if (wrap) return (current + 1) % count;
    return @intCast(std.math.clamp(@as(i32, @intCast(current)) + step, 0, @as(i32, @intCast(count)) - 1));
}

/// A strip of names with the current one filled. Returns the clicked index.
pub fn segments(area: rl.Rectangle, names: []const [:0]const u8, current: usize) ?usize {
    rl.drawRectangleRounded(area, 0.25, 5, C.crust);
    const w = area.width / @as(f32, @floatFromInt(names.len));
    var picked: ?usize = null;
    for (names, 0..) |name, i| {
        const box = R(area.x + w * @as(f32, @floatFromInt(i)) + 2, area.y + 2, w - 4, area.height - 4);
        const hovered = input.mouseOver(box);
        if (i == current) rl.drawRectangleRounded(box, 0.25, 5, C.honey) else if (hovered) rl.drawRectangleRounded(box, 0.25, 5, C.surface2);
        centered(name, box.x + box.width / 2, box.y + box.height / 2 - 8, box.width - 8, 16, if (i == current) C.onHoney else C.text);
        if (hovered and input.mousePressed()) {
            input.consumeConfirm();
            if (i != current) picked = i;
        }
    }
    return picked;
}

pub const Change = struct { value: f32, done: bool };

var dragging: ?usize = null;
var draft: f32 = 0;

/// Drop a drag that a closing menu interrupted.
pub fn release() void {
    dragging = null;
}

/// A bar the mouse can drag and the keys move by `step`. `done` marks the end
/// of a drag, for settings that should only apply once.
pub fn slider(list: *List, rect: rl.Rectangle, label: [:0]const u8, current: f32, min: f32, max: f32, step: f32, comptime format: [:0]const u8, unit: f32) ?Change {
    const row = list.row(rect);
    const area = setting(rect, label, row.focused);
    const track = R(area.x + 10, area.y + area.height / 2 - 5, area.width - 82, 10);
    var change: ?Change = null;

    if (row.clicked and input.mouseOver(R(track.x - 10, rect.y, track.width + 20, rect.height))) {
        dragging = row.index;
        input.consumeConfirm();
    }
    if (dragging == row.index) {
        const at = std.math.clamp((input.pointerPos().x - track.x) / track.width, 0, 1);
        draft = snap(min + at * (max - min), min, max, step);
        const done = !input.confirmDown();
        if (done) dragging = null;
        if (done or draft != current) change = .{ .value = draft, .done = done };
    } else if (row.focused and input.menuNav().x != 0) {
        const to = snap(current + step * @as(f32, @floatFromInt(input.menuNav().x)), min, max, step);
        if (to != current) change = .{ .value = to, .done = true };
    }

    const shown = if (change) |c| c.value else if (dragging == row.index) draft else current;
    const at = if (max > min) std.math.clamp((shown - min) / (max - min), 0, 1) else 1;
    rl.drawRectangleRounded(track, 1, 5, C.crust);
    if (at > 0.02) rl.drawRectangleRounded(R(track.x, track.y, track.width * at, track.height), 1, 5, C.honey);
    rl.drawCircleV(.{ .x = track.x + track.width * at, .y = track.y + 5 }, if (row.focused) 10 else 8, C.honey);
    const value = rl.textFormat(format, .{@as(f64, shown * unit)});
    const w: f32 = @floatFromInt(text.measure(value, 16));
    text.draw(value, @intFromFloat(area.x + area.width - w - 8), @intFromFloat(area.y + area.height / 2 - 8), 16, C.text);
    return change;
}

fn snap(value: f32, min: f32, max: f32, step: f32) f32 {
    return std.math.clamp(@round(value / step) * step, min, max);
}

/// The three looks side by side. Works like `choice`.
pub fn styles(list: *List, rect: rl.Rectangle, label: [:0]const u8, current: theme.Style) ?theme.Style {
    const all = comptime std.enums.values(theme.Style);
    const row = list.row(rect);
    const area = setting(rect, label, row.focused);
    const w = (area.width - 6 * @as(f32, all.len - 1)) / all.len;
    var picked = stepped(row, all.len, @intFromEnum(current));
    for (all, 0..) |style, i| {
        const c = style.scheme();
        const card = R(area.x + @as(f32, @floatFromInt(i)) * (w + 6), area.y, w, area.height);
        const hovered = input.mouseOver(card);
        rl.drawRectangleRounded(card, 0.14, 5, c.mantle);
        if (style == current or hovered) rl.drawRectangleRoundedLinesEx(card, 0.14, 5, if (style == current) 3 else 1, C.honey);
        fit(style.name(), card.x + 9, card.y + 8, w - 16, 15, c.text);
        rl.drawRectangleRounded(R(card.x + 9, card.y + 30, w - 18, 8), 0.5, 4, c.surface1);
        rl.drawRectangleRounded(R(card.x + 9, card.y + 30, (w - 18) * 0.6, 8), 0.5, 4, c.honey);
        for ([_]rl.Color{ c.green, c.mauve, c.peach, c.sky }, 0..) |swatch, k| {
            rl.drawRectangleRounded(R(card.x + 9 + @as(f32, @floatFromInt(k)) * 19, card.y + 45, 14, 9), 0.4, 4, swatch);
        }
        if (hovered and input.mousePressed()) {
            input.consumeConfirm();
            if (style != current) picked = i;
        }
    }
    return if (picked) |i| all[i] else null;
}

/// Quiet button for the mouse. Keys and pads have their own shortcut.
pub fn back(rect: rl.Rectangle) bool {
    const hovered = input.mouseOver(rect);
    rl.drawRectangleRounded(rect, 0.25, 5, if (hovered) C.surface2 else C.surface0);
    centered(tr("< Back", "< Voltar"), rect.x + rect.width / 2, rect.y + rect.height / 2 - 8, rect.width - 12, 16, C.text);
    if (!hovered or !input.mousePressed()) return false;
    input.consumeConfirm();
    return true;
}

pub fn fit(value: [:0]const u8, x: f32, y: f32, w: f32, wanted: i32, color: rl.Color) void {
    const size = fitted(value, w, wanted);
    text.draw(value, @intFromFloat(x), @intFromFloat(y + @as(f32, @floatFromInt(wanted - size)) / 2), size, color);
}

pub fn centered(value: [:0]const u8, x: f32, y: f32, w: f32, wanted: i32, color: rl.Color) void {
    const size = fitted(value, w, wanted);
    const left = x - @as(f32, @floatFromInt(text.measure(value, size))) / 2;
    text.draw(value, @intFromFloat(left), @intFromFloat(y + @as(f32, @floatFromInt(wanted - size)) / 2), size, color);
}

fn fitted(value: [:0]const u8, w: f32, wanted: i32) i32 {
    var size = wanted;
    while (size > 10 and @as(f32, @floatFromInt(text.measure(value, size))) > w) size -= 1;
    return size;
}

test "focus wraps, survives a shorter list and rests on an empty one" {
    const expect = std.testing.expectEqual;
    try expect(@as(usize, 4), List.move(0, 5, -1));
    try expect(@as(usize, 0), List.move(4, 5, 1));
    try expect(@as(usize, 1), List.move(9, 2, 0));
    try expect(@as(usize, 0), List.move(3, 0, 1));
}

test "settings stop at the ends, Enter goes around and sliders land on their steps" {
    const expect = std.testing.expectEqual;
    try expect(@as(usize, 0), nextValue(3, 0, -1, false));
    try expect(@as(usize, 2), nextValue(3, 2, 1, false));
    try expect(@as(usize, 0), nextValue(3, 2, 0, true));
    try std.testing.expectApproxEqAbs(@as(f32, 0.7), snap(0.713, 0, 1, 0.05), 0.0001);
    try expect(@as(f32, 1.27), snap(9, 0.6, 1.27, 0.1));
}
