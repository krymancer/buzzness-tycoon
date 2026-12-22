//! Pixel art for the Meadow Guests, baked into one small atlas. Guests face
//! right and share the meadow's pixel size.
const std = @import("std");
const rl = @import("raylib");
const hex = @import("color.zig").hex;
const guests = @import("guests.zig");

const cell = 16;
const heart = guests.count;
var atlas: ?rl.Texture = null;

fn ink(ch: u8) ?u32 {
    return switch (ch) {
        'k' => 0x2b2138ff,
        'r' => 0xe8596aff,
        'R' => 0xb83c56ff,
        'g' => 0x7cc46bff,
        'G' => 0x4f9857ff,
        'b' => 0x9a6a4aff,
        'B' => 0x6d4638ff,
        't' => 0xf0cf9fff,
        'w' => 0xfbf4e8ff,
        's' => 0xd3c8d6ff,
        'S' => 0x6f6582ff,
        'o' => 0xf29a55ff,
        'O' => 0xc56a3fff,
        'p' => 0xf4a3b5ff,
        'y' => 0xffd479ff,
        'h' => 0xffb0bcff,
        else => null,
    };
}

fn rows(kind: guests.Kind) []const []const u8 {
    return switch (kind) {
        .ladybug => &.{
            "...........k..k.",
            ".....kkkkk..kk..",
            "...kkrrkrrkkkkk.",
            "..krhrrkrrrkkkkk",
            ".krhrkrkrkrrkkwk",
            ".krrrrrkrrrrkkkk",
            ".krkrrrkrrkrkkk.",
            ".kRrrkrkrrrRkk..",
            "..kRRRRkRRRkk...",
            "...kkkkkkkkk....",
            "...k...k...k....",
        },
        .snail => &.{
            "............k.k.",
            "....kkkkk...k.k.",
            "...koooook..ktk.",
            "..kooOOOook.kttk",
            ".kooOoooOookktkk",
            ".koOooOooOokttttk"[0..16],
            ".koOoOOooOoktttk",
            ".kooOooooOoktpk.",
            "..kooOOOOokttk..",
            ".kkkkoooookttk..",
            "kttttkkkkkttttk.",
            "ktttttttttttttk.",
            ".kkkkkkkkkkkkk..",
        },
        .frog => &.{
            "....kkk...kkk...",
            "...kgwgk.kgwgk..",
            "...kgkgkkkgkgk..",
            "..kggggggggggk..",
            ".kgggggggggggggk",
            ".kgpggggggggpgk.",
            ".kggkkkkkkkkggk.",
            "..kggggggggggk..",
            ".kgGkwwwwwwkGgk.",
            "kggGkwwwwwwkGggk",
            "kgggGkwwwwkGgggk",
            ".kkkkkkkkkkkkkk.",
        },
        .hedgehog => &.{
            "....k..k.k......",
            "..kkbkkbkbk.....",
            ".kbkbBbBbBbk....",
            "..kBbBbBbBbbk...",
            ".kbBbBbBbBbttk..",
            "kbBbBbBbBbttttk.",
            ".kBbBbBbBtttktk.",
            "kbBbBbBbBttttttk",
            ".kBbBbBbtttttkk.",
            ".kbBbBbttttttk..",
            "..kttttttttkk...",
            "...kkkkkkkk.....",
            "...kk...kk......",
        },
        .bunny => &.{
            "........kk.kk...",
            ".......kwpkwpk..",
            ".......kwpkwpk..",
            ".......kwpkwpk..",
            ".......kwwkwwk..",
            "......kwwwwwwwk.",
            "......kwwwwkwwwk",
            "..kkkkkwwwwwwwpk",
            ".kwwwwwwwwwpwwk.",
            "kwwwwwwwwwwwkk..",
            "kwwwwwwwwwwk....",
            "kwswwwwwswwk....",
            ".kswwwkkswwk....",
            "..kkkk..kkk.....",
        },
        .robin => &.{
            "........kkkk....",
            ".......kSSSSk...",
            "......kSSSkSSk..",
            "......kSSrrrkoo.",
            "..kkkkSSrrrrkk..",
            ".kSSSSSrrrrrrk..",
            "kSSkSSSrrrrrrk..",
            "kkkSkSSSrrrrk...",
            "...kSkkkwwwwk...",
            "....kSSSwwkk....",
            ".....kkkkk......",
            "......O..O......",
            "......OO.OO.....",
        },
        .mole => &.{
            ".....kkkkkk.....",
            "...kkSSSSSSkk...",
            "..kSSSSSSSSSSk..",
            ".kSSSkSSSSkSSSk.",
            ".kSSSSSppSSSSSk.",
            ".kSSSSkppkSSSSk.",
            ".kSSSSSkkSSSSSk.",
            "kkppkSSwwSSkppkk",
            "kpppkSSSSSSkpppk",
            "bkkkbbBbbBbbkkkb",
            "bBbbBbbbbbbBbbBb",
            ".bbbbBbbbbBbbbb.",
        },
        .fox => &.{
            ".........k...k..",
            "........kok.kok.",
            "........kookook.",
            ".kk.....koooooook"[0..16],
            "kwwk....kookooko",
            "kwwok...kwooooowk"[0..16],
            "koook...kwwwkwwk",
            "kooook.kkkwwwkk.",
            ".koookkoooookk..",
            ".kOoooooooowk...",
            "..kOoooooowwk...",
            "...kkoOookook...",
            "....kBk..kBk....",
            "....kk...kk.....",
        },
    };
}

