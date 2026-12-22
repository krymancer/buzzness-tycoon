const wilt = @import("wilt.zig");
const paint_color = @import("color.zig");
const rl = @import("raylib");
const text = @import("text.zig");
const std = @import("std");
const utils = @import("utils.zig");
const format = @import("format.zig");
const theme = @import("theme.zig");

const LIFETIME: f32 = 1.2;
const RISE_PX_PER_SEC: f32 = 40.0;
/// World popups (the "+N" honey gains over the hive).
const WORLD_FONT_SIZE = 18;
/// Screen popups (the "-N" spend feedback at the cursor).
const SCREEN_FONT_SIZE: i32 = 28;
// Throttle: merge gains inside this window into the most-recent popup so a
// steady honey flow doesn't spawn one popup per frame.
// Give the previous number time to rise by a full line plus padding.
const MERGE_WINDOW: f32 = (WORLD_FONT_SIZE + 8.0) / RISE_PX_PER_SEC;

pub const FloatingText = struct {
    gridX: f32,
    gridY: f32,
    amount: f32,
    elapsed: f32,
    leaves: bool = false,
};

/// UI-layer popup ("-10" over a shop button, etc.) — lives in screen
/// coordinates instead of grid coordinates.
pub const ScreenText = struct {
    x: f32,
    y: f32,
    amount: f32, // sign decides look: spends are negative and red, gains green
    elapsed: f32,
    /// When set, drawn instead of the amount (event callouts like "Dawn").
    label: [32]u8 = undefined,
    labelLen: u8 = 0,
    color: rl.Color = theme.CatppuccinMocha.Color.teal,
};

