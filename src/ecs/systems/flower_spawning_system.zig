const std = @import("std");
const rl = @import("raylib");
const World = @import("../world.zig").World;
const components = @import("../components.zig");
const utils = @import("../../utils.zig");
const textures = @import("../../textures.zig");
const Flowers = textures.Flowers;
const spawners = @import("../../spawners.zig");
const meadow_plan = @import("../../meadow_plan.zig");

var emptyCellTimer: f32 = 0;
// The meadow re-seeds itself fairly briskly so bees rarely run out of targets —
// idle progression is bottlenecked by ripe pollen, so keeping flowers plentiful
// is what makes buying more bees actually pay off.
const EMPTY_CELL_CHECK_INTERVAL: f32 = 2.0;
// Spawn rolls per check scale with the meadow so Grid Rings actually raise
// flower supply (a flat rate capped the field at ~25 flowers, whatever the
// size). 17x17 = 289 cells -> 2 rolls; 37x37 (10 rings) -> 9.
const SPAWN_ROLLS_PER_CELL: f32 = 0.0065;

pub fn update(
    world: *World,
    deltaTime: f32,
    gridOffset: rl.Vector2,
    gridScale: f32,
    gridWidth: usize,
    gridHeight: usize,
    texturesRef: anytype,
    calendar: ?*@import("../../almanac.zig").State,
) !void {
    _ = gridOffset;
    _ = gridScale;

    emptyCellTimer += deltaTime;
    if (emptyCellTimer >= EMPTY_CELL_CHECK_INTERVAL) {
        emptyCellTimer = 0;
        const cells: f32 = @floatFromInt(gridWidth * gridHeight);
        const rolls: usize = @intFromFloat(@max(1.0, @ceil(cells * SPAWN_ROLLS_PER_CELL)));
        for (0..rolls) |_| {
            try trySpawnFlowerInEmptyCell(world, gridWidth, gridHeight, texturesRef, calendar);
        }
        // One extra roll aimed at the plan: nature fills the blueprint too,
        // just slower than gardeners.
        if (meadow_plan.count() > 0) try trySpawnOnPlannedGap(world, gridWidth, gridHeight, texturesRef);
    }
}

fn spawnAt(world: *World, gridI: usize, gridJ: usize, flowerType: Flowers, texturesRef: anytype) !void {
    const flowerTexture = texturesRef.getFlowerTexture(flowerType);
    const flowerEntity = try world.createEntity();
    try world.addGridPosition(flowerEntity, components.GridPosition.init(@floatFromInt(gridI), @floatFromInt(gridJ)));
    try world.addSprite(flowerEntity, components.Sprite.init(flowerTexture, 32, 32, 2));
    try world.addFlowerGrowth(flowerEntity, components.FlowerGrowth.init(textures.flowersToFlowerType(flowerType)));
    try world.addLifespan(flowerEntity, components.Lifespan.init(spawners.newFlowerLifespan(textures.flowersToFlowerType(flowerType))));
    world.registerFlowerAtGrid(@intCast(gridI), @intCast(gridJ), flowerEntity);
    _ = try spawners.tryMergeSuperFlower(world, @intCast(gridI), @intCast(gridJ));
}

/// Pick a random planned, empty cell and sprout its planned type there.
fn trySpawnOnPlannedGap(world: *World, gridWidth: usize, gridHeight: usize, texturesRef: anytype) !void {
    var gaps: [meadow_plan.CELLS]u32 = undefined;
    var n: usize = 0;
    for (0..@min(gridHeight, meadow_plan.MAX)) |j| {
        for (0..@min(gridWidth, meadow_plan.MAX)) |i| {
            if (meadow_plan.get(@intCast(i), @intCast(j)) == null) continue;
            if (world.hasFlowerAtGrid(@intCast(i), @intCast(j))) continue;
            gaps[n] = @intCast(j * meadow_plan.MAX + i);
            n += 1;
        }
    }
    if (n == 0) return;
    const pick = gaps[@intCast(rl.getRandomValue(0, @intCast(n - 1)))];
    const i: usize = pick % meadow_plan.MAX;
    const j: usize = pick / meadow_plan.MAX;
    const planned = meadow_plan.get(@intCast(i), @intCast(j)) orelse return;
    try spawnAt(world, i, j, spawners.flowerTypeToFlowers(planned), texturesRef);
}

