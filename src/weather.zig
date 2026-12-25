const rl = @import("raylib");
const std = @import("std");

const start: f32 = 0.38;
const end: f32 = 0.48;

pub fn raining(phase: f32) bool {
    return phase >= start and phase < end;
}
pub fn growthFactor(phase: f32) f32 {
    return if (raining(phase)) 1.25 else 1;
}

pub fn draw(w: f32, h: f32, time: f32, detail: usize) void {
    rl.drawRectangleRec(rl.Rectangle.init(0, 0, w, h), rl.Color.init(43, 65, 112, 40));
    const drops: usize = @intFromFloat(std.math.clamp(w * h / 5500, 100, 280));
    for (0..drops / detail) |i| {
        const n: f32 = @floatFromInt(i);
        const y = @mod(n * 197 + time * (220 + @mod(n, 4) * 30), h + 16);
        const x = @mod(n * 317 - y * 0.25, w);
        const near = i % 3 == 0;
        const length: f32 = if (near) 16 else 10;
        const a = rl.Vector2.init(x, y);
        const b = rl.Vector2.init(x - length * 0.25, y + length);
        if (near) rl.drawLineEx(a, b, 3.5, rl.Color.init(55, 84, 143, 100));
        rl.drawLineEx(a, b, if (near) 2 else 1.5, rl.Color.init(219, 242, 255, if (near) 225 else 165));
    }
}

pub fn secondsLeft(phase: f32, day: f32) ?u32 {
    const wet = raining(phase);
    const distance = if (wet) end - phase else if (phase < start) start - phase else (1 - phase) + start;
    const seconds = distance * day;
    if (!wet and seconds > 15) return null;
    return @intFromFloat(@max(1, @ceil(seconds)));
}

test "showers accelerate both growth phases during one tenth of the day" {
    try std.testing.expectEqual(@as(f32, 1), growthFactor(0.37));
    try std.testing.expectEqual(@as(f32, 1.25), growthFactor(0.38));
    try std.testing.expectEqual(@as(f32, 1), growthFactor(0.48));
}

test "forecast appears shortly before rain and counts down to clearing" {
    try std.testing.expect(secondsLeft(0.30, 300) == null);
    try std.testing.expectEqual(@as(u32, 12), secondsLeft(0.34, 300).?);
    try std.testing.expectEqual(@as(u32, 30), secondsLeft(start, 300).?);
    try std.testing.expectEqual(@as(u32, 1), secondsLeft(0.479, 300).?);
    try std.testing.expect(secondsLeft(end, 300) == null);
    try std.testing.expectEqual(@as(u32, 10), secondsLeft(0.9, 20).?);
}
