//! A render-only camera. Keep the visible rectangle inside the ordinary
//! viewport so existing culling, grid coordinates and bee paths stay valid.
const std = @import("std");
const rl = @import("raylib");

pub const Tour = struct {
    seconds: f32 = 0,
    paused: bool = false,

    pub fn advance(self: *Tour, dt: f32) void {
        if (!self.paused) self.seconds = @mod(self.seconds + @min(dt, 0.1), 48);
    }

    pub fn camera(self: Tour, width: f32, height: f32, scale: f32) rl.Camera2D {
        const phase = self.seconds * (std.math.tau / 48.0);
        const zoom = 1 + 0.13 * (1 - @cos(phase));
        const x = width * 0.5;
        const y = height * 0.5;
        const margin = 1 - 1 / zoom;
        return .{
            .offset = .{ .x = x * scale, .y = y * scale },
            .target = .{ .x = x * (1 + 0.82 * margin * @sin(phase * 2)), .y = y * (1 - 0.55 * margin * @sin(phase * 3)) },
            .zoom = scale * zoom,
            .rotation = 0,
        };
    }
};

test "tour starts and ends at the original framing and never exposes culled space" {
    for (0..481) |i| {
        const tour: Tour = .{ .seconds = @as(f32, @floatFromInt(i)) / 10 };
        const cam = tour.camera(1280, 800, 2);
        const halfX = cam.offset.x / cam.zoom;
        const halfY = cam.offset.y / cam.zoom;
        try std.testing.expect(cam.target.x >= halfX and cam.target.x + halfX <= 1280);
        try std.testing.expect(cam.target.y >= halfY and cam.target.y + halfY <= 800);
        if (i == 0 or i == 480) try std.testing.expectEqual(@as(f32, 2), cam.zoom);
        if (i == 180) try std.testing.expect(cam.zoom > 2 and cam.target.x != 640 and cam.target.y != 400);
    }
}
test "pause holds the shot and the tour clock wraps" {
    var tour: Tour = .{ .seconds = 47.95, .paused = true };
    tour.advance(0.1);
    try std.testing.expectEqual(@as(f32, 47.95), tour.seconds);
    tour.paused = false;
    tour.advance(0.1);
    try std.testing.expectApproxEqAbs(@as(f32, 0.05), tour.seconds, 0.0001);
}
