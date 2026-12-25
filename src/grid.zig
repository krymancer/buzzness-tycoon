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
    /// The whole meadow at one texel per art pixel. Tiles only change when
    /// the grid grows, so a frame draws one quad instead of one per tile.
    baked: ?rl.RenderTexture2D = null,
    bakedWidth: usize = 0,
    bakedHeight: usize = 0,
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

    const TILE_SIZE: f32 = 32;
    const MIN_SCALE: f32 = 0.5;
    const MAX_SCALE: f32 = 6.0;

    pub fn init(width: usize, height: usize, viewportWidth: f32, viewportHeight: f32) !@This() {
        var grid: @This() = .{
            .width = width,
            .height = height,

            .offset = rl.Vector2.init(0, 0),

            .tileTexture = try art.grassAtlas(),
            .tileWidth = TILE_SIZE,
            .tileHeight = TILE_SIZE,
            .scale = 1.0,
            .baseScale = 1.0,
            .minScale = MIN_SCALE,
            .maxScale = MAX_SCALE,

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
        return fitScaleFor(self.width, self.height, self.viewportWidth, self.viewportHeight);
    }

    fn fitScaleFor(width: usize, height: usize, viewportWidth: f32, viewportHeight: f32) f32 {
        const tiles: f32 = @floatFromInt(width + height);
        // Extents of the iso diamond at scale 1 (see calculateCenteredGridOffset).
        const gridW = tiles / 2.0 * TILE_SIZE;
        const gridH = (tiles - 2.0) / 4.0 * TILE_SIZE + TILE_SIZE;
        const fit = @min(viewportWidth * 0.92 / gridW, viewportHeight * 0.92 / gridH);
        return std.math.clamp(fit * 1.2, MIN_SCALE, MAX_SCALE);
    }

    /// The starting view's scale on a 1920x1080 screen (1280x720 in logical
    /// pixels, see ui_scale.zig). Bee distances and speeds are tuned at this
    /// scale, so neither the zoom nor the window size changes what bees earn.
    pub fn referenceScale(width: usize, height: usize) f32 {
        return fitScaleFor(width, height, 1280, 720);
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
        if (self.baked) |target| rl.unloadRenderTexture(target);
        rl.unloadTexture(self.tileTexture);
    }

    /// Repaint the baked meadow after the grid changes size. Call outside any
    /// camera: a render target replaces the current projection.
    pub fn bake(self: *@This()) void {
        if (self.baked != null and self.bakedWidth == self.width and self.bakedHeight == self.height) return;
        if (self.baked) |old| rl.unloadRenderTexture(old);
        self.baked = null;
        const size = bakedSize(self.width, self.height);
        const target = rl.loadRenderTexture(size.w, size.h) catch return; // Falls back to tiles.
        rl.setTextureFilter(target.texture, .point);
        rl.beginTextureMode(target);
        rl.clearBackground(rl.Color.blank);
        const left: f32 = @floatFromInt(self.height * 16);
        for (0..self.width) |i| for (0..self.height) |j| {
            const pos = utils.isoToXY(@floatFromInt(i), @floatFromInt(j), 32, 32, left, 0, 1);
            self.drawTile(i, j, pos, 1, rl.Color.white);
        };
        rl.endTextureMode();
        self.baked = target;
        self.bakedWidth = self.width;
        self.bakedHeight = self.height;
    }

    fn bakedSize(width: usize, height: usize) struct { w: i32, h: i32 } {
        const n: i32 = @intCast(width + height);
        return .{ .w = n * 16, .h = (n - 2) * 8 + 32 };
    }

    fn drawTile(self: *const @This(), i: usize, j: usize, pos: rl.Vector2, scale: f32, tint: rl.Color) void {
        const src = rl.Rectangle.init(@floatFromInt(32 * art.tileIndex(i, j)), 0, 32, 32);
        rl.drawTexturePro(self.tileTexture, src, rl.Rectangle.init(pos.x, pos.y, 32 * scale, 32 * scale), rl.Vector2.init(0, 0), 0, tint);
    }

    fn tilePosition(self: *const @This(), i: usize, j: usize) rl.Vector2 {
        return utils.isoToXY(@floatFromInt(i), @floatFromInt(j), self.tileWidth, self.tileHeight, self.offset.x, self.offset.y, self.scale);
    }

    pub fn draw(self: @This(), tint: rl.Color) void {
        if (self.baked != null and self.bakedWidth == self.width and self.bakedHeight == self.height) {
            const sheet = self.baked.?.texture;
            const w: f32 = @floatFromInt(sheet.width);
            const h: f32 = @floatFromInt(sheet.height);
            const x = self.tilePosition(0, self.height - 1).x;
            const y = self.tilePosition(0, 0).y;
            // Render targets are stored bottom up.
            rl.drawTexturePro(sheet, rl.Rectangle.init(0, 0, w, -h), rl.Rectangle.init(x, y, w * self.scale, h * self.scale), rl.Vector2.init(0, 0), 0, tint);
        } else self.drawTiles(tint);

        // Hover: a warm light on the top face. Tinting the whole sprite would
        // paint its sides over the baked neighbours and look like a raised block.
        if (self.debug) if (self.getHoveredTile()) |tile| {
            self.tintTop(self.tilePosition(@intCast(tile.x), @intCast(tile.y)), rl.Color.init(255, 236, 150, 105));
        };
    }

    /// Colour the diamond on top of the tile at `pos`, leaving its sides alone.
    pub fn tintTop(self: *const @This(), pos: rl.Vector2, color: rl.Color) void {
        const w = 32 * self.scale;
        const top = rl.Vector2.init(pos.x + w / 2, pos.y);
        const left = rl.Vector2.init(pos.x, pos.y + w / 4);
        const bottom = rl.Vector2.init(pos.x + w / 2, pos.y + w / 2);
        const right = rl.Vector2.init(pos.x + w, pos.y + w / 4);
        rl.drawTriangle(top, left, bottom, color);
        rl.drawTriangle(top, bottom, right, color);
        rl.drawLineEx(top, left, 1.5, color);
        rl.drawLineEx(left, bottom, 1.5, color);
        rl.drawLineEx(bottom, right, 1.5, color);
        rl.drawLineEx(right, top, 1.5, color);
    }

    fn drawTiles(self: *const @This(), tint: rl.Color) void {
        const screenWidth: f32 = ui_scale.width();
        const screenHeight: f32 = ui_scale.height();
        const margin: f32 = 64 * self.scale;
        for (0..self.width) |i| for (0..self.height) |j| {
            const pos = self.tilePosition(i, j);
            if (pos.x < -margin or pos.x > screenWidth + margin or pos.y < -margin or pos.y > screenHeight + margin) continue;
            self.drawTile(i, j, pos, self.scale, tint);
        };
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

test "baked terrain covers every tile and fits common texture limits" {
    for ([_]usize{ 17, 41, MAX_WIDTH }) |n| {
        const size = Grid.bakedSize(n, n);
        const left: f32 = @floatFromInt(n * 16);
        for ([_]usize{ 0, n - 1 }) |i| for ([_]usize{ 0, n - 1 }) |j| {
            const pos = utils.isoToXY(@floatFromInt(i), @floatFromInt(j), 32, 32, left, 0, 1);
            try std.testing.expect(pos.x >= 0 and pos.y >= 0);
            try std.testing.expect(pos.x + 32 <= @as(f32, @floatFromInt(size.w)));
            try std.testing.expect(pos.y + 32 <= @as(f32, @floatFromInt(size.h)));
        };
        try std.testing.expect(size.w <= 4096 and size.h <= 4096);
    }
}
