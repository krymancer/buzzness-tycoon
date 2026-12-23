//! New flowers are found by planting. Lay out the right pattern and the
//! empty tiles in it have a chance to grow a species the player has never
//! seen. Every flower in a pattern has to be painted: wild ones only count
//! once the player brushes over them, so a busy meadow never solves a
//! recipe on its own.

const std = @import("std");
const rl = @import("raylib");
const World = @import("ecs/world.zig").World;
const components = @import("ecs/components.zig");
const meadow_plan = @import("meadow_plan.zig");
const Resources = @import("resources.zig").Resources;
const FlowerType = components.FlowerType;

pub const Known = std.EnumSet(FlowerType);
/// What every colony can plant from the first minute.
pub const starters = Known.initMany(&.{ .rose, .tulip });

pub const Recipe = struct {
    flower: FlowerType,
    /// One letter per tile. `+` is where the new flower grows, `.` can hold
    /// anything.
    rows: []const []const u8,
    /// Price of the first hint. The second costs twice as much, the third
    /// three times.
    hint: f32,

    pub fn width(self: Recipe) usize {
        return self.rows[0].len;
    }
    pub fn height(self: Recipe) usize {
        return self.rows.len;
    }
};

/// In the order they can be found: each one only needs the ones before it.
pub const recipes = [_]Recipe{
    .{ .flower = .dandelion, .hint = 15, .rows = &.{
        "R+",
        "+R",
    } },
    .{ .flower = .pink_tulip, .hint = 40, .rows = &.{
        "R+T",
        "R+T",
    } },
    .{ .flower = .poppy, .hint = 80, .rows = &.{
        "R+R",
        "+T+",
        "R+R",
    } },
    .{ .flower = .red_tulip, .hint = 300, .rows = &.{
        "TOT",
        "O+O",
        "TOT",
    } },
    .{ .flower = .hyacinth, .hint = 1200, .rows = &.{
        "..P..",
        ".D+D.",
        "P+P+P",
        ".D+D.",
        "..P..",
    } },
    .{ .flower = .iris, .hint = 5000, .rows = &.{
        "..H..H..",
        ".E....E.",
        "H..PP..H",
        "..P++P..",
        "..P++P..",
        "H..PP..H",
        ".E....E.",
        "..H..H..",
    } },
};

/// Palette order: the starters, then the recipes.
pub const order = [_]FlowerType{ .rose, .tulip } ++ blk: {
    var list: [recipes.len]FlowerType = undefined;
    for (recipes, 0..) |r, i| list[i] = r.flower;
    break :blk list;
};

fn species(letter: u8) ?FlowerType {
    return switch (letter) {
        'R' => .rose,
        'T' => .tulip,
        'D' => .dandelion,
        'P' => .pink_tulip,
        'O' => .poppy,
        'H' => .hyacinth,
        'E' => .red_tulip,
        else => null,
    };
}

pub fn recipeFor(flower: FlowerType) ?*const Recipe {
    for (&recipes) |*r| if (r.flower == flower) return r;
    return null;
}

// ---- What the player knows ---------------------------------------------------

pub const MAX_HINTS: u8 = 3;
pub var known: Known = starters;
pub var hints: [FlowerType.count]u8 = @splat(0);

pub fn isKnown(flower: FlowerType) bool {
    return known.contains(flower);
}

/// A new colony starts over. Ascending keeps everything.
pub fn reset() void {
    known = starters;
    hints = @splat(0);
    forget();
}

/// Drop what was seen on the meadow. The next look finds it again.
pub fn forget() void {
    for (spots[0..spotCount]) |s| sprouts[s.cell] = NONE;
    spotCount = 0;
    lookIn = 0;
    found = null;
}

pub fn restore(bits: u8, bought: [FlowerType.count]u8) void {
    reset();
    for (std.enums.values(FlowerType)) |f| {
        if (bits & bit(f) != 0) known.insert(f);
    }
    for (&hints, bought) |*h, b| h.* = @min(MAX_HINTS, b);
}

pub fn mask() u8 {
    var m: u8 = 0;
    var it = known.iterator();
    while (it.next()) |f| m |= bit(f);
    return m;
}

fn bit(f: FlowerType) u8 {
    return @as(u8, 1) << @intCast(@intFromEnum(f));
}

/// Price of the next hint, or null when there is nothing left to tell.
pub fn hintCost(flower: FlowerType) ?f32 {
    const r = recipeFor(flower) orelse return null;
    const had = hints[@intFromEnum(flower)];
    if (isKnown(flower) or had >= MAX_HINTS) return null;
    return r.hint * @as(f32, @floatFromInt(had + 1));
}

