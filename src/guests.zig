//! Meadow Guests: small neighbours who drop by when the garden suits them.
//!
//! What you plant, the weather and the season decide who comes. Say hello and
//! a guest leaves some honey. Three hellos make a best friend, and each best
//! friend adds 1% to deliveries. Missing one costs nothing: they come back.
const std = @import("std");
const rl = @import("raylib");
const Season = @import("almanac.zig").Season;
const Flower = @import("ecs/components.zig").FlowerType;
const tr = @import("localization.zig").tr;

pub const Kind = enum(u8) { ladybug, snail, frog, hedgehog, bunny, robin, mole, fox };
pub const kinds = std.enums.values(Kind);
pub const count = kinds.len;
/// Hellos until a guest is a best friend.
pub const best: u8 = 3;

const STAY: f32 = 45;
const FADE: f32 = 0.8;
const SPEED: f32 = 0.55; // tiles per second
/// Seconds to read a reply.
pub const HELLO: f32 = 4.5;

/// Everything a guest looks at before visiting.
pub const Scene = struct {
    season: Season = .spring,
    night: bool = false,
    wet: bool = false,
    /// Open flowers of each type.
    blooms: [Flower.count]u16 = @splat(0),

    fn of(self: *const Scene, flower: Flower) u16 {
        return self.blooms[@intFromEnum(flower)];
    }
    fn total(self: *const Scene) u32 {
        var n: u32 = 0;
        for (self.blooms) |b| n += b;
        return n;
    }
    fn varieties(self: *const Scene) u32 {
        var n: u32 = 0;
        for (self.blooms) |b| n += @intFromBool(b > 0);
        return n;
    }
};

pub fn likes(kind: Kind, scene: *const Scene) bool {
    return switch (kind) {
        .ladybug => !scene.night and scene.of(.rose) >= 3,
        .snail => scene.wet and scene.season != .winter,
        .frog => scene.night and scene.of(.iris) >= 2,
        .hedgehog => scene.season == .autumn,
        .bunny => !scene.night and scene.of(.dandelion) >= 3,
        .robin => scene.season == .winter,
        .mole => scene.total() >= 15,
        .fox => scene.night and scene.varieties() >= 6,
    };
}

/// Short windows get a better chance, so rain is worth watching.
fn weight(kind: Kind, visits: u8) i32 {
    const rarity: i32 = switch (kind) {
        .snail => 4,
        .frog, .fox => 3,
        .hedgehog, .robin => 2,
        .ladybug, .bunny, .mole => 1,
    };
    return rarity * @as(i32, if (visits == 0) 3 else if (visits < best) 2 else 1);
}

pub fn name(kind: Kind) [:0]const u8 {
    return switch (kind) {
        .ladybug => tr("Dot the ladybug", "Pinta, a joaninha"),
        .snail => tr("Turbo the snail", "Turbo, o caracol"),
        .frog => tr("Croak the frog", "Coaxo, o sapo"),
        .hedgehog => tr("Pins the hedgehog", "Alfinete, o ouriço"),
        .bunny => tr("Clover the bunny", "Trevo, o coelho"),
        .robin => tr("Pip the robin", "Pipo, o tordo"),
        .mole => tr("Digby the mole", "Túnel, a toupeira"),
        .fox => tr("Maple the fox", "Canela, a raposa"),
    };
}

pub fn hint(kind: Kind) [:0]const u8 {
    return switch (kind) {
        .ladybug => tr("Three roses in bloom, by day", "Três rosas abertas, de dia"),
        .snail => tr("Rain, except in winter", "Chuva, menos no inverno"),
        .frog => tr("Two irises in bloom, at night", "Duas íris abertas, à noite"),
        .hedgehog => tr("Autumn", "Outono"),
        .bunny => tr("Three dandelions, by day", "Três dentes-de-leão, de dia"),
        .robin => tr("Winter", "Inverno"),
        .mole => tr("Fifteen flowers in bloom", "Quinze flores abertas"),
        .fox => tr("Six kinds of flower, at night", "Seis tipos de flor, à noite"),
    };
}

