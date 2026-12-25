const rl = @import("raylib");
const std = @import("std");

const assets = @import("assets.zig");

const components = @import("ecs/components.zig");

pub const Flowers = components.FlowerType;

pub fn flowersToFlowerType(flower: Flowers) components.FlowerType {
    return flower;
}

// The meadow texture has a 64 px band per flower type: the 32 px sheet with 16 px
// of margin above and below.
const sheet_width = 160;
const sheet_height = 32;
const margin = sheet_height / 2;
const band_height = sheet_height + 2 * margin;

/// Copy a sheet into its band. The margins continue it the way a repeating
/// texture does, so rounding at a sprite's edge can't pick up the next flower.
fn placeSheet(atlas: []rl.Color, flower: Flowers, sheet: []const rl.Color) void {
    const size = sheet_width * sheet_height;
    const edge = sheet_width * margin;
    const band = atlas[@as(usize, @intFromEnum(flower)) * band_height * sheet_width ..][0 .. size + 2 * edge];
    @memcpy(band[0..edge], sheet[size - edge .. size]);
    @memcpy(band[edge..][0..size], sheet[0..size]);
    @memcpy(band[edge + size ..], sheet[0..edge]);
}

test "every flower's band repeats its own sheet, margins included" {
    var atlas: [sheet_width * band_height * Flowers.count]rl.Color = undefined;
    // Name every pixel after its flower, row and column.
    for (std.enums.values(Flowers)) |flower| {
        var sheet: [sheet_width * sheet_height]rl.Color = undefined;
        for (&sheet, 0..) |*c, i| c.* = rl.Color.init(@intFromEnum(flower), @intCast(i / sheet_width), @intCast(i % sheet_width), 255);
        placeSheet(&atlas, flower, &sheet);
    }
    for (std.enums.values(Flowers)) |flower| {
        const top = @as(usize, @intFromFloat(Textures.meadowRow(flower))) - margin;
        for (atlas[top * sheet_width ..][0 .. band_height * sheet_width], 0..) |c, i| {
            const y = (i / sheet_width + sheet_height - margin) % sheet_height;
            try std.testing.expectEqual(rl.Color.init(@intFromEnum(flower), @intCast(y), @intCast(i % sheet_width), 255), c);
        }
    }
}

