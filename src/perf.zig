//! Dev timing for BT_PERF=1: where a frame's CPU time goes, averaged over a
//! run and printed on exit. Pair it with BT_UNCAPPED=1 and BT_SHOOT=N.
const std = @import("std");
const rl = @import("raylib");

pub var enabled = false;
/// Ignore shader warm-up, the first texture uploads and window animation.
const warmup = 90;

var frames: u32 = 0;
var updateTotal: f64 = 0;
var drawTotal: f64 = 0;
var frameTotal: f64 = 0;
var worst: f64 = 0;
var frameStart: f64 = 0;
var mark: f64 = 0;

pub fn beginFrame() void {
    if (!enabled) return;
    const now = rl.getTime();
    if (frames > warmup) {
        frameTotal += now - frameStart;
        worst = @max(worst, now - frameStart);
    }
    frameStart = now;
    mark = now;
    frames += 1;
}

pub fn endUpdate() void {
    lap(&updateTotal);
}

/// After every batch is submitted, before the buffer swap.
pub fn endDraw() void {
    lap(&drawTotal);
}

fn lap(total: *f64) void {
    if (!enabled) return;
    const now = rl.getTime();
    if (frames > warmup) total.* += now - mark;
    mark = now;
}

pub fn report() void {
    if (!enabled or frames <= warmup + 1) return;
    const n: f64 = @floatFromInt(frames - warmup);
    std.debug.print("PERF frames {d} update {d:.3} ms draw {d:.3} ms frame {d:.3} ms worst {d:.2} ms\n", .{
        frames - warmup, updateTotal / n * 1000, drawTotal / n * 1000, frameTotal / n * 1000, worst * 1000,
    });
}