pub fn buyHint(flower: FlowerType, resources: *Resources) bool {
    const cost = hintCost(flower) orelse return false;
    if (!resources.spendHoney(cost)) return false;
    hints[@intFromEnum(flower)] += 1;
    return true;
}

pub const Clue = union(enum) { hidden, blank, sprout, flower: FlowerType };

/// How much of a tile the handbook shows. The first hint names the flowers,
/// the second fills in half the board, the third finishes it.
pub fn clue(r: *const Recipe, x: usize, y: usize) Clue {
    const seen = if (isKnown(r.flower)) MAX_HINTS else hints[@intFromEnum(r.flower)];
    const letter = r.rows[y][x];
    if (seen < 2) return .hidden;
    if (letter == '+') return .sprout;
    if (species(letter)) |f| return if (seen >= 3 or (x + y) % 2 == 0) .{ .flower = f } else .hidden;
    return if (seen >= 3) .blank else .hidden;
}

/// The species a recipe asks for.
pub fn ingredients(r: *const Recipe) Known {
    var set = Known.initEmpty();
    for (r.rows) |row| for (row) |letter| if (species(letter)) |f| set.insert(f);
    return set;
}

// ---- Finding patterns on the meadow --------------------------------------------

const Piece = struct { x: i32, y: i32, flower: FlowerType };
const Shape = struct { recipe: usize, need: []const Piece, grow: []const [2]i32 };

/// Letter at (x, y) after turning and mirroring the recipe.
fn letterAt(comptime r: Recipe, comptime turn: u3, x: usize, y: usize) u8 {
    const w = r.width();
    const h = r.height();
    const sx = if (turn & 4 != 0) y else x;
    const sy = if (turn & 4 != 0) x else y;
    return r.rows[if (turn & 2 != 0) h - 1 - sy else sy][if (turn & 1 != 0) w - 1 - sx else sx];
}

fn sameShape(comptime r: Recipe, comptime a: u3, comptime b: u3) bool {
    const tall = r.width() != r.height();
    if (tall and (a & 4) != (b & 4)) return false;
    const w = if (a & 4 != 0) r.height() else r.width();
    const h = if (a & 4 != 0) r.width() else r.height();
    for (0..h) |y| for (0..w) |x| {
        if (letterAt(r, a, x, y) != letterAt(r, b, x, y)) return false;
    };
    return true;
}

/// Every recipe in each direction that looks different. The meadow is seen at
/// an angle, so nobody should have to guess which way is up.
const shapes = blk: {
    @setEvalBranchQuota(200_000);
    var list: []const Shape = &.{};
    for (recipes, 0..) |r, i| {
        turns: for (0..8) |t| {
            for (0..t) |before| if (sameShape(r, t, before)) continue :turns;
            const w = if (t & 4 != 0) r.height() else r.width();
            const h = if (t & 4 != 0) r.width() else r.height();
            var need: []const Piece = &.{};
            var grow: []const [2]i32 = &.{};
            for (0..h) |y| for (0..w) |x| {
                const letter = letterAt(r, t, x, y);
                if (letter == '+') grow = grow ++ [_][2]i32{.{ x, y }};
                if (species(letter)) |f| need = need ++ [_]Piece{.{ .x = x, .y = y, .flower = f }};
            };
            list = list ++ [_]Shape{.{ .recipe = i, .need = need, .grow = grow }};
        }
    }
    break :blk list;
};

const NONE: u8 = 255;
const MAX = meadow_plan.MAX;
const CELLS = meadow_plan.CELLS;
const Spot = struct { cell: u16, flower: FlowerType };

/// Living flowers standing on a tile painted with the same species.
var painted: [CELLS]u8 = @splat(NONE);
var paintedCells: [CELLS]u16 = undefined;
/// Species waiting on each empty tile of a finished pattern.
var sprouts: [CELLS]u8 = @splat(NONE);
var spots: [256]Spot = undefined;
var spotCount: usize = 0;

pub fn active() []const Spot {
    return spots[0..spotCount];
}

pub fn sproutAt(x: i32, y: i32) ?FlowerType {
    if (x < 0 or y < 0 or x >= MAX or y >= MAX) return null;
    const v = sprouts[@intCast(y * @as(i32, MAX) + x)];
    return if (v == NONE) null else @enumFromInt(v);
}

