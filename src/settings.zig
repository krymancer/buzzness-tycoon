//! Player-facing settings that aren't game state: window mode (and the code
//! that switches it). Language lives in localization.zig, UI scale in
//! ui_scale.zig, volume in audio.zig; the Options screen edits all of them
//! and game.zig persists them in the save file.

const rl = @import("raylib");

pub const WindowMode = enum(u8) {
    /// Decorated, centred 1280x720 window.
    windowed,
    /// Undecorated window covering the monitor. Alt-Tab / Cmd-Tab friendly.
    borderless,
    /// Exclusive fullscreen (GLFW monitor mode). True fullscreen, but the
    /// window manager is sidelined (Alt-Tab quirks).
    fullscreen,

    pub fn fromInt(v: u8) WindowMode {
        return switch (v) {
            0 => .windowed,
            2 => .fullscreen,
            else => .borderless,
        };
    }
};

/// The mode the player chose (persisted). Default: borderless.
pub var windowMode: WindowMode = .borderless;
/// Gamepad cursor eases onto the hovered tile's center when the stick is
/// released (persisted; toggled on the Options > Controls page).
pub var cursorSnap: bool = true;

pub const FlowerCards = enum(u8) { all, planting, off };
pub var flowerCards: FlowerCards = .all;
/// Ask about the guided tour when a new game starts.
pub var offerTour: bool = true;

/// How often to draw. The simulation follows real time at any rate.
pub const FrameRate = enum(u8) { display, sixty, thirty };
pub var frameRate: FrameRate = .display;
/// Fewer drifting particles for older GPUs. Nothing you can click changes.
pub var lightEffects: bool = false;

pub fn effectDivisor() usize {
    return if (lightEffects) 3 else 1;
}

/// Frames per second to aim for. An idle game spends much of its life behind
/// another window, so slow down whenever the player is looking elsewhere.
pub fn frameTarget(rate: FrameRate, focused: bool, refresh: i32) i32 {
    const hz = if (refresh >= 30) refresh else 60;
    if (!focused) return 30;
    return switch (rate) {
        // Vsync sets the pace. The margin only catches drivers that ignore it.
        .display => hz + 10,
        .sixty => 60,
        .thirty => 30,
    };
}

var pacedTarget: i32 = 0;
var pacedVsync = false;

/// Call once a frame. Raylib is only told when something changes.
pub fn pace() void {
    const focused = rl.isWindowFocused();
    const target = frameTarget(frameRate, focused, rl.getMonitorRefreshRate(rl.getCurrentMonitor()));
    const vsync = frameRate == .display and focused;
    if (target != pacedTarget) rl.setTargetFPS(target);
    if (vsync != pacedVsync) {
        if (vsync) rl.setWindowState(.{ .vsync_hint = true }) else rl.clearWindowState(.{ .vsync_hint = true });
    }
    pacedTarget = target;
    pacedVsync = vsync;
}

test "frame pacing rests in the background and survives unknown monitors" {
    const expect = @import("std").testing.expectEqual;
    try expect(130, frameTarget(.display, true, 120));
    try expect(70, frameTarget(.display, true, 0));
    try expect(60, frameTarget(.sixty, true, 144));
    try expect(30, frameTarget(.thirty, true, 144));
    for ([_]FrameRate{ .display, .sixty, .thirty }) |rate| try expect(30, frameTarget(rate, false, 144));
}

/// What the OS window is actually in right now.
var applied: WindowMode = .windowed;

pub fn current() WindowMode {
    return applied;
}