fn getRandomFlowerType() Flowers {
    return @enumFromInt(rl.getRandomValue(0, Flowers.count - 1));
}

fn parent(world: *World, x: i32, y: i32) ?Flowers {
    const entity = world.getFlowerAtGrid(x, y) orelse return null;
    const growth = world.getFlowerGrowth(entity) orelse return null;
    return if (growth.isRotten) null else growth.flowerType;
}

fn cross(left: ?Flowers, right: ?Flowers) ?Flowers {
    const other = if (left == .tulip) right else if (right == .tulip) left else return null;
    if (other == .rose) return .pink_tulip;
    if (other == .poppy) return .red_tulip;
    return null;
}

fn trySpawnFlowerInEmptyCell(world: *World, gridWidth: usize, gridHeight: usize, texturesRef: anytype, calendar: ?*@import("../../almanac.zig").State) !void {
    const centerX: usize = (gridWidth - 1) / 2;
    const centerY: usize = (gridHeight - 1) / 2;

    var attempts: usize = 0;
    while (attempts < 5) : (attempts += 1) {
        const gridI: usize = @intCast(rl.getRandomValue(0, @intCast(gridWidth - 1)));
        const gridJ: usize = @intCast(rl.getRandomValue(0, @intCast(gridHeight - 1)));

        if (gridI == centerX and gridJ == centerY) continue;

        if (!world.hasFlowerAtGrid(@intCast(gridI), @intCast(gridJ))) {
            if (rl.getRandomValue(1, 100) <= 55) {
                const x: i32 = @intCast(gridI);
                const y: i32 = @intCast(gridJ);
                const planned = meadow_plan.get(x, y);
                const hybrid = if (planned != null) null else cross(parent(world, x - 1, y), parent(world, x + 1, y)) orelse cross(parent(world, x, y - 1), parent(world, x, y + 1));
                try spawnAt(world, gridI, gridJ, planned orelse hybrid orelse getRandomFlowerType(), texturesRef);
                if (hybrid != null) if (calendar) |a| a.log(.hybrid);
                return;
            }
        }
    }
}

test "tulip hybrids accept either orientation and require a matching neighbor" {
    try std.testing.expectEqual(Flowers.pink_tulip, cross(.rose, .tulip).?);
    try std.testing.expectEqual(Flowers.red_tulip, cross(.tulip, .poppy).?);
    try std.testing.expect(cross(.rose, .poppy) == null and cross(.tulip, null) == null);
}

test "queued species waits for clearing, regrows and persists until erased" {
    const lifespan = @import("lifespan_system.zig");
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    const atlas = std.mem.zeroes(textures.Textures);
    meadow_plan.reset();
    defer meadow_plan.reset();
    const id = try spawners.spawnFlower(&world, &atlas, .tulip, 2, 3);
    meadow_plan.set(2, 3, .iris);
    try trySpawnOnPlannedGap(&world, 8, 8, &atlas);
    try std.testing.expectEqual(id, world.getFlowerAtGrid(2, 3).?);
    const growth = world.getFlowerGrowth(id).?;
    growth.state = 4;
    lifespan.rotFlower(&world, id, growth, world.getLifespan(id).?);
    try trySpawnOnPlannedGap(&world, 8, 8, &atlas);
    try std.testing.expectEqual(id, world.getFlowerAtGrid(2, 3).?);
    try lifespan.removeFlower(&world, id);
    try trySpawnOnPlannedGap(&world, 8, 8, &atlas);
    const replacement = world.getFlowerAtGrid(2, 3).?;
    try std.testing.expectEqual(Flowers.iris, world.getFlowerGrowth(replacement).?.flowerType);
    try std.testing.expectEqual(Flowers.iris, meadow_plan.get(2, 3).?);
    meadow_plan.set(2, 3, null);
    try std.testing.expectEqual(replacement, world.getFlowerAtGrid(2, 3).?);
    try lifespan.removeFlower(&world, replacement);
    try trySpawnOnPlannedGap(&world, 8, 8, &atlas);
    try std.testing.expect(!world.hasFlowerAtGrid(2, 3));
}
