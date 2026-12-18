//! Session-only broadcasts. Offers wait for the meadow, bonuses follow simulation time.
const std = @import("std");
pub const Mode = enum { regular, vote, honey, bloom };
pub const State = struct {
    mode: Mode = .regular,
    remaining: f32 = 45,
    challenge: Challenge = .{},
    reporter: usize = 0,
    offset: f32 = 0,
    opacity: f32 = 0,
    lastLead: ?[*:0]const u8 = null,

    /// The compact channel leaves the full-storage warning on the honey
    /// meter. Only broadcasts and an intentional preview unfold the strip.
    pub fn fade(self: *State, active: bool, dt: f32) f32 {
        const change = if (active) dt * 6 else -dt * 4;
        self.opacity = std.math.clamp(self.opacity + change, 0, 1);
        if (self.opacity == 0) {
            self.offset = 0;
            self.lastLead = null;
        }
        return self.opacity;
    }

    pub fn onAir(self: *const State, flower: bool, weather: bool, notice: bool, full: bool) bool {
        return self.mode != .regular or self.challenge.left > 0 or flower or weather or notice or full;
    }

    pub fn update(self: *State, dt: f32, visible: bool, bees: usize) void {
        self.challenge.tick(dt, visible);
        if (!visible and (self.mode == .regular or self.mode == .vote)) return;
        self.remaining -= dt;
        // Give the vote and any chosen boost 30 seconds off air before the challenge.
        if (self.challenge.pending and self.remaining <= 120) self.challenge.start(bees);
        if (self.remaining > 0) return;
        self.offset = 0;
        if (self.mode == .regular) {
            self.challenge = .{};
            self.mode = .vote;
            self.remaining = 25;
        } else {
            self.mode = .regular;
            self.remaining = 150;
            self.challenge = .{ .pending = true };
        }
    }

    pub fn choose(self: *State, choice: Mode) void {
        if (self.mode != .vote or (choice != .honey and choice != .bloom)) return;
        self.offset = 0;
        self.mode = choice;
        self.remaining = 20;
    }

    pub fn honeyFactor(self: State) f32 {
        return if (self.mode == .honey or self.challenge.won()) 1.5 else 1;
    }

    pub fn growthFactor(self: State) f32 {
        return if (self.mode == .bloom or self.challenge.won()) 2 else 1;
    }
};

test "viewer vote waits for meadow and grants only one temporary bonus" {
    var tv: State = .{};
    tv.update(45, true, 2);
    tv.update(60, false, 2);
    try std.testing.expectEqual(Mode.vote, tv.mode);
    tv.choose(.honey);
    tv.choose(.bloom);
    try std.testing.expectEqual(@as(f32, 1.5), tv.honeyFactor());
    try std.testing.expectEqual(@as(f32, 1), tv.growthFactor());
    tv.update(20, false, 2);
    try std.testing.expectEqual(@as(f32, 1), tv.honeyFactor());
    tv.update(150, true, 2);
    tv.choose(.bloom);
    try std.testing.expectEqual(@as(f32, 2), tv.growthFactor());
    tv.update(20, true, 2);
    try std.testing.expectEqual(@as(f32, 1), tv.growthFactor());
}

test "expired vote grants nothing and returns to regular programming" {
    var tv: State = .{};
    tv.update(45, true, 2);
    tv.update(25, true, 2);
    tv.choose(.honey);
    try std.testing.expectEqual(Mode.regular, tv.mode);
    try std.testing.expectEqual(@as(f32, 1), tv.honeyFactor());
}

pub const Challenge = struct {
    pending: bool = false,
    left: f32 = 0,
    target: usize = 0,
    delivered: usize = 0,

    pub fn won(self: Challenge) bool {
        return self.left > 0 and self.target > 0 and self.delivered >= self.target;
    }

    pub fn start(self: *Challenge, bees: usize) void {
        self.* = .{ .left = 45, .target = @max(3, bees * 2) };
    }

    pub fn tick(self: *Challenge, dt: f32, visible: bool) void {
        if (visible or self.won()) self.left = @max(0, self.left - dt);
    }

    pub fn record(self: *Challenge, count: usize) void {
        if (self.left <= 0 or self.won()) return;
        self.delivered = @min(self.target, self.delivered + count);
        if (self.won()) self.left = 20;
    }
};

test "delivery target scales with the starting swarm and awards both boosts once" {
    var tv: State = .{};
    tv.challenge.start(5);
    tv.challenge.record(9);
    tv.challenge.tick(50, false);
    try std.testing.expectEqual(@as(f32, 45), tv.challenge.left);
    try std.testing.expect(!tv.challenge.won());
    tv.challenge.record(3);
    try std.testing.expectEqual(@as(f32, 1.5), tv.honeyFactor());
    try std.testing.expectEqual(@as(f32, 2), tv.growthFactor());
    tv.challenge.tick(10, false);
    tv.challenge.record(5);
    tv.challenge.tick(10, true);
    try std.testing.expectEqual(@as(f32, 1), tv.honeyFactor());
    try std.testing.expectEqual(@as(f32, 1), tv.growthFactor());
}

test "late deliveries cannot revive an expired challenge" {
    var c: Challenge = .{};
    c.start(0);
    try std.testing.expectEqual(@as(usize, 3), c.target);
    c.tick(45, true);
    c.record(3);
    try std.testing.expect(!c.won());
}

test "hidden meadow delays challenge and a new vote clears old progress" {
    var tv: State = .{};
    tv.update(45, true, 3);
    tv.update(25, true, 3);
    tv.update(30, false, 3);
    try std.testing.expect(tv.challenge.pending);
    tv.update(30, true, 4);
    try std.testing.expectEqual(@as(usize, 8), tv.challenge.target);
    tv.challenge.record(2);
    tv.update(45, true, 2);
    try std.testing.expectEqual(@as(f32, 0), tv.challenge.left);
    tv.update(75, true, 2);
    try std.testing.expectEqual(Mode.vote, tv.mode);
    try std.testing.expectEqual(@as(usize, 0), tv.challenge.delivered);
}

test "quiet station expands for live events and returns to standby" {
    var tv: State = .{};
    try std.testing.expect(!tv.onAir(false, false, false, false));
    try std.testing.expect(tv.onAir(true, false, false, false));
    try std.testing.expect(tv.onAir(false, true, false, false));
    try std.testing.expect(tv.onAir(false, false, true, false));
    try std.testing.expect(tv.onAir(false, false, false, true));
    tv.update(45, true, 10);
    try std.testing.expect(tv.onAir(false, false, false, false));
    tv.update(25, true, 10);
    try std.testing.expect(!tv.onAir(false, false, false, false));
    tv.update(30, true, 10);
    try std.testing.expect(tv.onAir(false, false, false, false));
}

test "a bulletin can interrupt a fade and a closed channel rewinds the ticker" {
    var s = State{};
    try std.testing.expectEqual(1, s.fade(true, 1));
    try std.testing.expect(s.fade(false, 0.1) < 1);
    try std.testing.expectEqual(1, s.fade(true, 0.2));
    s.offset = 600;
    try std.testing.expectEqual(0, s.fade(false, 1));
    try std.testing.expectEqual(0, s.offset);
}