pub const Textures = struct {
    /// Every living flower sheet in one texture, for the meadow. Neighbours
    /// rarely share a type, so separate textures cost a draw call per flower.
    meadow: rl.Texture = dummy,
    bee: rl.Texture,
    rose: rl.Texture,
    dandelion: rl.Texture,
    tulip: rl.Texture,
    beehive: rl.Texture,
    /// Grayscale copies of the flower sheets for rotten flowers. Baked once
    /// at load so withered flowers draw as plain textured quads: the old
    /// per-flower grayscale shader forced a render-batch flush for every
    /// rotten flower on screen.
    roseGray: rl.Texture,
    dandelionGray: rl.Texture,
    tulipGray: rl.Texture,
    extra: [5]rl.Texture = @splat(dummy),
    extraGray: [5]rl.Texture = @splat(dummy),
    const dummy: rl.Texture = .{ .id = 0, .width = 160, .height = 32, .mipmaps = 1, .format = .uncompressed_r8g8b8a8 };

    fn loadMeadow() !rl.Texture {
        const atlas = rl.genImageColor(sheet_width, band_height * Flowers.count, rl.Color.blank);
        defer rl.unloadImage(atlas);
        const pixels: [*]rl.Color = @ptrCast(@alignCast(atlas.data));
        // Sheets are found by enum name, so a flower without one doesn't compile.
        inline for (comptime std.enums.values(Flowers)) |flower| {
            const image = try assets.loadImageFromMemory(@field(assets, @tagName(flower) ++ "_png"));
            defer rl.unloadImage(image);
            if (image.width != sheet_width or image.height != sheet_height) return error.UnexpectedSheetSize;
            const colors = try rl.loadImageColors(image);
            defer rl.unloadImageColors(colors);
            placeSheet(pixels[0 .. sheet_width * band_height * Flowers.count], flower, colors);
        }
        return rl.loadTextureFromImage(atlas);
    }

    /// Top of a flower's frames in `meadow`.
    pub fn meadowRow(flower: Flowers) f32 {
        return @floatFromInt(@as(u32, @intFromEnum(flower)) * band_height + margin);
    }

    pub fn init() !@This() {
        return .{
            .rose = try assets.loadTextureFromMemory(assets.rose_png),
            .tulip = try assets.loadTextureFromMemory(assets.tulip_png),
            .dandelion = try assets.loadTextureFromMemory(assets.dandelion_png),
            .bee = try assets.loadTextureFromMemory(assets.bee_png),
            .meadow = try loadMeadow(),
            .beehive = try @import("meadow_art.zig").hiveAtlas(),
            .roseGray = try loadGrayscale(assets.rose_png),
            .tulipGray = try loadGrayscale(assets.tulip_png),
            .extra = .{ try assets.loadTextureFromMemory(assets.pink_tulip_png), try assets.loadTextureFromMemory(assets.poppy_png), try assets.loadTextureFromMemory(assets.hyacinth_png), try assets.loadTextureFromMemory(assets.red_tulip_png), try assets.loadTextureFromMemory(assets.iris_png) },
            .extraGray = .{ try loadGrayscale(assets.pink_tulip_png), try loadGrayscale(assets.poppy_png), try loadGrayscale(assets.hyacinth_png), try loadGrayscale(assets.red_tulip_png), try loadGrayscale(assets.iris_png) },
            .dandelionGray = try loadGrayscale(assets.dandelion_png),
        };
    }

    fn loadGrayscale(fileData: []const u8) !rl.Texture {
        var image = try assets.loadImageFromMemory(fileData);
        defer rl.unloadImage(image);
        // Not rl.imageColorGrayscale: that converts the image to a single
        // grey channel and drops the alpha, so withered flowers drew on
        // black squares. Desaturate each pixel and keep its alpha instead.
        const colors = try rl.loadImageColors(image);
        defer rl.unloadImageColors(colors);
        const width: usize = @intCast(image.width);
        for (colors, 0..) |c, i| {
            const lum: u32 = (@as(u32, c.r) * 299 + @as(u32, c.g) * 587 + @as(u32, c.b) * 114) / 1000;
            const g: u8 = @intCast(lum);
            rl.imageDrawPixel(&image, @intCast(i % width), @intCast(i / width), rl.Color.init(g, g, g, c.a));
        }
        return rl.loadTextureFromImage(image);
    }

    pub fn deinit(self: @This()) void {
        rl.unloadTexture(self.meadow);
        rl.unloadTexture(self.rose);
        rl.unloadTexture(self.dandelion);
        rl.unloadTexture(self.tulip);
        rl.unloadTexture(self.bee);
        rl.unloadTexture(self.beehive);
        rl.unloadTexture(self.roseGray);
        rl.unloadTexture(self.dandelionGray);
        rl.unloadTexture(self.tulipGray);
        for (self.extra) |t| rl.unloadTexture(t);
        for (self.extraGray) |t| rl.unloadTexture(t);
    }

    /// Withered look-up for a flower type (same sheet layout as the colour one).
    pub fn grayFor(self: @This(), flower: components.FlowerType) rl.Texture {
        return switch (flower) {
            .rose => self.roseGray,
            .tulip => self.tulipGray,
            else => self.extraGray[@intFromEnum(flower) - 3],
            .dandelion => self.dandelionGray,
        };
    }

    pub fn getFlowerTexture(self: @This(), flower: Flowers) rl.Texture {
        return switch (flower) {
            .rose => self.rose,
            .tulip => self.tulip,
            else => self.extra[@intFromEnum(flower) - 3],
            .dandelion => self.dandelion,
        };
    }
};
