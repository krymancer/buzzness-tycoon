const rl = @import("raylib");
const std = @import("std");
const World = @import("../world.zig").World;
const components = @import("../components.zig");

/// Chance a mature flower withers in place instead of vanishing when its
/// lifespan ends. Rotten flowers block the cell until the player clears them.
pub const ROT_CHANCE_PERCENT: i32 = 60;

/// Live rot chance; lowered by the Hardy Blooms tree node.
pub var rotChancePercent: i32 = ROT_CHANCE_PERCENT;
/// Flat per-level step of Hardy Blooms. The node's max level is exactly the
/// level where rot reaches 0%, so it never sells a level that changes
/// nothing (#70) — the old x0.85 decay crawled from 1% to 1% forever.
pub const ROT_CHANCE_STEP_PERCENT: i32 = 10;
pub const HARDY_BLOOMS_MAX_LEVEL: u16 = @intCast(@divExact(ROT_CHANCE_PERCENT, ROT_CHANCE_STEP_PERCENT));

pub fn rotChanceForLevel(level: u16) i32 {
    return @max(0, ROT_CHANCE_PERCENT - ROT_CHANCE_STEP_PERCENT * @as(i32, level));
}

/// Age the flowers. (Bees age in bees.Store.age, and only when mortal.)
pub fn update(world: *World, deltaTime: f32) !void {
    var iter = world.iterateLifespans();

    while (iter.next()) |entity| {
        if (world.getLifespan(entity)) |lifespan| {
            lifespan.timeAlive += deltaTime;
            lifespan.totalTimeAlive += deltaTime;

            if (lifespan.isDead()) {
                // Dying FLOWER: immature ones get more time; mature ones
                // either wither in place (rot) or are cleared.
                if (world.getFlowerGrowth(entity)) |growth| {
                    if (growth.state < 4) {
                        lifespan.timeAlive = 0;
                        lifespan.totalTimeAlive = lifespan.timeSpan * 0.5; // Reset to halfway
                        continue;
                    }
                    if (!growth.isRotten and rl.getRandomValue(1, 100) <= rotChancePercent) {
                        rotFlower(world, entity, growth, lifespan);
                        continue;
                    }
                    try removeFlower(world, entity);
                    continue;
                }

                try world.destroyEntity(entity);
            }
        }
    }
}

/// Wither a mature flower in place: no pollen, no further aging, cell stays
/// occupied. Cleared by the player (see game.zig) via removeFlower.
pub fn rotFlower(world: *World, entity: u32, growth: *components.FlowerGrowth, lifespan: *components.Lifespan) void {
    growth.isRotten = true;
    world.markFlowersDirty();
    growth.hasPollen = false;
    // Park the lifespan so isDead() stays false forever.
    lifespan.timeAlive = 0;
    lifespan.totalTimeAlive = 0;
    lifespan.timeSpan = std.math.floatMax(f32);
    world.clearFlowerTargetCount(entity);
}

/// Fully remove a flower: bee targets, grid registry (all 4 cells for a
/// SUPER flower) and the entity itself.
pub fn removeFlower(world: *World, entity: u32) !void {
    // Two bees can clear the same flower in one frame; it is only freed at the end of it.
    if (std.mem.indexOfScalar(u32, world.entitiesToDestroy.items, entity) != null) return;
    world.clearFlowerTargetCount(entity);
    if (world.getFlowerGrowth(entity)) |growth| {
        if (world.getGridPosition(entity)) |gridPos| {
            const gridX: i32 = @intFromFloat(@floor(gridPos.x));
            const gridY: i32 = @intFromFloat(@floor(gridPos.y));
            world.unregisterFlowerAtGrid(gridX, gridY);
            if (growth.isSuper) {
                world.unregisterFlowerAtGrid(gridX + 1, gridY);
                world.unregisterFlowerAtGrid(gridX, gridY + 1);
                world.unregisterFlowerAtGrid(gridX + 1, gridY + 1);
            }
        }
    }
    try world.destroyEntity(entity);
}

fn addTestFlower(world: *World, flowerType: components.FlowerType, gridX: i32, gridY: i32) !u32 {
    const entity = try world.createEntity();
    try world.addGridPosition(entity, components.GridPosition.init(@floatFromInt(gridX), @floatFromInt(gridY)));
    try world.addFlowerGrowth(entity, components.FlowerGrowth.init(flowerType));
    try world.addLifespan(entity, components.Lifespan.init(100));
    world.registerFlowerAtGrid(gridX, gridY, entity);
    return entity;
}

test "removing a flower twice in one frame frees its id once and clears its cell" {
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    const entity = try addTestFlower(&world, .rose, 2, 3);
    try removeFlower(&world, entity);
    try removeFlower(&world, entity);
    try world.processDestroyQueue();
    try std.testing.expectEqual(@as(usize, 1), world.entityManager.freeList.items.len);
    try std.testing.expect(!world.hasFlowerAtGrid(2, 3));

    // The next two flowers get ids of their own, so both cells clear again.
    const a = try addTestFlower(&world, .rose, 4, 4);
    const b = try addTestFlower(&world, .rose, 5, 5);
    try std.testing.expect(a != b);
    try removeFlower(&world, a);
    try removeFlower(&world, b);
    try world.processDestroyQueue();
    try std.testing.expect(!world.hasFlowerAtGrid(4, 4));
    try std.testing.expect(!world.hasFlowerAtGrid(5, 5));
}

test "two flowers stacked on one cell can both be removed" {
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    const under = try addTestFlower(&world, .rose, 2, 3);
    const top = try addTestFlower(&world, .tulip, 2, 3);
    try removeFlower(&world, top);
    try removeFlower(&world, under);
    try world.processDestroyQueue();
    try std.testing.expect(world.getFlowerGrowth(under) == null);
    try std.testing.expect(world.getFlowerGrowth(top) == null);
    try std.testing.expect(!world.hasFlowerAtGrid(2, 3));
}

test "removing a flower absorbed into a SUPER flower keeps the SUPER's four cells" {
    const spawners = @import("../../spawners.zig");
    spawners.superFlowersUnlocked = true;
    defer spawners.superFlowersUnlocked = false;
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    const keeper = try addTestFlower(&world, .rose, 2, 2);
    _ = try addTestFlower(&world, .rose, 3, 2);
    _ = try addTestFlower(&world, .rose, 2, 3);
    const absorbed = try addTestFlower(&world, .rose, 3, 3);
    try std.testing.expect(try spawners.tryMergeSuperFlower(&world, 3, 3));

    try removeFlower(&world, absorbed);
    try world.processDestroyQueue();
    try std.testing.expect(world.getFlowerGrowth(absorbed) == null);
    for ([_][2]i32{ .{ 2, 2 }, .{ 3, 2 }, .{ 2, 3 }, .{ 3, 3 } }) |cell| {
        try std.testing.expectEqual(keeper, world.getFlowerAtGrid(cell[0], cell[1]).?);
    }
    try std.testing.expectEqual(@as(usize, 3), world.entityManager.freeList.items.len);
}