/// Why a stranger is here, so the first visit explains itself.
pub fn reason(kind: Kind) [:0]const u8 {
    return switch (kind) {
        .ladybug => tr("Dot came for your roses!", "Pinta veio pelas suas rosas!"),
        .snail => tr("Turbo came out for the rain!", "Turbo saiu para curtir a chuva!"),
        .frog => tr("Croak came for your irises!", "Coaxo veio pelas suas íris!"),
        .hedgehog => tr("Pins is out for an autumn walk!", "Alfinete veio passear no outono!"),
        .bunny => tr("Clover came for your dandelions!", "Trevo veio pelos dentes-de-leão!"),
        .robin => tr("Pip came for the winter!", "Pipo veio passar o inverno!"),
        .mole => tr("Digby came for your full garden!", "Túnel veio pelo jardim cheio!"),
        .fox => tr("Maple came for all your kinds of flower!", "Canela veio pela variedade de flores!"),
    };
}

pub fn quip(kind: Kind) [:0]const u8 {
    return switch (kind) {
        .ladybug => tr("I counted my spots. Still seven.", "Contei minhas pintas. Ainda são sete."),
        .snail => tr("Sorry I'm late. I left on Tuesday.", "Desculpa o atraso. Saí na terça."),
        .frog => tr("Came for the flies. Stayed for the honey.", "Vim pelas moscas. Fiquei pelo mel."),
        .hedgehog => tr("Free hugs! Nobody ever says yes.", "Abraço grátis! Ninguém aceita."),
        .bunny => tr("I only ate one. One flower bed.", "Só comi um. Um canteiro."),
        .robin => tr("I dress for winter all year round.", "Me visto para o inverno o ano todo."),
        .mole => tr("Is this the beach?", "Aqui é a praia?"),
        .fox => tr("You never saw me. Lovely garden, though.", "Você não me viu. Lindo jardim, aliás."),
    };
}

/// Gift for a hello: 25 seconds of income, never a token amount.
pub fn gift(honeyPerSec: f32) f32 {
    if (!std.math.isFinite(honeyPerSec)) return 40;
    return @max(40, honeyPerSec * 25);
}