pub const Manager = struct {
    items: std.ArrayList(FloatingText),
    screenItems: std.ArrayList(ScreenText),
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator) @This() {
        return .{ .items = .empty, .screenItems = .empty, .allocator = allocator };
    }

    pub fn deinit(self: *@This()) void {
        self.items.deinit(self.allocator);
        self.screenItems.deinit(self.allocator);
    }

    pub fn spawn(self: *@This(), gridX: f32, gridY: f32, amount: f32) !void {
        try self.spawnAt(gridX, gridY, amount, false, MERGE_WINDOW);
    }

    pub fn delivery(self: *@This(), x: f32, y: f32, amount: f32, compact: bool) !void {
        try self.spawnAt(x, y, amount, false, if (compact) 1.0 else MERGE_WINDOW);
    }

    pub fn clearFlower(self: *@This(), gridX: f32, gridY: f32, amount: f32) !void {
        try self.spawnAt(gridX, gridY, amount, true, MERGE_WINDOW);
    }

    fn spawnAt(self: *@This(), gridX: f32, gridY: f32, amount: f32, leaves: bool, window: f32) !void {
        for (self.items.items) |*last| {
            if (last.gridX == gridX and last.gridY == gridY and last.elapsed < window and last.leaves == leaves) {
                last.amount += amount;
                return;
            }
        }
        try self.items.append(self.allocator, .{
            .leaves = leaves,
            .gridX = gridX,
            .gridY = gridY,
            .amount = amount,
            .elapsed = 0,
        });
    }

    /// Spawn a screen-space popup at (x, y). Negative amounts render as a red
    /// "-N" (a spend), positive as a green "+N".
    pub fn spawnScreen(self: *@This(), x: f32, y: f32, amount: f32) !void {
        try self.screenItems.append(self.allocator, .{
            .x = x,
            .y = y,
            .amount = amount,
            .elapsed = 0,
        });
    }

    /// A word instead of a number, in `color`, floating up from (x, y).
    pub fn spawnScreenLabel(self: *@This(), x: f32, y: f32, label: []const u8, color: rl.Color) !void {
        var item = ScreenText{ .x = x, .y = y, .amount = 0, .elapsed = 0, .color = color };
        const n = @min(label.len, item.label.len - 1);
        @memcpy(item.label[0..n], label[0..n]);
        item.label[n] = 0;
        item.labelLen = @intCast(n);
        try self.screenItems.append(self.allocator, item);
    }

    pub fn update(self: *@This(), deltaTime: f32) void {
        var i: usize = 0;
        while (i < self.items.items.len) {
            self.items.items[i].elapsed += deltaTime;
            if (self.items.items[i].elapsed >= LIFETIME) {
                _ = self.items.swapRemove(i);
            } else {
                i += 1;
            }
        }
        i = 0;
        while (i < self.screenItems.items.len) {
            self.screenItems.items[i].elapsed += deltaTime;
            if (self.screenItems.items[i].elapsed >= LIFETIME) {
                _ = self.screenItems.swapRemove(i);
            } else {
                i += 1;
            }
        }
    }

    pub fn draw(self: *const @This(), gridOffset: rl.Vector2, gridScale: f32) void {
        for (self.items.items) |ft| {
            const progress = ft.elapsed / LIFETIME;
            const pos = utils.isoToXY(ft.gridX, ft.gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
            const tileW = 32 * gridScale;
            if (ft.leaves and ft.elapsed < 0.52) {
                const t = ft.elapsed / 0.52;
                for ([_]f32{ -1, -0.45, 0.35, 1 }, 0..) |dir, i| {
                    const px = pos.x + tileW / 2 + dir * gridScale * 12 * t;
                    const py = pos.y + gridScale * (8 * t - (48 - 18 * @abs(dir)) * t * (1 - t));
                    const col = if (i % 2 == 0) wilt.straw else wilt.bark;
                    rl.drawRectanglePro(rl.Rectangle.init(px, py, 3 * gridScale, 1.6 * gridScale), rl.Vector2.init(gridScale, gridScale), dir * (30 + t * 250), paint_color.fade(col, 1 - t * t));
                }
            }
            // A full hive can still be tidied. Keep the leaf burst and
            // only print the amount that actually fitted in storage.
            if (ft.leaves and ft.amount <= 0) continue;
            const yOffset = RISE_PX_PER_SEC * ft.elapsed;
            const alpha: u8 = @intFromFloat(@max(0.0, 255.0 * (1.0 - progress)));

            // Prefix '+' directly in the number buffer — one format call.
            var buf: [40]u8 = undefined;
            buf[0] = '+';
            const numStr = format.formatShort(ft.amount, buf[1..]);
            const labelLen = 1 + numStr.len;
            buf[labelLen] = 0;
            const label: [:0]const u8 = buf[0..labelLen :0];

            const textWidth = text.measure(label, WORLD_FONT_SIZE);
            const textX = @as(i32, @intFromFloat(pos.x + tileW / 2.0)) - @divFloor(textWidth, 2);
            const textY = @as(i32, @intFromFloat(pos.y - 18 * gridScale - WORLD_FONT_SIZE - 4 - yOffset));

            var color = theme.CatppuccinMocha.Color.yellow;
            color.a = alpha;
            text.drawOutline(label, textX, textY, WORLD_FONT_SIZE, color, rl.Color.init(24, 24, 37, alpha));
        }
    }

    /// Screen-space popups. Draw after the UI so they float above buttons.
    pub fn drawScreen(self: *const @This()) void {
        for (self.screenItems.items) |ft| {
            const progress = ft.elapsed / LIFETIME;
            const yOffset = RISE_PX_PER_SEC * ft.elapsed;
            const alpha: u8 = @intFromFloat(@max(0.0, 255.0 * (1.0 - progress)));

            var buf: [40]u8 = undefined;
            buf[0] = if (ft.amount < 0) '-' else '+';
            const numStr = format.formatShort(@abs(ft.amount), buf[1..]);
            const labelLen = 1 + numStr.len;
            buf[labelLen] = 0;
            const label: [:0]const u8 = if (ft.labelLen > 0) ft.label[0..ft.labelLen :0] else buf[0..labelLen :0];

            const textWidth = text.measure(label, SCREEN_FONT_SIZE);
            const textX = @as(i32, @intFromFloat(ft.x)) - @divFloor(textWidth, 2);
            const textY = @as(i32, @intFromFloat(ft.y - yOffset));

            var color = if (ft.labelLen > 0)
                ft.color
            else if (ft.amount < 0)
                theme.CatppuccinMocha.Color.red
            else
                theme.CatppuccinMocha.Color.green;
            color.a = alpha;
            text.drawOutline(label, textX, textY, SCREEN_FONT_SIZE, color, rl.Color.init(24, 24, 37, 235));
        }
    }
};

test "hive gains share a line until it clears, separate from flower rewards" {
    var manager = Manager.init(std.testing.allocator);
    defer manager.deinit();
    try manager.spawn(3, 3, 5);
    manager.update(0.3);
    try manager.spawn(1, 2, 2);
    try manager.spawn(3, 3, 4);
    try std.testing.expectEqual(2, manager.items.items.len);
    try std.testing.expectEqual(9, manager.items.items[0].amount);
    manager.update(0.4);
    try manager.spawn(3, 3, 1);
    try std.testing.expectEqual(3, manager.items.items.len);
    try std.testing.expect(manager.items.items[0].elapsed * RISE_PX_PER_SEC > WORLD_FONT_SIZE);
}

test "compact deliveries group longer without merging the manual cleanup reward" {
    var m = Manager.init(std.testing.allocator);
    defer m.deinit();
    try m.delivery(1, 1, 10, true);
    m.update(0.8);
    try m.delivery(1, 1, 3, true);
    try m.clearFlower(1, 1, 20);
    try std.testing.expectEqual(2, m.items.items.len);
    try std.testing.expectEqual(13, m.items.items[0].amount);
    try std.testing.expect(m.items.items[1].leaves);
}
