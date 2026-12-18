//! Spent blooms keep the living flowers' two-pixel grid. A bent stem and a
//! faded petal or two distinguish them even when the sky tints the garden.
const std = @import("std");
const rl = @import("raylib");
const Flower = @import("ecs/components.zig").FlowerType;

pub const width = 32 * Flower.count;
pub const bark = rl.Color.init(133, 111, 101, 255);
pub const straw = rl.Color.init(199, 177, 147, 255);

pub fn frame(kind: Flower) usize {
    return @intFromEnum(kind);
}

const Bloom = struct {
    petal: rl.Color,
    rows: []const *const [12]u8,
};

fn design(kind: Flower) Bloom {
    return switch (kind) {
        .rose => .{ .petal = rl.Color.init(187, 163, 136, 255), .rows = &.{
            ".....bb.....",
            "....b..b....",
            "....s..hpp..",
            "....s.pppbb.",
            "..l.b..bbs..",
            ".lbsb...s...",
            ".s..s.ll....",
            "....sbl.b...",
            "....sb......",
            ".....s......",
        } },
        .tulip => .{ .petal = rl.Color.init(149, 149, 158, 255), .rows = &.{
            "....bb......",
            "...b..b.....",
            "..hp..s.....",
            ".ppb..s.bb..",
            ".pb...sb..b.",
            "..s...s..hpb",
            "...l..s..pp.",
            "..bls.b..b..",
            "..s..sb.l...",
            ".....sbl.b..",
            ".....s......",
            ".....s......",
        } },
        .dandelion => .{ .petal = rl.Color.init(180, 170, 155, 255), .rows = &.{
            "........h...",
            "....bbb...p.",
            "...b...bh...",
            "...s..hppp..",
            "...s..pppb..",
            "...b...bb...",
            "....s.......",
            "....b..lbl..",
            "..ll.sbs..b.",
            ".b..bs......",
            ".....s......",
        } },
        .pink_tulip => .{ .petal = rl.Color.init(178, 137, 137, 255), .rows = &.{
            "....bbb.....",
            "...b...b....",
            "..hpb..s....",
            ".pppb..s....",
            ".pb.b..b....",
            ".b....s.....",
            "......s.ll..",
            "..ll..sbs.b.",
            ".b..lbbs....",
            ".....s......",
            ".....s......",
        } },
        .poppy => .{ .petal = rl.Color.init(187, 145, 119, 255), .rows = &.{
            ".......bb...",
            "......b..b..",
            ".....s..hpp.",
            ".....s.ppsb.",
            "...bbbl.b.b.",
            "..b..s......",
            ".hpb.s......",
            ".pb..b..l...",
            ".....bll.b..",
            ".....s...s..",
            ".....s......",
        } },
        .hyacinth => .{ .petal = rl.Color.init(157, 133, 151, 255), .rows = &.{
            "....bb......",
            "...hb.b.....",
            "..pp..s.....",
            ".hpb..s.....",
            "..bp..s.....",
            ".ppb..s.....",
            "..b...b..l..",
            "......b.l.b.",
            "..lb..sl..s.",
            ".b..l.sb....",
            "....bsb.....",
            ".....s......",
            ".....s......",
        } },
        .red_tulip => .{ .petal = rl.Color.init(163, 115, 114, 255), .rows = &.{
            ".....bbb....",
            "....b...b...",
            "....s..hpp..",
            "....s.ppbpp.",
            "....s.pbsb..",
            ".ll.b..b....",
            ".b.ls.......",
            "...bs..lb...",
            ".....bl..s..",
            ".....s......",
            ".....s......",
        } },
        .iris => .{ .petal = rl.Color.init(133, 151, 141, 255), .rows = &.{
            ".......b....",
            "......b.b...",
            "...bb.s.hpp.",
            "..b..bs.pb.p",
            ".hpp..s..b..",
            "pp.b..s.....",
            ".b....b.....",
            "......b.ll..",
            "...ll.sbl.b.",
            "..b..ls...s.",
            ".....s......",
            ".....s......",
        } },
    };
}

pub const Atlas = struct {
    pixels: [width * 64]rl.Color = @splat(rl.Color.blank),

    pub fn paint(self: *Atlas) void {
        for (0..Flower.count) |i| {
            const bloom = design(@enumFromInt(i));
            for (bloom.rows, 0..) |row, y| for (row, 0..) |ch, x| {
                const color = switch (ch) {
                    '.' => continue,
                    's' => rl.Color.init(97, 85, 91, 255),
                    'b' => bark,
                    'h' => straw,
                    'l' => rl.Color.init(144, 133, 105, 255),
                    'p' => bloom.petal,
                    else => unreachable,
                };
                const top = 31 - 2 * (bloom.rows.len - y);
                const k = top * width + i * 32 + 4 + x * 2;
                @memset(self.pixels[k..][0..2], color);
                @memset(self.pixels[k + width ..][0..2], color);
            };
        }

        // Reserve the lower strip for the one-pixel selection outline.
        const half = 32 * width;
        const outline = rl.Color.init(255, 235, 154, 255);
        for (self.pixels[0..half], 0..) |col, i| {
            if (col.a == 0) continue;
            self.pixels[half + i] = col;
            for ([_]usize{ i - width, i - 1, i + 1, i + width }) |k| {
                if (self.pixels[k].a == 0) self.pixels[half + k] = outline;
            }
        }
    }
};

test "each spent flower has a distinct silhouette, rooted stem and clear margins" {
    var atlas = Atlas{};
    atlas.paint();
    var shapes: [Flower.count]std.StaticBitSet(1024) = @splat(.initEmpty());
    for (0..Flower.count) |k| {
        const x = frame(@enumFromInt(k)) * 32;
        try std.testing.expect(atlas.pixels[30 * width + x + 15].a > 0);
        for (0..32) |y| {
            for (0..32) |j| {
                const idx = y * width + x + j;
                if (atlas.pixels[idx].a != 0) {
                    try std.testing.expect(y > 0 and y < 31);
                    shapes[k].set(y * 32 + j);
                    try std.testing.expectEqual(atlas.pixels[idx], atlas.pixels[32 * width + idx]);
                }
                if (j == 0 or j == 31) try std.testing.expect(atlas.pixels[idx + 32 * width].a == 0);
            }
        }
        for (shapes[0..k]) |other| try std.testing.expect(!other.eql(shapes[k]));
    }
}