pub const State = struct {
    /// Hellos per guest, kept across ascensions.
    visits: [count]u8 = @splat(0),
    active: ?Kind = null,
    x: f32 = 0,
    y: f32 = 0,
    goalX: f32 = 0,
    goalY: f32 = 0,
    age: f32 = 0,
    left: f32 = 0,
    rest: f32 = 0,
    faceLeft: bool = false,
    /// Counts down while the guest answers a hello.
    hello: f32 = 0,
    greeted: bool = false,
    /// Honey that fit in storage at this hello.
    gave: f32 = 0,
    /// This hello was the one that made a best friend.
    befriended: bool = false,
    nextIn: f32 = 30,

    /// The meadow is only surveyed when someone is ready to visit.
    pub fn due(self: *const State) bool {
        return self.active == null and self.nextIn <= 0;
    }

    /// A new run sends the current guest home but keeps every friendship.
    pub fn resetRun(self: *State) void {
        self.* = .{ .visits = self.visits };
    }

    pub fn friends(self: *const State) u32 {
        var n: u32 = 0;
        for (self.visits) |v| n += @intFromBool(v >= best);
        return n;
    }

    pub fn hellos(self: *const State) u8 {
        return if (self.active) |kind| self.visits[@intFromEnum(kind)] else 0;
    }

    /// Whether the guest explains itself without being pointed at. It stays up
    /// until the player has greeted somebody, then only as a new face arrives.
    pub fn introducing(self: *const State) bool {
        if (self.active == null or self.greeted or self.hellos() > 0) return false;
        for (self.visits) |v| if (v > 0) return self.age < 10;
        return true;
    }

    pub fn factor(self: *const State) f32 {
        return 1 + 0.01 * @as(f32, @floatFromInt(self.friends()));
    }

    pub fn choose(self: *const State, scene: *const Scene, roll: i32) ?Kind {
        var sum: i32 = 0;
        for (kinds) |k| {
            if (likes(k, scene)) sum += weight(k, self.visits[@intFromEnum(k)]);
        }
        if (sum == 0) return null;
        var pick = @mod(roll, sum);
        for (kinds) |k| {
            if (!likes(k, scene)) continue;
            pick -= weight(k, self.visits[@intFromEnum(k)]);
            if (pick < 0) return k;
        }
        unreachable;
    }

    /// Returns true when somebody arrives.
    pub fn invite(self: *State, scene: *const Scene, w: usize, h: usize) bool {
        const kind = self.choose(scene, rl.getRandomValue(0, 1_000_000)) orelse {
            self.nextIn = 8; // Conditions change with the light and the weather.
            return false;
        };
        self.arrive(kind, w, h);
        return true;
    }

    pub fn arrive(self: *State, kind: Kind, w: usize, h: usize) void {
        self.* = .{ .visits = self.visits, .active = kind, .left = STAY };
        // Walk in from a front edge, where nothing hides them.
        if (rl.getRandomValue(0, 1) == 0) {
            self.x = @floatFromInt(w - 1);
            self.y = @floatFromInt(rl.getRandomValue(@intCast(h / 3), @intCast(h - 1)));
        } else {
            self.x = @floatFromInt(rl.getRandomValue(@intCast(w / 3), @intCast(w - 1)));
            self.y = @floatFromInt(h - 1);
        }
        self.wander(w, h);
    }

    fn wander(self: *State, w: usize, h: usize) void {
        self.goalX = nearby(self.x, w);
        self.goalY = nearby(self.y, h);
    }

    fn nearby(from: f32, size: usize) f32 {
        const step: f32 = @floatFromInt(rl.getRandomValue(-4, 4));
        return std.math.clamp(@round(from) + step, 0, @as(f32, @floatFromInt(size - 1)));
    }

    /// `noticed` is a pointer resting on the guest. They wait to be greeted.
    pub fn update(self: *State, dt: f32, w: usize, h: usize, noticed: bool) void {
        if (self.active == null) {
            self.nextIn -= dt;
            return;
        }
        self.age += dt;
        self.left -= dt;
        self.hello = @max(0, self.hello - dt);
        if (self.left <= 0) {
            self.active = null;
            self.nextIn = 50 + @as(f32, @floatFromInt(rl.getRandomValue(0, 40)));
            return;
        }
        if (noticed or self.hello > 0) return;
        if (self.rest > 0) {
            self.rest -= dt;
            if (self.rest <= 0) self.wander(w, h);
            return;
        }
        const dx = self.goalX - self.x;
        const dy = self.goalY - self.y;
        const distance = @sqrt(dx * dx + dy * dy);
        const step = SPEED * dt;
        if (distance <= step) {
            self.x = self.goalX;
            self.y = self.goalY;
            self.rest = 1.5 + @as(f32, @floatFromInt(rl.getRandomValue(0, 20))) / 10;
            return;
        }
        self.x += dx / distance * step;
        self.y += dy / distance * step;
        if (@abs(dx - dy) > 0.05) self.faceLeft = dx < dy; // Screen x follows x - y.
    }

    pub fn walking(self: *const State) bool {
        return self.active != null and self.rest <= 0 and self.hello <= 0;
    }

    /// Fades at both ends of a visit.
    pub fn alpha(self: *const State) f32 {
        return std.math.clamp(@min(self.age, self.left) / FADE, 0, 1);
    }

    /// One hello per visit. Null when there is nobody left to greet.
    pub fn greet(self: *State) ?Kind {
        const kind = self.active orelse return null;
        if (self.greeted) return null;
        self.greeted = true;
        self.hello = HELLO;
        self.left = HELLO + 6;
        const v = &self.visits[@intFromEnum(kind)];
        self.befriended = v.* + 1 == best;
        v.* = @min(best, v.* + 1);
        return kind;
    }
};