/// Switch the live window to `mode` (no-op if already there) and remember it.
pub fn apply(mode: WindowMode) void {
    windowMode = mode;
    if (mode == applied) return;

    // Always pass through plain windowed so transitions compose.
    switch (applied) {
        .fullscreen => {
            rl.toggleFullscreen();
            centreWindow();
        },
        .borderless => leaveBorderless(),
        .windowed => {},
    }
    switch (mode) {
        .windowed => centreWindow(),
        .borderless => enterBorderless(),
        .fullscreen => {
            const monitor = rl.getCurrentMonitor();
            const mw = rl.getMonitorWidth(monitor);
            const mh = rl.getMonitorHeight(monitor);
            if (mw > 0 and mh > 0) rl.setWindowSize(mw, mh);
            rl.toggleFullscreen();
        },
    }
    applied = mode;
}

/// Alt+Enter: windowed <-> the player's fullscreen-ish preference.
pub fn toggleQuick() void {
    if (applied == .windowed) {
        apply(if (windowMode == .windowed) .borderless else windowMode);
    } else {
        apply(.windowed);
    }
}

fn centreWindow() void {
    const monitor = rl.getCurrentMonitor();
    const mpos = rl.getMonitorPosition(monitor);
    const mw = rl.getMonitorWidth(monitor);
    const mh = rl.getMonitorHeight(monitor);
    rl.clearWindowState(.{ .window_undecorated = true });
    rl.setWindowSize(1280, 720);
    rl.setWindowPosition(@as(i32, @intFromFloat(mpos.x)) + @divFloor(mw - 1280, 2), @as(i32, @intFromFloat(mpos.y)) + @divFloor(mh - 720, 2));
}

// Raylib's desktop backend uses the same GLFW monitor indices. On Cocoa
// the work area is NSScreen.visibleFrame in window points, including the
// monitor origin and excluding reserved menu bar and Dock space.
extern fn glfwGetMonitors(count: *c_int) ?[*]*anyopaque;
extern fn glfwGetMonitorWorkarea(monitor: *anyopaque, x: *c_int, y: *c_int, w: *c_int, h: *c_int) void;

fn macWorkArea(index: i32) ?struct { x: c_int, y: c_int, w: c_int, h: c_int } {
    var count: c_int = 0;
    const monitors = glfwGetMonitors(&count) orelse return null;
    if (index < 0 or index >= count) return null;
    var x: c_int = 0;
    var y: c_int = 0;
    var w: c_int = 0;
    var h: c_int = 0;
    glfwGetMonitorWorkarea(monitors[@intCast(index)], &x, &y, &w, &h);
    if (w <= 0 or h <= 0) return null;
    return .{ .x = x, .y = y, .w = w, .h = h };
}

/// Cover the current monitor with an undecorated, normal-level window. Done
/// by hand: raylib 6.0's ToggleBorderlessWindowed() still calls
/// glfwSetWindowMonitor() with a real monitor (exclusive mode, which
/// captures the display on macOS; raylib #3865).
fn enterBorderless() void {
    const monitor = rl.getCurrentMonitor();
    const mpos = rl.getMonitorPosition(monitor);
    const mw = rl.getMonitorWidth(monitor);
    const mh = rl.getMonitorHeight(monitor);
    if (mw <= 0 or mh <= 0) return;
    const mx: i32 = @intFromFloat(mpos.x);
    const my: i32 = @intFromFloat(mpos.y);

    rl.setWindowState(.{ .window_undecorated = true });
    if (@import("builtin").os.tag == .macos) {
        if (macWorkArea(monitor)) |area| {
            rl.setWindowSize(area.w, area.h);
            rl.setWindowPosition(area.x, area.y);
            rl.setWindowFocused();
            return;
        }
    }
    rl.setWindowSize(mw, mh);
    rl.setWindowPosition(mx, my);
    // macOS keeps normal windows below the menu bar: if the WM pushed us
    // down, give up that strip instead of letting the bottom get clipped.
    const got = rl.getWindowPosition();
    const pushed: i32 = @as(i32, @intFromFloat(got.y)) - my;
    if (pushed > 0) rl.setWindowSize(mw, mh - pushed);
    rl.setWindowFocused();
}

fn leaveBorderless() void {
    centreWindow();
}
