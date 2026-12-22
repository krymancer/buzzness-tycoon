const rl = @import("raylib");
const paint_color = @import("color.zig");
const State = @import("almanac.zig").State;
const C = @import("theme.zig").CatppuccinMocha.Color;
const clock = @import("clock.zig");
const soft = @import("soft.zig");

pub fn tint(a: *const State, base: rl.Color) rl.Color {
    // The terrain is opaque in every season. Scale RGB only, leaving the
    // atlas itself responsible for the transparent corners of each tile.
    const rgb = [_][3]u16{ .{ 255, 255, 255 }, .{ 255, 242, 190 }, .{ 255, 173, 132 }, .{ 189, 224, 255 } };
    const mul = rgb[@intFromEnum(a.season())];
    return .{
        .r = @intCast(@as(u16, base.r) * mul[0] / 255),
        .g = @intCast(@as(u16, base.g) * mul[1] / 255),
        .b = @intCast(@as(u16, base.b) * mul[2] / 255),
        .a = 255,
    };
}

test "terrain stays opaque through the seasonal cycle at noon and dusk" {
    const std = @import("std");
    for ([_]f64{ 0, 299.99, 300, 599.99, 600, 899.99, 900, 1199.99 }) |seconds| {
        const state: State = .{ .seconds = seconds };
        for ([_]rl.Color{ rl.Color.white, rl.Color.init(150, 165, 210, 254) }) |base| {
            const result = tint(&state, base);
            try std.testing.expectEqual(255, result.a);
            const expected = switch (state.season()) {
                .spring => base.g,
                .summer => if (base.g == 255) @as(u8, 242) else 156,
                .autumn => if (base.g == 255) @as(u8, 173) else 111,
                .winter => if (base.g == 255) @as(u8, 224) else 144,
            };
            try std.testing.expectEqual(expected, result.g);
        }
    }
}

pub fn draw(a: *const State, w: f32, h: f32, detail: usize) void {
    const time: f32 = @floatCast(clock.time());
    const season = a.season();
    const shade = switch (season) {
        .spring => C.pink,
        .summer => C.yellow,
        .autumn => C.peach,
        .winter => C.sky,
    };
    rl.drawRectangleRec(rl.Rectangle.init(0, 0, w, h), paint_color.fade(shade, if (season == .winter) 0.14 else 0.055));
    const count = @as(usize, if (season == .winter) 112 else 38) / detail;
    for (0..count) |i| {
        const n: f32 = @floatFromInt(i);
        const t = time * (0.6 + @mod(n * 0.43, 0.9));
        const x = @mod(n * 239 + t * 14 + 24 * @sin(n + t), w + 20) - 10;
        const y = @mod(n * 151 + t * (if (season == .summer) @as(f32, -9) else 26), h + 20) - 10;
        const size = 2 + @mod(n, 3);
        switch (season) {
            .winter => soft.disc(.solid, x, y, size / 2, paint_color.fade(C.text, 0.8)),
            .summer => soft.disc(.solid, x, y, size, paint_color.fade(shade, 0.33 + 0.27 * @sin(t))),
            else => {
                const color = if (i % 2 == 0) shade else if (season == .spring) C.rosewater else C.maroon;
                rl.drawRectanglePro(rl.Rectangle.init(x, y, size * 2, size), .{ .x = size, .y = size / 2 }, 48 * @sin(t * 2 + n), color);
            },
        }
    }
    if (a.migration()) {
        const age: f32 = @floatCast(@mod(a.seconds, 300) - 15);
        for (0..16) |i| {
            const n: f32 = @floatFromInt(i);
            const progress = (age - n * 0.95) / (25 + @mod(n * 3, 10));
            if (progress < 0 or progress > 1) continue;
            const x = progress * (w + 90) - 45;
            const y = h * (0.22 + @mod(n * 0.31, 0.61) - progress * 0.13) + 22 * @sin(time * 1.7 + n) + 6 * @sin(time * 4 + n);
            butterfly(x, y, 1 + @mod(n, 3) * 0.25, time * 13 + n, ([_]rl.Color{ C.peach, C.mauve, C.sky, C.pink })[i % 4]);
        }
    }
    if (a.celebration > 0) {
        const age = 2 - a.celebration;
        for (0..32) |i| {
            const n: f32 = @floatFromInt(i);
            const x = w / 2 + @sin(n * 7) * age * 185;
            const y = 42 + age * (age * 98 + @cos(n) * 72);
            rl.drawRectanglePro(rl.Rectangle.init(x, y, 6, 3), .{ .x = 3, .y = 2 }, age * 300 + n * 19, paint_color.fade(if (i % 2 == 0) C.yellow else shade, a.celebration / 2));
        }
    }
}

fn butterfly(x: f32, y: f32, s: f32, t: f32, color: rl.Color) void {
    const span = s * (0.25 + 0.75 * @abs(@sin(t)));
    for ([_]f32{ -1, 1 }) |side| {
        const dx = side * span;
        for ([_]f32{ 0, 1 }) |back| {
            const wing = rl.Vector2.init(x + (6 - back * 2) * dx, y + (-3 + back * 6) * s);
            const rx = (6 - back * 2) * span;
            const ry = (5 - back) * s;
            soft.ellipse(.solid, wing.x, wing.y, rx, ry, C.mantle);
            soft.ellipse(.solid, wing.x, wing.y, rx * 0.78, ry * 0.75, if (back == 0) color else paint_color.lerp(color, C.mauve, 0.4));
        }
        soft.disc(.solid, x + 8 * dx, y - 4 * s, s, rl.Color.white);
        rl.drawLineEx(.{ .x = x, .y = y - 4 * s }, .{ .x = x + 3 * s * side, .y = y - 8 * s }, 1, C.crust);
    }
    rl.drawRectangleRec(rl.Rectangle.init(x - s, y - 5 * s, 2 * s, 11 * s), C.crust);
}

