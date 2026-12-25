//! A four-day calendar, shared by the meadow, Bee TV and the exchange.
const std = @import("std");
const tr = @import("localization.zig").tr;
const Resources = @import("resources.zig").Resources;

pub const Season = enum(u2) {
    spring,
    summer,
    autumn,
    winter,
    pub fn name(self: Season) [:0]const u8 {
        return switch (self) {
            .spring => tr("Spring", "Primavera"),
            .summer => tr("Summer", "Verão"),
            .autumn => tr("Autumn", "Outono"),
            .winter => tr("Winter", "Inverno"),
        };
    }
};
pub const day = 300;
pub const year = 4 * day;
pub const Event = enum { spring, summer, autumn, winter, migration, merchant, queen, order, studio, award, rainbow, hybrid, guest };
pub const prices = [_]u16{ 40, 55, 35, 60, 45, 70, 50, 30, 50, 65 };
pub const State = struct {
    seconds: f64 = 0,
    studio: u8 = 0,
    reputation: u32 = 0,
    shares: u8 = 0,
    averageCost: ?f32 = null, // Older saves have no purchase history.
    order: u8 = 0,
    deal: bool = false,
    royal: bool = false,
    archive: [8]?Event = @splat(null),
    history: [60]f32 = @splat(0),
    sample: f32 = 0,
    away: i64 = 0,
    earned: f32 = 0,
    celebration: f32 = 0,
    achievement: ?[:0]const u8 = null,
    notice: f32 = 0,

    pub fn season(self: *const State) Season {
        return @enumFromInt(@as(u32, @intFromFloat(self.seconds)) / day);
    }
    pub fn local(self: *const State) u32 {
        return @as(u32, @intFromFloat(self.seconds)) % day;
    }
    pub fn migration(self: *const State) bool {
        return self.local() >= 15 and self.local() < 65;
    }
    pub fn market(self: *const State) u16 {
        return prices[(@as(usize, @intFromFloat(self.seconds)) / 30) % prices.len];
    }
    pub fn merchant(self: *const State) bool {
        return self.local() >= 95 and self.local() < 155;
    }
    pub fn queen(self: *const State) bool {
        return self.local() >= 205 and self.local() < 265;
    }
    pub fn factor(self: *const State) f32 {
        return 1 + @as(f32, @floatFromInt(self.studio)) * 0.05 + @as(f32, if (self.deal) 0.15 else 0) + @as(f32, if (self.royal) 0.1 else 0);
    }
    pub fn log(self: *State, e: Event) void {
        std.mem.copyBackwards(?Event, self.archive[1..], self.archive[0..7]);
        self.archive[0] = e;
        self.notice = 9;
    }
    pub fn tick(self: *State, dt: f32, rate: f32) void {
        const previous = self.season();
        const flying = self.migration();
        const visitor = self.merchant();
        const royal_visit = self.queen();
        self.seconds = @mod(self.seconds + dt, year);
        self.celebration = @max(0, self.celebration - dt);
        self.notice = @max(0, self.notice - dt);
        if (previous != self.season()) {
            self.order = 0;
            self.deal = false;
            self.royal = false;
            self.log(@enumFromInt(@intFromEnum(self.season())));
        }
        if (!flying and self.migration()) self.log(.migration);
        if (!visitor and self.merchant()) self.log(.merchant);
        if (!royal_visit and self.queen()) self.log(.queen);
        self.sample += dt;
        if (self.sample >= 1) {
            self.sample = @mod(self.sample, 1);
            std.mem.copyForwards(f32, self.history[0..59], self.history[1..]);
            self.history[59] = if (std.math.isFinite(rate)) @max(rate, 0) else 0;
        }
    }
    pub fn deliveries(self: *State, n: usize) void {
        if (self.order >= 20 or n == 0) return;
        self.order = @intCast(@min(20, self.order + n));
        if (self.order == 20) {
            self.reputation +|= 1;
            self.log(.order);
        }
    }
    pub fn upgradeCost(self: *const State) f32 {
        return @as(f32, @floatFromInt(self.studio + 1)) * @as(f32, if (self.merchant()) 100 else 125);
    }
    pub const Action = enum { buy, sell, upgrade, trade, royal };
    pub fn act(self: *State, action: Action, r: *Resources) bool {
        const price: f32 = @floatFromInt(self.market());
        switch (action) {
            .buy => {
                if (self.shares >= 10 or !r.spendHoney(price)) return false;
                if (self.shares == 0) {
                    self.averageCost = price;
                } else if (self.averageCost) |avg| {
                    self.averageCost = avg + (price - avg) / @as(f32, @floatFromInt(self.shares + 1));
                }
                self.shares += 1;
            },
            .sell => {
                if (self.shares == 0 or r.honeyCapacity - r.honey < price or !std.math.isFinite(r.honey)) return false;
                _ = r.addBonus(price);
                self.shares -= 1;
                if (self.shares == 0) self.averageCost = null;
            },
            .upgrade => {
                if (self.studio >= 3 or !r.spendHoney(self.upgradeCost())) return false;
                self.studio += 1;
                self.log(.studio);
            },
            .trade => {
                if (!self.merchant() or self.deal or !r.spendHoney(25)) return false;
                self.deal = true;
            },
            .royal => {
                if (!self.queen() or self.royal or self.order < 20) return false;
                self.royal = true;
                self.reputation +|= 1;
            },
        }
        return true;
    }
};

test "season rollover resets visitors and preserves studio and shares" {
    var a = State{ .seconds = 1199, .deal = true, .royal = true, .studio = 2, .shares = 1, .order = 20 };
    a.tick(1, 2);
    try std.testing.expectEqual(Season.spring, a.season());
    try std.testing.expect(!a.deal and !a.royal and a.order == 0 and a.studio == 2 and a.shares == 1);
    a.tick(15, 0);
    try std.testing.expect(a.migration());
    a.tick(50, 0);
    try std.testing.expect(!a.migration());
}