test "each guest has a scene that brings them and one that does not" {
    var garden: Scene = .{ .blooms = @splat(3) };
    try std.testing.expect(likes(.ladybug, &garden) and likes(.bunny, &garden) and likes(.mole, &garden));
    try std.testing.expect(!likes(.frog, &garden) and !likes(.fox, &garden) and !likes(.snail, &garden));
    garden.night = true;
    garden.wet = true;
    try std.testing.expect(likes(.frog, &garden) and likes(.fox, &garden) and likes(.snail, &garden));
    try std.testing.expect(!likes(.ladybug, &garden) and !likes(.bunny, &garden));
    garden.season = .winter;
    try std.testing.expect(likes(.robin, &garden) and !likes(.snail, &garden) and !likes(.hedgehog, &garden));
    garden.season = .autumn;
    try std.testing.expect(likes(.hedgehog, &garden) and !likes(.robin, &garden));
    const bare: Scene = .{};
    for (kinds) |k| try std.testing.expect(!likes(k, &bare));
    const state: State = .{};
    try std.testing.expect(state.choose(&bare, 5) == null);
}

test "every roll picks someone who likes the garden" {
    const scene: Scene = .{ .season = .autumn, .wet = true, .blooms = @splat(4) };
    const state: State = .{};
    var seen: [count]bool = @splat(false);
    var roll: i32 = 0;
    while (roll < 60) : (roll += 1) {
        const k = state.choose(&scene, roll).?;
        try std.testing.expect(likes(k, &scene));
        seen[@intFromEnum(k)] = true;
    }
    for (kinds) |k| try std.testing.expectEqual(likes(k, &scene), seen[@intFromEnum(k)]);
}

test "one hello per visit, three make a friend, and friendship survives a new run" {
    var state: State = .{};
    try std.testing.expect(state.greet() == null);
    for (0..5) |_| {
        state.arrive(.fox, 17, 17);
        try std.testing.expectEqual(Kind.fox, state.greet().?);
        try std.testing.expect(state.greet() == null);
    }
    try std.testing.expectEqual(best, state.visits[@intFromEnum(Kind.fox)]);
    try std.testing.expectApproxEqAbs(@as(f32, 1.01), state.factor(), 0.0001);
    state.resetRun();
    try std.testing.expect(state.active == null and state.friends() == 1);
}

test "a new guest explains itself and the third hello is the one that counts" {
    var state: State = .{};
    state.arrive(.bunny, 17, 17);
    state.age = 40;
    try std.testing.expect(state.introducing());
    for (1..5) |n| {
        state.arrive(.bunny, 17, 17);
        _ = state.greet();
        try std.testing.expectEqual(n == best, state.befriended);
        try std.testing.expect(!state.introducing());
    }
    state.arrive(.bunny, 17, 17);
    try std.testing.expect(!state.introducing());
    state.arrive(.fox, 17, 17);
    try std.testing.expect(state.introducing());
    state.age = 11;
    try std.testing.expect(!state.introducing());
}

test "guests stay on the meadow, wait when noticed and always go home" {
    var state: State = .{};
    state.arrive(.snail, 17, 17);
    const x = state.x;
    const y = state.y;
    state.update(1, 17, 17, true);
    try std.testing.expect(state.x == x and state.y == y);
    var seconds: f32 = 0;
    while (state.active != null) : (seconds += 0.1) {
        state.update(0.1, 17, 17, false);
        try std.testing.expect(state.x >= 0 and state.x <= 16 and state.y >= 0 and state.y <= 16);
        try std.testing.expect(seconds < STAY + 1);
    }
    try std.testing.expect(!state.due());
    state.update(120, 17, 17, false);
    try std.testing.expect(state.due());
    try std.testing.expectEqual(@as(f32, 40), gift(std.math.inf(f32)));
    try std.testing.expectEqual(@as(f32, 250), gift(10));
}
