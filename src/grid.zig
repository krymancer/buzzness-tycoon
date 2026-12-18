const rl = @import("raylib");
const std = @import("std");
const utils = @import("utils.zig");
const art = @import("meadow_art.zig");
const ui_scale = @import("ui_scale.zig");
const input = @import("input.zig");

/// Largest meadow side the game accepts (save guard and the size of the
/// per-cell scratch tables in the bee and render systems).
pub const MAX_WIDTH: usize = 127;

pub const Tile = struct { x: i32, y: i32 };

pub const Grid = struct {
    width: usize,
    height: usize,

    tileTexture: rl.Texture,
    tileWidth: f32,
    tileHeight: f32,

    offset: rl.Vector2,

    scale: f32,
    baseScale: f32,
    minScale: f32,
    maxScale: f32,

    viewportWidth: f32,
    viewportHeight: f32,

    debug: bool,
    pub fn init(width: usize, height: usize, viewportWidth: f32, viewportHeight: f32) !@This() {
        var grid: @This() = .{
            .width = width,
            .height = height,

            .offset = rl.Vector2.init(0, 0),

            .tileTexture = try art.grassAtlas(),
            .tileWidth = 32,
            .tileHeight = 32,
            .scale = 1.0,
            .baseScale = 1.0,
            .minScale = 0.5,
            .maxScale = 6.0,

            .viewportWidth = viewportWidth,
            .viewportHeight = viewportHeight,

            .debug = true,
        };
        grid.fitToViewport();
        return grid;
    }

    /// Scale for the starting view: the whole-grid fit, pushed 20% closer so
    /// the meadow feels near without hiding much of it. Clamped to zoom limits.
    fn fitScale(self: *const @This()) f32 {
        const tiles: f32 = @floatFromInt(self.width + self.height);
        // Extents of the iso diamond at scale 1 (see calculateCenteredGridOffset).
        const gridW = tiles / 2.0 * self.tileWidth;
        const gridH = (tiles - 2.0) / 4.0 * self.tileHeight + self.tileHeight;
        const fit = @min(self.viewportWidth * 0.92 / gridW, self.viewportHeight * 0.92 / gridH);
        return std.math.clamp(fit * 1.2, self.minScale, self.maxScale);
    }

    /// Zoom so the whole meadow is visible and centered. Used at startup, on
    /// load, and after prestige — not during play, so it never yanks the
    /// camera away from the player.
    pub fn fitToViewport(self: *@This()) void {
        self.scale = self.fitScale();
        self.baseScale = self.scale;
        self.updateOffset();
    }

    pub fn zoom(self: *@This(), zoomDelta: f32) void {
        const newScale = self.scale + zoomDelta;
        self.scale = @max(self.minScale, @min(self.maxScale, newScale));
        self.updateOffset();
    }

    pub fn updateOffset(self: *@This()) void {
        self.offset = self.centeredOffset();
    }

    pub fn isPanned(self: *const @This()) bool {
        const center = self.centeredOffset();
        return @abs(center.x - self.offset.x) > 4 or @abs(center.y - self.offset.y) > 4;
    }

    fn centeredOffset(self: *const @This()) rl.Vector2 {
        return utils.calculateCenteredGridOffset(self.width, self.height, self.tileWidth, self.tileHeight, self.scale, self.viewportWidth, self.viewportHeight);
    }

    pub fn updateViewport(self: *@This(), viewportWidth: f32, viewportHeight: f32) void {
        self.viewportWidth = viewportWidth;
        self.viewportHeight = viewportHeight;
        self.updateOffset();
    }

    pub fn getRandomPositionInBounds(self: @This()) rl.Vector2 {
        const randomI = rl.getRandomValue(0, @as(i32, @intCast(self.width - 1)));
        const randomJ = rl.getRandomValue(0, @as(i32, @intCast(self.height - 1)));

        const worldPos = utils.isoToXY(@as(f32, @floatFromInt(randomI)), @as(f32, @floatFromInt(randomJ)), self.tileWidth, self.tileHeight, self.offset.x, self.offset.y, self.scale);

        const tileWidth = self.tileWidth * self.scale;
        const tileHeight = self.tileHeight * self.scale;

        const offsetX = @as(f32, @floatFromInt(rl.getRandomValue(0, @as(i32, @intFromFloat(tileWidth)))));
        const offsetY = @as(f32, @floatFromInt(rl.getRandomValue(0, @as(i32, @intFromFloat(tileHeight)))));

        return rl.Vector2.init(worldPos.x + offsetX, worldPos.y + offsetY);
    }

    pub fn deinit(self: @This()) void {
        rl.unloadTexture(self.tileTexture);
    }

    pub fn draw(self: @This(), tint: rl.Color) void {
        const screenWidth: f32 = ui_scale.width();
        const screenHeight: f32 = ui_scale.height();
        const margin: f32 = 64 * self.scale;

        const hovered = if (self.debug) self.getHoveredTile() else null;

        for (0..self.width) |i| {
            for (0..self.height) |j| {
                const x: f32 = @floatFromInt(i);
                const y: f32 = @floatFromInt(j);
                const position = utils.isoToXY(x, y, self.tileWidth, self.tileHeight, self.offset.x, self.offset.y, self.scale);

                if (position.x < -margin or position.x > screenWidth + margin or
                    position.y < -margin or position.y > screenHeight + margin)
                {
                    continue;
                }

                const isHovered = if (hovered) |h| (h.x == @as(i32, @intCast(i)) and h.y == @as(i32, @intCast(j))) else false;
                const src = rl.Rectangle.init(@floatFromInt(32 * art.tileIndex(i, j)), 0, 32, 32);
                const dst = rl.Rectangle.init(position.x, position.y, 32 * self.scale, 32 * self.scale);
                rl.drawTexturePro(self.tileTexture, src, dst, rl.Vector2.init(0, 0), 0, tint);
                // Hover: a soft warm glow over the exact tile shape (a second
                // translucent pass), instead of harshly recolouring the cube.
                if (isHovered) {
                    rl.drawTexturePro(self.tileTexture, src, dst, rl.Vector2.init(0, 0), 0, rl.Color.init(255, 236, 150, 120));
                }
            }
        }
    }

    pub fn isMouseHovering(self: @This(), x: f32, y: f32) bool {
        const mousePosition = input.pointerPos();
        return utils.isPointInIsometricTile(mousePosition.x, mousePosition.y, x, y, self.tileWidth, self.tileHeight, self.offset.x, self.offset.y, self.scale);
    }

    /// Returns the grid coordinates of the tile the mouse is currently hovering over, or null if off-grid.
    /// Uses the inverse isometric transform — O(1) regardless of grid size.
    ///
    /// `floor(xyToIso(mouse))` maps every screen point to exactly one tile
    /// cell (the diamonds tile the plane with no gaps), so it's both the
    /// necessary and sufficient test — see the regression test in utils.zig
    /// that pins the transform to the drawn diamonds.
    pub fn getHoveredTile(self: @This()) ?Tile {
        const mouse = input.pointerPos();
        const iso = utils.xyToIso(mouse.x, mouse.y, self.tileWidth, self.tileHeight, self.offset.x, self.offset.y, self.scale);
        const gi: i32 = @intFromFloat(@floor(iso.x));
        const gj: i32 = @intFromFloat(@floor(iso.y));
        if (gi < 0 or gj < 0 or gi >= @as(i32, @intCast(self.width)) or gj >= @as(i32, @intCast(self.height))) return null;
        return .{ .x = gi, .y = gj };
    }
};

test "recentering after Find restores the meadow at the current zoom" {
    var grid = std.mem.zeroes(Grid);
    grid.width = 17;
    grid.height = 17;
    grid.viewportWidth = 1280;
    grid.viewportHeight = 800;
    grid.tileWidth = 32;
    grid.tileHeight = 32;
    grid.scale = 1.8;
    grid.updateOffset();
    const center = grid.offset;
    try std.testing.expect(!grid.isPanned());
    grid.offset.x += 190;
    grid.offset.y -= 110;
    try std.testing.expect(grid.isPanned());
    grid.updateOffset();
    try std.testing.expectEqual(center, grid.offset);
    try std.testing.expectEqual(@as(f32, 1.8), grid.scale);
}