test "share trades use honey, never overflow storage or inflate delivery rate" {
    var a = State{};
    var r = Resources.init();
    r.honey = 100;
    try std.testing.expect(a.act(.buy, &r));
    a.tick(30, 0);
    r.honey = r.honeyCapacity;
    try std.testing.expect(!a.act(.sell, &r));
    r.honey = 60;
    try std.testing.expect(a.act(.sell, &r));
    try std.testing.expectEqual(@as(f32, 115), r.honey);
    try std.testing.expect(!a.act(.sell, &r));
    try std.testing.expectEqual(@as(f32, 0), r.honeyThisSecond);
}

test "seasonal contracts and royal rewards can only be earned once" {
    var a = State{ .seconds = 220 };
    var r = Resources.init();
    try std.testing.expect(!a.act(.royal, &r));
    a.deliveries(20);
    a.deliveries(50);
    try std.testing.expect(a.act(.royal, &r));
    try std.testing.expect(!a.act(.royal, &r));
    try std.testing.expectEqual(@as(u32, 2), a.reputation);
}

pub fn headline(e: Event) [:0]const u8 {
    return switch (e) {
        .spring => tr("Spring · Pollen count exceeds counting ability", "Primavera · Pólen demais para contar"),
        .summer => tr("Summer · Hive installs one very small fan", "Verão · Colmeia instala um miniventilador"),
        .autumn => tr("Autumn · Leaves announce plans to leave", "Outono · Folhas tiram férias coletivas"),
        .winter => tr("Winter · Six tiny socks per bee, please", "Inverno · Seis meias por abelha, por favor"),
        .migration => tr("Butterfly commute · Pollen refills 50% faster", "Migração · Reposição de pólen 50% mais rápida"),
        .merchant => tr("Beetle Bazaar · 20% off studio upgrades", "Bazar do Besouro · Estúdio com 20% de desconto"),
        .queen => tr("Royal visit · Show your contract in the paper", "Visita real · Mostre o contrato no jornal"),
        .order => tr("Contract complete · Neighbors send a thank-you buzz", "Contrato cumprido · Vizinhos agradecem"),
        .studio => tr("Studio expanded · The microphone is still sticky", "Estúdio ampliado · Microfone ainda grudento"),
        .award => tr("New discovery! The crowd goes mildly wild", "Nova descoberta! A plateia vibra com moderação"),
        .rainbow => tr("Rainbow flower spotted after the shower", "Flor arco-íris avistada após a chuva"),
        .guest => tr("Meadow guest · Someone small wants to say hello", "Visita no campo · Alguém pequeno quer dar um oi"),
        .hybrid => tr("Garden scoop · A new flower has sprouted", "Furo de reportagem · Nasceu uma flor nova"),
    };
}

pub fn now(io: std.Io) i64 {
    return @intCast(@divTrunc(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_s));
}

pub fn offlineReward(rate: f32, away: i64, occupied: bool) f32 {
    if (!occupied or away < 60 or !std.math.isFinite(rate) or rate <= 0) return 0;
    const seconds: f32 = @floatFromInt(@min(3600, away));
    return @min(std.math.floatMax(f32), rate * 0.1 * seconds);
}

test "return edition never pays for clock reversal, empty hives or time over an hour" {
    try std.testing.expectEqual(@as(f32, 0), offlineReward(10, -1, true));
    try std.testing.expectEqual(@as(f32, 0), offlineReward(10, 59, true));
    try std.testing.expectEqual(@as(f32, 0), offlineReward(10, 3600, false));
    try std.testing.expectEqual(@as(f32, 60), offlineReward(10, 60, true));
    try std.testing.expectEqual(@as(f32, 3600), offlineReward(10, 999999, true));
}

test "studio upgrade cap and merchant deal survive invalid repeat purchases" {
    var a = State{};
    var r = Resources.init();
    r.honey = 2000;
    try std.testing.expect(!a.act(.trade, &r));
    for (0..3) |_| try std.testing.expect(a.act(.upgrade, &r));
    try std.testing.expect(!a.act(.upgrade, &r));
    a.tick(100, 0);
    try std.testing.expect(a.act(.trade, &r));
    try std.testing.expect(!a.act(.trade, &r));
    try std.testing.expectApproxEqAbs(@as(f32, 1.30), a.factor(), 0.0001);
    try std.testing.expectEqual(@as(f32, 1225), r.honey);
}

test "temporary beetle sale only discounts studio purchases during the visit" {
    var a = State{ .seconds = 94 };
    try std.testing.expectEqual(@as(f32, 125), a.upgradeCost());
    a.tick(1, 0);
    try std.testing.expectEqual(@as(f32, 100), a.upgradeCost());
    a.tick(60, 0);
    try std.testing.expectEqual(@as(f32, 125), a.upgradeCost());
}

test "share basis tracks buys, survives partial sales and never guesses legacy prices" {
    var a: State = .{};
    var r = Resources.init();
    try std.testing.expect(a.act(.buy, &r));
    a.seconds = 30;
    try std.testing.expect(a.act(.buy, &r));
    try std.testing.expectEqual(@as(f32, 47.5), a.averageCost.?);
    try std.testing.expect(a.act(.sell, &r));
    try std.testing.expectEqual(@as(f32, 47.5), a.averageCost.?);
    try std.testing.expect(a.act(.sell, &r));
    try std.testing.expect(a.averageCost == null);
    a.shares = 1;
    try std.testing.expect(a.act(.buy, &r));
    try std.testing.expect(a.averageCost == null);
}
