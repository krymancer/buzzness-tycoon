//! Round things as textured quads.
//!
//! raylib draws a circle as 36 triangles, so a night of fireflies, stars and
//! snow cost tens of thousands of vertices a frame. Here each disc is one quad
//! from one small atlas, and neighbours share a draw call whatever their kind.
const std = @import("std");
const rl = @import("raylib");

pub const Kind = enum(u2) {
    /// Solid core with a soft rim, for ground shadows.
    shadow,
    /// Linear falloff from the centre, like DrawCircleGradient.
    glow,
    /// A filled circle with a smooth edge.
    solid,
};

const size: i32 = 64;
const kinds = std.enums.values(Kind);
var atlas: ?rl.Texture = null;

fn density(kind: Kind) f32 {
    return switch (kind) {
        .shadow => 0.55,
        .glow => 0,
        .solid => 0.92,
    };
}

fn texture() ?rl.Texture {
    if (atlas) |t| return t;
    const clear = rl.Color.init(255, 255, 255, 0);
    var sheet = rl.genImageColor(size * @as(i32, @intCast(kinds.len)), size, clear);
    defer rl.unloadImage(sheet);
    for (kinds, 0..) |kind, i| {
        // White with an alpha falloff: the tint picks the colour.
        const round = rl.genImageGradientRadial(size, size, density(kind), rl.Color.white, clear);
        defer rl.unloadImage(round);
        const pixels = rl.loadImageColors(round) catch return null;
        defer rl.unloadImageColors(pixels);
        // Copy rather than blend, so the rim keeps white under its alpha.
        for (pixels, 0..) |pixel, k| {
            const x: i32 = @intCast(k % @as(usize, @intCast(size)));
            const y: i32 = @intCast(k / @as(usize, @intCast(size)));
            rl.imageDrawPixel(&sheet, @as(i32, @intCast(i)) * size + x, y, pixel);
        }
    }
    const t = rl.loadTextureFromImage(sheet) catch return null;
    rl.setTextureFilter(t, .bilinear);
    atlas = t;
    return t;
}

pub fn ellipse(kind: Kind, cx: f32, cy: f32, rx: f32, ry: f32, tint: rl.Color) void {
    const sheet = texture() orelse {
        rl.drawEllipse(@intFromFloat(cx), @intFromFloat(cy), rx, ry, tint);
        return;
    };
    const left: f32 = @floatFromInt(@as(i32, @intFromEnum(kind)) * size);
    // Half a texel inside the cell keeps filtering away from its neighbour.
    const source = rl.Rectangle.init(left + 0.5, 0.5, size - 1, size - 1);
    rl.drawTexturePro(sheet, source, rl.Rectangle.init(cx - rx, cy - ry, rx * 2, ry * 2), .{ .x = 0, .y = 0 }, 0, tint);
}

pub fn disc(kind: Kind, cx: f32, cy: f32, radius: f32, tint: rl.Color) void {
    ellipse(kind, cx, cy, radius, radius, tint);
}

pub fn deinit() void {
    if (atlas) |t| rl.unloadTexture(t);
    atlas = null;
}
