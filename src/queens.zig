const std = @import("std");

// Saved by name. Keep the order stable for pending draws.
pub const Family = enum { rosalia, voltaria, aurelia, lunaria };
pub const Tier = enum { silver, gold, prismatic };

pub const Queen = struct {
    family: Family,
    tier: Tier,

    pub fn bonus(self: Queen) u16 {
        const base: u16 = switch (self.family) {
            .rosalia => 100,
            .voltaria => 80,
            .aurelia => 60,
            .lunaria => 300,
        };
        return switch (self.tier) {
            .silver => base,
            .gold => base * 3 / 2,
            .prismatic => base * 3,
        };
    }

    fn boosted(self: Queen) f32 {
        return 1 + @as(f32, @floatFromInt(self.bonus())) / 100;
    }
};

pub fn speed(q: ?Queen) f32 {
    const queen = q orelse return 1;
    return switch (queen.family) {
        .voltaria => queen.boosted(),
        .rosalia => 0.8,
        else => 1,
    };
}

pub fn growth(q: ?Queen) f32 {
    const queen = q orelse return 1;
    return switch (queen.family) {
        .rosalia => queen.boosted(),
        .aurelia => 0.75,
        else => 1,
    };
}

pub fn honey(q: ?Queen, night: f32) f32 {
    const queen = q orelse return 1;
    return switch (queen.family) {
        .aurelia => queen.boosted(),
        .voltaria => 0.85,
        .lunaria => 0.7 * (1 - night) + queen.boosted() * night,
        else => 1,
    };
}

pub const Odds = struct {
    gold: u16,
    prismatic: u16,

    fn tier(self: Odds, roll: u16) Tier {
        if (roll < self.prismatic) return .prismatic;
        if (roll < self.prismatic + self.gold) return .gold;
        return .silver;
    }

    pub fn draw(self: Odds, seed: u64) [3]Queen {
        var rng = std.Random.DefaultPrng.init(seed);
        const random = rng.random();
        var families = std.enums.values(Family)[0..@typeInfo(Family).@"enum".fields.len].*;
        random.shuffle(Family, &families);
        var choices: [3]Queen = undefined;
        for (&choices, 0..) |*q, i| {
            q.* = .{ .family = families[i], .tier = self.tier(random.uintLessThan(u16, 100)) };
        }
        return choices;
    }
};

test "three distinct houses, stable draw, exact odds and monotonic upgrades" {
    const odds: Odds = .{ .gold = 23, .prismatic = 2 };
    const max: Odds = .{ .gold = 38, .prismatic = 12 };
    var counts = [_]usize{0} ** 3;
    for (0..100) |i| {
        const roll: u16 = @intCast(i);
        counts[@intFromEnum(odds.tier(roll))] += 1;
        try std.testing.expect(@intFromEnum(max.tier(roll)) >= @intFromEnum(odds.tier(roll)));
        const cards = odds.draw(i);
        try std.testing.expectEqualDeep(cards, odds.draw(i));
        for (cards, 0..) |card, j| for (cards[0..j]) |other| {
            try std.testing.expect(card.family != other.family);
        };
    }
    try std.testing.expectEqualDeep([_]usize{ 75, 23, 2 }, counts);
}

test "queen effects last one reign and rarity only boosts upside" {
    try std.testing.expectEqual(@as(f32, 1), honey(null, 1) * growth(null) * speed(null));
    const rose: Queen = .{ .family = .rosalia, .tier = .gold };
    try std.testing.expectEqual(@as(f32, 2.5), growth(rose));
    try std.testing.expectEqual(@as(f32, 0.8), speed(rose));
    const moon: Queen = .{ .family = .lunaria, .tier = .prismatic };
    try std.testing.expectEqual(@as(f32, 0.7), honey(moon, 0));
    try std.testing.expectEqual(@as(f32, 10), honey(moon, 1));
}
