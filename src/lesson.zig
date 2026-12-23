//! The guided tour for new players. Bea explains one thing at a time and
//! waits until the player has tried it. Pure state: game.zig reports what the
//! player did and ui/lesson_view.zig draws the card.
const std = @import("std");

/// Saved by number. Add new steps at the end and place them in `after`.
pub const Step = enum(u8) {
    off,
    /// The question a new game opens with.
    ask,
    welcome,
    pick,
    paint,
    putaway,
    withered,
    hire,
    research,
    tree,
    paper,
    market,
    trade,
    patterns,

    /// Where the player goes from here, by hand or with the Skip button.
    fn after(self: Step) Step {
        return switch (self) {
            .off, .ask, .patterns => .off,
            .welcome => .pick,
            // Without a brush there is nothing to paint or put away.
            .pick, .putaway => .withered,
            .paint => .putaway,
            .withered => .hire,
            .hire => .research,
            .research, .tree => .paper,
            .paper, .market, .trade => .patterns,
        };
    }

    /// Steps that only need reading.
    pub fn talk(self: Step) bool {
        return self == .welcome or self == .withered or self == .patterns;
    }
};

pub const flowers_to_paint = 3;

/// What is on screen right now.
pub const Scene = struct {
    flower: bool = false,
    brush: bool = false,
    tree: bool = false,
    paper: bool = false,
    market: bool = false,
    book: bool = false,
};

pub const State = struct {
    step: Step = .off,
    /// Seconds on this step. Bea stops talking after a moment.
    age: f32 = 0,
    painted: u8 = 0,

    pub fn active(self: *const State) bool {
        return self.step != .off and self.step != .ask;
    }

    pub fn asking(self: *const State) bool {
        return self.step == .ask;
    }

    pub fn go(self: *State, step: Step) void {
        self.step = step;
        self.age = 0;
        if (step == .welcome) self.painted = 0;
    }

    pub fn next(self: *State) void {
        self.go(self.step.after());
    }

    /// Follow the player. True when they just finished a step.
    pub fn watch(self: *State, now: Scene, dt: f32) bool {
        self.age += dt;
        const to: Step = switch (self.step) {
            .pick => if (now.flower) .paint else return false,
            .paint => if (self.painted >= flowers_to_paint) .putaway else if (!now.brush) .pick else return false,
            .putaway => if (!now.brush) .withered else return false,
            .research => if (now.tree) .tree else return false,
            .tree => if (!now.tree) .paper else return false,
            .paper => if (now.market) .trade else if (now.paper) .market else return false,
            // Closed too early: offer the paper again.
            .market => if (now.market) .trade else if (!now.paper) .paper else return false,
            .trade => if (!now.paper) .patterns else return false,
            .patterns => if (now.book) .off else return false,
            else => return false,
        };
        const forward = @intFromEnum(to) > @intFromEnum(self.step) or to == .off;
        self.go(to);
        return forward;
    }

    pub fn paintedOne(self: *State) void {
        if (self.step == .paint) self.painted +|= 1;
    }

    pub fn cleared(self: *State) void {
        if (self.step == .withered) self.next();
    }

    pub fn hired(self: *State) void {
        if (self.step == .hire) self.next();
    }

    /// Steps that happen inside a menu or with a brush out start over from
    /// the way in, because none of that is saved.
    pub fn restore(self: *State, saved: u8) void {
        self.* = .{};
        self.go(switch (std.enums.fromInt(Step, saved) orelse .off) {
            .paint, .putaway => .pick,
            .tree => .research,
            .market, .trade => .paper,
            else => |step| step,
        });
    }

    pub fn progress(self: *const State) f32 {
        const first: f32 = @floatFromInt(@intFromEnum(Step.welcome));
        const last: f32 = @floatFromInt(@intFromEnum(Step.patterns));
        return std.math.clamp((@as(f32, @floatFromInt(@intFromEnum(self.step))) - first + 1) / (last - first + 1), 0, 1);
    }
};

test "the tour follows a player who does everything it asks" {
    const expect = std.testing.expectEqual;
    var s: State = .{};
    s.go(.welcome);
    try std.testing.expect(!s.watch(.{ .flower = true, .brush = true }, 1));
    s.next();
    try std.testing.expect(!s.watch(.{}, 1));
    try std.testing.expect(!s.watch(.{ .brush = true }, 1)); // The eraser is not a flower.
    try std.testing.expect(s.watch(.{ .flower = true, .brush = true }, 1));
    for (0..flowers_to_paint) |_| {
        try expect(Step.paint, s.step);
        s.paintedOne();
        _ = s.watch(.{ .flower = true, .brush = true }, 0);
    }
    try expect(Step.putaway, s.step);
    try std.testing.expect(s.watch(.{}, 1));
    s.hired(); // Too early to count.
    try expect(Step.withered, s.step);
    s.cleared();
    s.hired();
    try expect(Step.research, s.step);
    _ = s.watch(.{ .tree = true }, 1);
    try expect(Step.tree, s.step);
    _ = s.watch(.{}, 1);
    _ = s.watch(.{ .paper = true }, 1);
    try expect(Step.market, s.step);
    _ = s.watch(.{ .paper = true, .market = true }, 1);
    try expect(Step.trade, s.step);
    _ = s.watch(.{ .paper = true }, 1); // Browsing other pages is fine.
    try expect(Step.trade, s.step);
    _ = s.watch(.{}, 1);
    try expect(Step.patterns, s.step);
    s.next();
    try std.testing.expect(!s.active());
}

test "stopping halfway steps back instead of getting stuck" {
    const expect = std.testing.expectEqual;
    var s: State = .{ .step = .paint, .painted = 1 };
    try std.testing.expect(!s.watch(.{}, 1));
    try expect(Step.pick, s.step);
    try expect(@as(u8, 1), s.painted);
    s = .{ .step = .market };
    try std.testing.expect(!s.watch(.{}, 1));
    try expect(Step.paper, s.step);
}

test "every step can be skipped to the end, and saves resume somewhere reachable" {
    for (std.enums.values(Step)) |step| {
        var s: State = .{ .step = step };
        var n: usize = 0;
        while (s.step != .off) : (n += 1) {
            try std.testing.expect(n < std.enums.values(Step).len);
            s.next();
        }
        s.restore(@intFromEnum(step));
        try std.testing.expect(switch (s.step) {
            .paint, .putaway, .tree, .market, .trade => false,
            else => true,
        });
    }
    var s: State = .{};
    s.restore(250);
    try std.testing.expectEqual(Step.off, s.step);
}
