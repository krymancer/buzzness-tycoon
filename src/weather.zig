const rl = @import("raylib");
const std = @import("std");
const locale = @import("localization.zig");
const text = @import("text.zig");

pub fn raining(phase: f32) bool {
    return phase >= 0.38 and phase < 0.48;
}
pub fn growthFactor(phase: f32) f32 {
    return if (raining(phase)) 1.25 else 1;
}

pub fn draw(w: f32, h: f32, time: f32) void {
    rl.drawRectangleRec(rl.Rectangle.init(0, 0, w, h), rl.Color.init(43, 65, 112, 40));
    const drops: usize = @intFromFloat(std.math.clamp(w * h / 5500, 100, 280));
    for (0..drops) |i| {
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

pub fn badge() void {
    const c = @import("theme.zig").CatppuccinMocha.Color;
    const line = locale.tr("Rain   +25% growth & pollen refill", "Chuva   +25% crescimento e reposição de pólen");
    rl.drawRectangleRounded(rl.Rectangle.init(12, 66, @floatFromInt(text.measure(line, 14) + 20), 28), 0.25, 4, c.mantle);
    text.draw(line, 22, 73, 14, c.sky);
}

test "showers accelerate both growth phases during one tenth of the day" {
    try std.testing.expectEqual(@as(f32, 1), growthFactor(0.37));
    try std.testing.expectEqual(@as(f32, 1.25), growthFactor(0.38));
    try std.testing.expectEqual(@as(f32, 1), growthFactor(0.48));
}