pub fn look(world: *World, w: usize, h: usize) void {
    for (spots[0..spotCount]) |s| sprouts[s.cell] = NONE;
    spotCount = 0;
    if (meadow_plan.count() == 0) return;

    @memset(&painted, NONE);
    var n: usize = 0;
    for (0..@min(h, MAX)) |y| for (0..@min(w, MAX)) |x| {
        const i = y * MAX + x;
        const planned = meadow_plan.at(i) orelse continue;
        const entity = world.getFlowerAtGrid(@intCast(x), @intCast(y)) orelse continue;
        const growth = world.getFlowerGrowth(entity) orelse continue;
        if (growth.isRotten or growth.flowerType != planned) continue;
        painted[i] = @intFromEnum(planned);
        paintedCells[n] = @intCast(i);
        n += 1;
    };

    for (shapes) |shape| {
        const first = shape.need[0];
        cells: for (paintedCells[0..n]) |cell| {
            if (painted[cell] != @intFromEnum(first.flower)) continue;
            const ox = @as(i32, @intCast(cell % MAX)) - first.x;
            const oy = @as(i32, @intCast(cell / MAX)) - first.y;
            for (shape.need[1..]) |p| {
                const x = ox + p.x;
                const y = oy + p.y;
                if (x < 0 or y < 0 or x >= w or y >= h) continue :cells;
                if (painted[@intCast(y * @as(i32, MAX) + x)] != @intFromEnum(p.flower)) continue :cells;
            }
            for (shape.grow) |g| offer(world, w, h, ox + g[0], oy + g[1], recipes[shape.recipe].flower);
        }
    }
}

fn free(world: *World, w: usize, h: usize, x: i32, y: i32) bool {
    if (x < 0 or y < 0 or x >= w or y >= h) return false;
    if (x == (w - 1) / 2 and y == (h - 1) / 2) return false;
    return meadow_plan.get(x, y) == null and !world.hasFlowerAtGrid(x, y);
}

fn offer(world: *World, w: usize, h: usize, x: i32, y: i32, flower: FlowerType) void {
    if (!free(world, w, h, x, y)) return;
    const cell: usize = @intCast(y * @as(i32, MAX) + x);
    if (sprouts[cell] == NONE) {
        if (spotCount == spots.len) return;
        spots[spotCount] = .{ .cell = @intCast(cell), .flower = flower };
        spotCount += 1;
    } else {
        // Two patterns share the tile. Something new always wins.
        if (isKnown(flower) or !isKnown(@enumFromInt(sprouts[cell]))) return;
        for (spots[0..spotCount]) |*s| {
            if (s.cell == cell) s.flower = flower;
        }
    }
    sprouts[cell] = @intFromEnum(flower);
}

// ---- Growing ---------------------------------------------------------------------

const LOOK_EVERY: f32 = 0.5;
/// A finished pattern gets a roll every three seconds, so a new flower takes
/// about fifteen on average. The parents live for at least a minute.
const ROLL_EVERY: f32 = 3;
const ROLL_CHANCE: i32 = 20;
var lookIn: f32 = 0;
var rollIn: f32 = ROLL_EVERY;

pub const Found = struct { flower: FlowerType, x: i32, y: i32 };
var found: ?Found = null;

pub fn takeFound() ?Found {
    defer found = null;
    return found;
}

/// Watch the meadow. Returns the tile where an unknown flower comes up now.
pub fn tick(world: *World, dt: f32, w: usize, h: usize) ?Found {
    lookIn -= dt;
    if (lookIn <= 0) {
        lookIn = LOOK_EVERY;
        look(world, w, h);
    }
    rollIn -= dt;
    if (rollIn > 0) return null;
    rollIn = ROLL_EVERY;
    var fresh: [spots.len]Spot = undefined;
    var n: usize = 0;
    for (active()) |s| if (!isKnown(s.flower)) {
        fresh[n] = s;
        n += 1;
    };
    if (n == 0 or rl.getRandomValue(1, 100) > ROLL_CHANCE) return null;
    const s = fresh[@intCast(rl.getRandomValue(0, @intCast(n - 1)))];
    const x: i32 = @intCast(s.cell % MAX);
    const y: i32 = @intCast(s.cell / MAX);
    if (!free(world, w, h, x, y)) return null;
    return .{ .flower = s.flower, .x = x, .y = y };
}

