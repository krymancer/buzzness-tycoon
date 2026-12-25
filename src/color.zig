//! Colour helpers in plain Zig.
//!
//! These match raylib's Fade/ColorTint/ColorLerp family but inline into the
//! loops that call them thousands of times a frame, and `hex` works at
//! comptime for palettes. See raylib.zig for how colours reach C.

const std = @import("std");
const rl = @import("raylib");

/// 0xRRGGBBAA, usable at comptime.
pub fn hex(value: u32) rl.Color {
    return .{
        .r = @truncate(value >> 24),
        .g = @truncate(value >> 16),
        .b = @truncate(value >> 8),
        .a = @truncate(value),
    };
}

/// Replace the alpha (0..1), like raylib's Fade and ColorAlpha.
pub fn fade(c: rl.Color, alpha: f32) rl.Color {
    return .{ .r = c.r, .g = c.g, .b = c.b, .a = channel(alpha * 255) };
}

/// Multiply two colours channel by channel.
pub fn tint(c: rl.Color, by: rl.Color) rl.Color {
    return .{ .r = mul(c.r, by.r), .g = mul(c.g, by.g), .b = mul(c.b, by.b), .a = mul(c.a, by.a) };
}

pub fn lerp(a: rl.Color, b: rl.Color, amount: f32) rl.Color {
    const t = std.math.clamp(amount, 0, 1);
    return .{ .r = mix(a.r, b.r, t), .g = mix(a.g, b.g, t), .b = mix(a.b, b.b, t), .a = mix(a.a, b.a, t) };
}

pub fn hsv(hue: f32, saturation: f32, value: f32) rl.Color {
    return .{
        .r = hsvChannel(5, hue, saturation, value),
        .g = hsvChannel(3, hue, saturation, value),
        .b = hsvChannel(1, hue, saturation, value),
        .a = 255,
    };
}

fn hsvChannel(n: f32, hue: f32, saturation: f32, value: f32) u8 {
    const k = @mod(n + hue / 60, 6);
    const t = std.math.clamp(@min(k, 4 - k), 0, 1);
    return channel((value - value * saturation * t) * 255);
}

fn mul(a: u8, b: u8) u8 {
    return @intCast(@as(u16, a) * b / 255);
}

fn mix(a: u8, b: u8, t: f32) u8 {
    return channel(@as(f32, @floatFromInt(a)) * (1 - t) + @as(f32, @floatFromInt(b)) * t);
}

fn channel(value: f32) u8 {
    return @intFromFloat(std.math.clamp(value, 0, 255));
}

test "colour helpers keep raylib's results" {
    const ink = rl.Color.init(24, 24, 37, 255);
    const sun = rl.Color.init(255, 250, 240, 255);
    try std.testing.expectEqual(rl.Color.init(24, 24, 37, 239), fade(ink, 0.94));
    try std.testing.expectEqual(rl.Color.init(24, 23, 34, 255), tint(ink, sun));
    try std.testing.expectEqual(rl.Color.init(139, 137, 138, 255), lerp(ink, sun, 0.5));
    try std.testing.expectEqual(rl.Color.init(16, 32, 48, 64), hex(0x10203040));
    try std.testing.expectEqual(rl.Color.init(153, 255, 101, 255), hsv(100, 0.6, 1));
    try std.testing.expectEqual(@as(u8, 0), fade(ink, -3).a);
    try std.testing.expectEqual(@as(u8, 255), fade(ink, 9).a);
}
