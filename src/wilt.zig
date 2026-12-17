//! A brown, hooked stem reads as spent even with the meadow tinted at dusk.
//! The bottom half of the same atlas carries the selection outline.
const std = @import("std");
const rl = @import("raylib");
const Flower = @import("ecs/components.zig").FlowerType;

pub fn frame(kind: Flower) usize {
    return switch (kind) {
        .rose, .poppy => 0,
        .tulip, .pink_tulip, .red_tulip => 1,
        .dandelion => 2,
        .hyacinth => 3,
        .iris => 4,
    };
}

const stem = [_][]const u8{
    "...........#####.....",
    "..........#hhhha#....",
    ".........#ha###oa#...",
    ".........#ao#..#o#...",
    ".........#ao#...#....",
    ".........#ao#........",
    ".........#oo#........",
    "....###..#oo#........",
    "..##hha###ao#........",
    ".#aaoohaa#ao#........",
    ".#o###ohaao#.........",
    ".##...##aoo#..###....",
    "........#ao###aha#...",
    "........#ao#ahaaoo#..",
    "........#aoah#####o#.",
    "........#oo##.....##.",
    "........#ao#.........",
    "........#ao#.........",
    ".......#hao#.........",
    ".......#oo##.........",
};
const heads = [_][]const []const u8{
    &.{ "..####..", ".#haaa#.", "#haaaoo#", "#aaoodo#", "#aododo#", ".#od#o#.", ".###.##." },
    &.{ "..###...", ".#aha#..", "#hhaao#.", "#haoaao#", "#aodoao#", "#o#d#oo#", ".#.#.##." },
    &.{ "...##...", ".##aa##.", "#hhahha#", "#aaaooa#", ".#oooo#.", "..#dd#..", "...##..." },
    &.{ "..###...", ".#aha#..", "#haaoo#.", ".#ooo#..", "#haaoo#.", ".#aodo#.", "..#ao#..", "...##..." },
    &.{ "..####..", ".#ahao#.", "#haoaho#", "#aoooao#", "#o#aa#o#", ".#hah##.", "..#ao#..", "...##..." },
};

pub const Atlas = struct {
    pixels: [160 * 64]rl.Color = @splat(rl.Color.blank),

    fn stamp(self: *Atlas, x: usize, y: usize, rows: []const []const u8) void {
        for (rows, 0..) |row, j| for (row, 0..) |ch, i| {
            self.pixels[(j + y) * 160 + x + i] = switch (ch) {
                '#' => rl.Color.init(82, 52, 57, 255),
                'd' => rl.Color.init(103, 51, 39, 255),
                'o' => rl.Color.init(145, 80, 51, 255),
                'a' => rl.Color.init(192, 121, 68, 255),
                'h' => rl.Color.init(245, 178, 100, 255),
                else => continue,
            };
        };
    }

    pub fn paint(self: *Atlas) void {
        for (heads, 0..) |head, i| {
            self.stamp(32 * i + 6, 11, &stem);
            self.stamp(32 * i + 18, 15, head);
            if (i == 1 or i == 3) {
                for (0..32) |y| {
                    const left = y * 160 + i * 32;
                    std.mem.reverse(rl.Color, self.pixels[left..][0..32]);
                }
            }
        }
        const half = 32 * 160;
        const outline = rl.Color.init(255, 235, 154, 255);
        for (self.pixels[0..half], 0..) |col, i| {
            if (col.a == 0) continue;
            for ([_]usize{ i - 160, i - 1, i + 1, i + 160 }) |k| {
                self.pixels[half + k] = outline;
            }
        }
        for (self.pixels[0..half], 0..) |col, i| {
            if (col.a != 0) self.pixels[half + i] = col;
        }
    }
};

test "all wilted flower families have clear margins, a rooted stem and a traceable head" {
    var atlas = Atlas{};
    atlas.paint();
    for (0..Flower.count) |k| {
        const x = frame(@enumFromInt(k)) * 32;
        try std.testing.expect(atlas.pixels[30 * 160 + x + 15].a > 0);
        try std.testing.expect(atlas.pixels[17 * 160 + x + 21].a > 0 or atlas.pixels[17 * 160 + x + 10].a > 0);
        for (0..64) |y| {
            try std.testing.expect(atlas.pixels[y * 160 + x].a == 0);
            try std.testing.expect(atlas.pixels[y * 160 + x + 31].a == 0);
        }
    }
}