/// What comes up on an empty tile when the wind or a gardener seeds it.
/// Callers register the flower themselves, then report it with `grown`.
pub fn seed(world: *World, x: i32, y: i32) FlowerType {
    return meadow_plan.get(x, y) orelse sproutAt(x, y) orelse wild(world, x, y);
}

pub fn grown(flower: FlowerType, x: i32, y: i32) void {
    if (isKnown(flower)) return;
    known.insert(flower);
    found = .{ .flower = flower, .x = x, .y = y };
}

/// Any species the player has already met.
pub fn wild(world: *World, x: i32, y: i32) FlowerType {
    const n = known.count();
    const i: usize = @intCast(rl.getRandomValue(0, @intCast(n - 1)));
    // With only a few species around, chance would square up SUPER flowers
    // all over the meadow. Those are for the player to plant.
    if (n < FlowerType.count and squares(world, x, y, nth(i))) return nth((i + 1) % n);
    return nth(i);
}

fn nth(i: usize) FlowerType {
    var it = known.iterator();
    for (0..i) |_| _ = it.next();
    return it.next().?;
}

fn squares(world: *World, x: i32, y: i32, flower: FlowerType) bool {
    for ([_]i32{ -1, 1 }) |dx| for ([_]i32{ -1, 1 }) |dy| {
        if (is(world, x + dx, y, flower) and is(world, x, y + dy, flower) and is(world, x + dx, y + dy, flower)) return true;
    };
    return false;
}

fn is(world: *World, x: i32, y: i32, flower: FlowerType) bool {
    const entity = world.getFlowerAtGrid(x, y) orelse return false;
    const growth = world.getFlowerGrowth(entity) orelse return false;
    return !growth.isRotten and !growth.isSuper and growth.flowerType == flower;
}

// ---- Tests -------------------------------------------------------------------------

fn testPaint(world: *World, r: *const Recipe, x: i32, y: i32) !void {
    for (r.rows, 0..) |row, j| for (row, 0..) |letter, i| {
        const f = species(letter) orelse continue;
        try testFlower(world, f, x + @as(i32, @intCast(i)), y + @as(i32, @intCast(j)));
        meadow_plan.set(x + @as(i32, @intCast(i)), y + @as(i32, @intCast(j)), f);
    };
}

fn testFlower(world: *World, f: FlowerType, x: i32, y: i32) !void {
    const e = try world.createEntity();
    try world.addGridPosition(e, components.GridPosition.init(@floatFromInt(x), @floatFromInt(y)));
    try world.addFlowerGrowth(e, components.FlowerGrowth.init(f));
    world.registerFlowerAtGrid(x, y, e);
}

fn testClear() void {
    meadow_plan.reset();
    reset();
}

test "each recipe only asks for flowers that can already be found, and none plants a SUPER square" {
    var have = starters;
    for (&recipes) |*r| {
        try std.testing.expect(ingredients(r).subsetOf(have));
        have.insert(r.flower);
        for (r.rows) |row| try std.testing.expectEqual(r.width(), row.len);
        for (0..r.height() - 1) |y| for (0..r.width() - 1) |x| {
            const a = species(r.rows[y][x]) orelse continue;
            const square = a == species(r.rows[y][x + 1]) and a == species(r.rows[y + 1][x]) and a == species(r.rows[y + 1][x + 1]);
            try std.testing.expect(!square);
        };
    }
    try std.testing.expectEqual(@as(usize, FlowerType.count), have.count());
}

test "a painted pattern offers its own flower and nothing else, right next to the hive too" {
    for (&recipes) |*r| {
        testClear();
        defer testClear();
        var world = World.init(std.testing.allocator);
        defer world.deinit();
        try testPaint(&world, r, 0, 0);
        look(&world, 17, 17);
        var grow: usize = 0;
        for (r.rows, 0..) |row, y| for (row, 0..) |letter, x| {
            const got = sproutAt(@intCast(x), @intCast(y));
            if (letter == '+') {
                grow += 1;
                try std.testing.expectEqual(r.flower, got.?);
            }
        };
        try std.testing.expect(grow > 0 and active().len >= grow);
    }
}

