const rl = @import("raylib");
const std = @import("std");

const assets = @import("assets.zig");

const components = @import("ecs/components.zig");

pub const Flowers = components.FlowerType;

pub fn flowersToFlowerType(flower: Flowers) components.FlowerType {
    return flower;
}

pub const Textures = struct {
    bee: rl.Texture,
    rose: rl.Texture,
    dandelion: rl.Texture,
    tulip: rl.Texture,
    beehive: rl.Texture,
    wilted: rl.Texture,
    extra: [5]rl.Texture = @splat(dummy),
    const dummy: rl.Texture = .{ .id = 0, .width = 160, .height = 32, .mipmaps = 1, .format = .uncompressed_r8g8b8a8 };

    pub fn init() !@This() {
        return .{
            .rose = try loadFlower(.rose, assets.rose_png),
            .tulip = try loadFlower(.tulip, assets.tulip_png),
            .dandelion = try loadFlower(.dandelion, assets.dandelion_png),
            .bee = try assets.loadTextureFromMemory(assets.bee_png),
            .beehive = try @import("meadow_art.zig").hiveAtlas(),
            .extra = .{
                try loadFlower(.pink_tulip, assets.pink_tulip_png),
                try loadFlower(.poppy, assets.poppy_png),
                try loadFlower(.hyacinth, assets.hyacinth_png),
                try loadFlower(.red_tulip, assets.red_tulip_png),
                try loadFlower(.iris, assets.iris_png),
            },
            .wilted = try loadWilted(),
        };
    }

    // One bit per source pixel, shared by all flowers. Transparent parts
    // of a sprite must leave the ground behind it clickable.
    pub const Mask = std.StaticBitSet(160 * 32);
    pub var masks: [Flowers.count]Mask = @splat(Mask.initEmpty());

    pub fn flowerMask(colors: []const rl.Color) Mask {
        var mask = Mask.initEmpty();
        for (colors, 0..) |c, i| {
            if (c.a != 0) mask.set(i);
        }
        return mask;
    }

    pub var wiltMask = Mask.initEmpty();

    fn loadWilted() !rl.Texture {
        var atlas = @import("wilt.zig").Atlas{};
        atlas.paint();
        wiltMask = flowerMask(atlas.pixels[0 .. 160 * 32]);
        return rl.loadTextureFromImage(.{ .data = &atlas.pixels, .width = 160, .height = 64, .mipmaps = 1, .format = .uncompressed_r8g8b8a8 });
    }

    fn loadFlower(kind: Flowers, fileData: []const u8) !rl.Texture {
        const image = try assets.loadImageFromMemory(fileData);
        defer rl.unloadImage(image);
        const colors = try rl.loadImageColors(image);
        defer rl.unloadImageColors(colors);
        std.debug.assert(image.width == 160 and image.height == 32);
        masks[@intFromEnum(kind)] = flowerMask(colors);
        return rl.loadTextureFromImage(image);
    }

    pub fn deinit(self: @This()) void {
        rl.unloadTexture(self.rose);
        rl.unloadTexture(self.dandelion);
        rl.unloadTexture(self.tulip);
        rl.unloadTexture(self.bee);
        rl.unloadTexture(self.beehive);
        rl.unloadTexture(self.wilted);
        for (self.extra) |t| rl.unloadTexture(t);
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