// A decorative row just beyond the two rear edges. Draw before the
// playable grid so the front faces tuck behind the meadow.
fn villageLot(offset: rl.Vector2, scale: f32, i: f32, j: f32, atlas: rl.Texture, tintColor: rl.Color) rl.Vector2 {
    const pos = @import("utils.zig").isoToXY(i, j, 32, 32, offset.x, offset.y, scale);
    rl.drawTexturePro(atlas, rl.Rectangle.init(0, 0, 32, 32), rl.Rectangle.init(pos.x, pos.y, 32 * scale, 32 * scale), .{ .x = 0, .y = 0 }, 0, tintColor);
    return .{ .x = pos.x + 16 * scale, .y = pos.y + 8 * scale };
}

pub fn village(a: *const State, width: usize, offset: rl.Vector2, scale: f32, atlas: rl.Texture, tintColor: rl.Color) void {
    const s = scale / 2;
    const middle: f32 = @floatFromInt(width / 2);
    for (0..@min(a.reputation, 3)) |i| {
        const lot = villageLot(offset, scale, middle - 1 + @as(f32, @floatFromInt(i)), -1, atlas, tintColor);
        const x = lot.x - 5.5 * s;
        const y = lot.y - 10 * s;
        rl.drawRectangleRec(rl.Rectangle.init(x, y, 11 * s, 10 * s), C.peach);
        rl.drawTriangle(.{ .x = x + 5 * s, .y = y - 8 * s }, .{ .x = x - 2 * s, .y = y }, .{ .x = x + 13 * s, .y = y }, if (i % 2 == 0) C.maroon else C.mauve);
        rl.drawRectangleRec(rl.Rectangle.init(x + 4 * s, y + 3 * s, 4 * s, 7 * s), C.mantle);
    }
    if (a.studio > 0) {
        const center = villageLot(offset, scale, -1, middle, atlas, tintColor);
        const x = center.x - 11.5 * s;
        const y = center.y - (13 + @as(f32, @floatFromInt(a.studio)) * 5) * s;
        rl.drawRectangleRec(rl.Rectangle.init(x, y, 23 * s, center.y - y), C.surface1);
        rl.drawRectangleRec(rl.Rectangle.init(x + 2 * s, y + 2 * s, 19 * s, 10 * s), C.sky);
        rl.drawRectangleRec(rl.Rectangle.init(x + 5 * s, y + 4 * s, 13 * s, 6 * s), C.mantle);
        rl.drawLineEx(.{ .x = x + 11 * s, .y = y }, .{ .x = x + 11 * s, .y = y - 11 * s }, 2 * s, C.crust);
        rl.drawCircleV(.{ .x = x + 11 * s, .y = y - 11 * s }, 2 * s, C.red);
        rl.drawCircleV(.{ .x = x + 11 * s, .y = y + 7 * s }, 2 * s, C.yellow);
    }
}

/// A little traveling shop and a royal fly-by. Both stay clear of the hive roof.
pub fn visitors(a: *const State, center: rl.Vector2, scale: f32, bee: rl.Texture) void {
    if (!a.merchant() and !a.queen()) return;
    const s = scale / 2;
    const t: f32 = @floatCast(clock.time());
    const x = center.x + @sin(t * 0.85) * 9 * s;
    const y = center.y + (28 + @sin(t * 3) * 2) * s;
    if (a.queen()) {
        rl.drawTexturePro(bee, rl.Rectangle.init(0, 0, 32, 32), rl.Rectangle.init(x - 15 * s, y - 15 * s, 30 * s, 30 * s), .{ .x = 0, .y = 0 }, 0, C.yellow);
        @import("ui/icons.zig").drawCrown(x, y - 10 * s, 13 * s, C.yellow, C.maroon);
    } else {
        // Teal shell, brass clasp and two saddlebags.
        for ([_]f32{ -1, 1 }) |side| {
            rl.drawLineEx(.{ .x = x + side * 3 * s, .y = y - 5 * s }, .{ .x = x + side * 7 * s, .y = y - 12 * s }, s, C.crust);
            rl.drawCircleV(.{ .x = x + side * 7 * s, .y = y - 12 * s }, 1.5 * s, C.yellow);
            rl.drawRectangleRec(rl.Rectangle.init(x + side * 10 * s - 3 * s, y - 2 * s, 6 * s, 8 * s), C.peach);
        }
        rl.drawCircleV(.{ .x = x, .y = y }, 10 * s, C.crust);
        rl.drawCircleV(.{ .x = x, .y = y }, 8 * s, C.teal);
        rl.drawRectangleRec(rl.Rectangle.init(x - s, y - 6 * s, 2 * s, 14 * s), C.crust);
        rl.drawCircleV(.{ .x = x, .y = y - 6 * s }, 6 * s, C.crust);
        for ([_]f32{ -1, 1 }) |side| rl.drawCircleV(.{ .x = x + side * 2 * s, .y = y - 6 * s }, s, C.text);
        rl.drawCircleV(.{ .x = x, .y = y + 2 * s }, 2 * s, C.yellow);
    }
}

pub fn flurry(w: f32, h: f32, detail: usize) void {
    const t: f32 = @floatCast(clock.time());
    for (0..140 / detail) |i| {
        const n: f32 = @floatFromInt(i);
        const y = @mod(n * 127 + t * (68 + @mod(n, 37)), h + 8);
        const x = @mod(n * 263 + @sin(t * 2 + n) * 10 - t * 39, w + 8);
        soft.disc(.solid, x, y, 1 + @mod(n, 3), paint_color.fade(rl.Color.white, 0.7));
    }
}