test "a pattern works turned on its side, needs every flower painted and pauses when one wilts" {
    testClear();
    defer testClear();
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    // Pink tulips, lying down: roses above, tulips below.
    for ([_]i32{ 3, 4 }) |x| {
        try testFlower(&world, .rose, x, 2);
        try testFlower(&world, .tulip, x, 4);
    }
    look(&world, 17, 17);
    try std.testing.expectEqual(@as(usize, 0), active().len);
    for ([_]i32{ 3, 4 }) |x| {
        meadow_plan.set(x, 2, .rose);
        meadow_plan.set(x, 4, .tulip);
    }
    look(&world, 17, 17);
    try std.testing.expectEqual(FlowerType.pink_tulip, sproutAt(3, 3).?);
    try std.testing.expectEqual(@as(usize, 2), active().len);
    // A tile with a flower or a plan of its own is taken. The other still works.
    try testFlower(&world, .rose, 3, 3);
    look(&world, 17, 17);
    try std.testing.expect(sproutAt(3, 3) == null and sproutAt(4, 3) == .pink_tulip);
    world.getFlowerGrowth(world.getFlowerAtGrid(4, 4).?).?.isRotten = true;
    look(&world, 17, 17);
    try std.testing.expect(sproutAt(4, 3) == null);
}

test "an unfinished pattern stays quiet and the hive tile never sprouts" {
    testClear();
    defer testClear();
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    try testPaint(&world, recipeFor(.red_tulip).?, 7, 7);
    look(&world, 17, 17);
    try std.testing.expectEqual(@as(usize, 0), active().len);
    look(&world, 21, 21);
    try std.testing.expectEqual(FlowerType.red_tulip, sproutAt(8, 8).?);
    meadow_plan.set(7, 8, null);
    look(&world, 21, 21);
    try std.testing.expectEqual(@as(usize, 0), active().len);
}

test "a finished pattern grows its flower before the parents wilt, once" {
    testClear();
    defer testClear();
    var slow: usize = 0;
    for (0..40) |i| {
        reset();
        rl.setRandomSeed(@intCast(i + 1));
        var world = World.init(std.testing.allocator);
        defer world.deinit();
        meadow_plan.reset();
        try testPaint(&world, recipeFor(.dandelion).?, 2, 2);
        var t: f32 = 0;
        const got = while (t < 60) : (t += 0.1) {
            if (tick(&world, 0.1, 17, 17)) |f| break f;
        } else {
            slow += 1;
            continue;
        };
        try std.testing.expectEqual(FlowerType.dandelion, got.flower);
        grown(got.flower, got.x, got.y);
        try std.testing.expect(isKnown(.dandelion) and takeFound() != null and takeFound() == null);
        grown(got.flower, got.x, got.y);
        try std.testing.expect(takeFound() == null);
        for (0..600) |_| try std.testing.expect(tick(&world, 0.1, 17, 17) == null);
    }
    try std.testing.expect(slow <= 3);
}

test "wild flowers are ones the player has met and never square up while few are known" {
    testClear();
    defer testClear();
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    try testFlower(&world, .rose, 2, 2);
    try testFlower(&world, .rose, 3, 2);
    try testFlower(&world, .rose, 2, 3);
    for (0..60) |_| {
        try std.testing.expectEqual(FlowerType.tulip, seed(&world, 3, 3));
        try std.testing.expect(starters.contains(seed(&world, 9, 9)));
    }
}

test "hints cost more each time, open the board in steps and stop once the flower is known" {
    testClear();
    defer testClear();
    var r = Resources.init();
    r.honey = 100;
    const recipe = recipeFor(.dandelion).?;
    try std.testing.expect(clue(recipe, 0, 0) == .hidden);
    try std.testing.expect(buyHint(.dandelion, &r) and clue(recipe, 1, 0) == .hidden);
    try std.testing.expect(buyHint(.dandelion, &r) and clue(recipe, 1, 0) == .sprout);
    try std.testing.expect(buyHint(.dandelion, &r) and !buyHint(.dandelion, &r));
    try std.testing.expectEqual(@as(f32, 10), r.honey);
    try std.testing.expectEqual(FlowerType.rose, clue(recipe, 1, 1).flower);
    try std.testing.expect(!buyHint(.pink_tulip, &r) and hints[@intFromEnum(FlowerType.pink_tulip)] == 0);
    known.insert(.iris);
    try std.testing.expect(hintCost(.iris) == null and hintCost(.rose) == null);
}

test "what the player knows survives a round trip and always includes the starters" {
    testClear();
    defer testClear();
    known.insert(.poppy);
    hints[2] = 2;
    const m = mask();
    const h = hints;
    reset();
    restore(m, h);
    try std.testing.expect(isKnown(.poppy) and !isKnown(.iris) and hints[2] == 2);
    restore(0, @splat(9));
    try std.testing.expect(known.eql(starters) and hints[0] == MAX_HINTS);
}