const heartRows = [_][]const u8{ ".kk.kk.", "krrkrrk", "krhrrrk", "krrrrrk", ".krrrk.", "..krk..", "...k..." };

fn stamp(image: *rl.Image, left: i32, art: []const []const u8) void {
    const top = cell - @as(i32, @intCast(art.len));
    for (art, 0..) |row, y| for (row, 0..) |ch, x| {
        if (ink(ch)) |rgba| rl.imageDrawPixel(image, left + @as(i32, @intCast(x)), top + @as(i32, @intCast(y)), hex(rgba));
    };
}

fn texture() ?rl.Texture {
    if (atlas) |t| return t;
    var image = rl.genImageColor(cell * (guests.count + 1), cell, rl.Color.blank);
    defer rl.unloadImage(image);
    for (guests.kinds, 0..) |kind, i| stamp(&image, @intCast(i * cell), rows(kind));
    stamp(&image, heart * cell, &heartRows);
    atlas = rl.loadTextureFromImage(image) catch return null;
    return atlas;
}

/// Stand a guest on (cx, base). `pixel` is the size of one art pixel.
pub fn draw(kind: guests.Kind, cx: f32, base: f32, pixel: f32, faceLeft: bool, tint: rl.Color) void {
    const t = texture() orelse return;
    const size = cell * pixel;
    const source = rl.Rectangle.init(@floatFromInt(@intFromEnum(kind) * @as(usize, cell)), 0, if (faceLeft) -cell else cell, cell);
    rl.drawTexturePro(t, source, rl.Rectangle.init(cx - size / 2, base - size, size, size), .{ .x = 0, .y = 0 }, 0, tint);
}

/// A 7x7 heart with its top left corner at (x, y).
pub fn drawHeart(x: f32, y: f32, pixel: f32, tint: rl.Color) void {
    const t = texture() orelse return;
    rl.drawTexturePro(t, rl.Rectangle.init(heart * cell, cell - 7, 7, 7), rl.Rectangle.init(x, y, 7 * pixel, 7 * pixel), .{ .x = 0, .y = 0 }, 0, tint);
}

pub fn deinit() void {
    if (atlas) |t| rl.unloadTexture(t);
    atlas = null;
}

test "guest sprites fit their cell and only use known inks" {
    for (guests.kinds) |kind| {
        const art = rows(kind);
        try std.testing.expect(art.len <= cell);
        for (art) |row| {
            try std.testing.expect(row.len <= cell);
            for (row) |ch| try std.testing.expect(ch == '.' or ink(ch) != null);
        }
    }
}
