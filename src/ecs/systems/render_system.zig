const rl = @import("raylib");
const paint_color = @import("../../color.zig");
const std = @import("std");
const soft = @import("../../soft.zig");
const World = @import("../world.zig").World;
const utils = @import("../../utils.zig");
const theme = @import("../../theme.zig");
const clock = @import("../../clock.zig");
const ui_scale = @import("../../ui_scale.zig");
const wilt = @import("../../wilt.zig");
const Growth = @import("../components.zig").FlowerGrowth;
const Hive = @import("../../meadow_art.zig").Hive;
const grid_mod = @import("../../grid.zig");
const Textures = @import("../../textures.zig").Textures;
const bees_mod = @import("../../bees.zig");
const meadow_plan = @import("../../meadow_plan.zig");
const golden_flower = @import("../../golden_flower.zig");

const FlowerRenderData = struct {
    entity: u32,
    gridX: f32,
    gridY: f32,
    sortKey: f32,
    isSuper: bool,
    /// Component slots, resolved once per rebuild. World component arrays
    /// reuse freed slots without moving live components, so a
    /// slot stays valid for as long as the entity lives — and any spawn or
    /// removal bumps the world's flower generation, which rebuilds the list.
    growthIdx: usize,
    lifeIdx: ?usize,
    spriteIdx: usize,
};

fn compareFlowers(context: void, a: FlowerRenderData, b: FlowerRenderData) bool {
    _ = context;
    return a.sortKey < b.sortKey;
}

// Budget about one bee per half-tile of screen area. Only affects drawing.
const MAX_BEES: usize = 4096;
fn spriteBudget(w: f32, h: f32, zoom: f32) usize {
    const spacing = @max(16, zoom * 15);
    return @intFromFloat(std.math.clamp(w * h / (spacing * spacing), 256, @as(f32, @floatFromInt(MAX_BEES))));
}

test "bee budget scales with projected area and stays bounded" {
    try std.testing.expectEqual(256, spriteBudget(660, 600, 6));
    try std.testing.expectEqual(1024, spriteBudget(960, 960, 2));
    try std.testing.expectEqual(MAX_BEES, spriteBudget(3840, 2160, 1));
}
const BeeRenderData = struct {
    bob: f32,
    x: f32,
    y: f32,
    carryingPollen: bool,
    color: rl.Color,
};
var beeRenderList: [MAX_BEES]BeeRenderData = undefined;
var beeRenderCount: usize = 0;

// Flower draw list, sized for the largest meadow so nothing past the first
// few hundred flowers silently goes undrawn on big grids. Culled and
// depth-sorted once, then reused until the flower set or the camera changes
// (see flowerListValid) — the old per-frame rebuild spent five hash lookups
// and a sort per flower every frame on a meadow that barely changes.
const MAX_FLOWERS: usize = grid_mod.MAX_WIDTH * grid_mod.MAX_WIDTH;
var flowerList: [MAX_FLOWERS]FlowerRenderData = undefined;
var flowerCount: usize = 0;
var flowerListGen: u64 = 0;
var flowerListOffset: rl.Vector2 = .{ .x = 0, .y = 0 };
var flowerListScale: f32 = 0;
var flowerListW: f32 = 0;
var flowerListH: f32 = 0;

fn flowerListValid(world: *World, gridOffset: rl.Vector2, gridScale: f32) bool {
    return flowerListGen == world.flowerGen and
        flowerListOffset.x == gridOffset.x and flowerListOffset.y == gridOffset.y and
        flowerListScale == gridScale and
        flowerListW == cachedScreenWidth and flowerListH == cachedScreenHeight;
}

// Depth keys are whole numbers: gridX + gridY, plus 1 for a SUPER flower. The
// far corner of the largest meadow is 2 * (MAX_WIDTH - 1), so one more fits.
const DEPTH_KEYS: usize = 2 * grid_mod.MAX_WIDTH;
var flowerDest: [MAX_FLOWERS]u16 = undefined;

/// Stable counting sort by depth: same order as std.mem.sort, which it falls
/// back to if a key is ever fractional or outside the meadow.
fn sortFlowers(list: []FlowerRenderData) void {
    var next: [DEPTH_KEYS]u16 = @splat(0);
    for (list) |flower| {
        const key = flower.sortKey;
        // Written so that NaN takes the fallback too.
        if (!(key >= 0 and key < DEPTH_KEYS and @trunc(key) == key)) {
            std.mem.sort(FlowerRenderData, list, {}, compareFlowers);
            return;
        }
        next[@intFromFloat(key)] += 1;
    }
    var start: u16 = 0;
    for (&next) |*slot| {
        const count = slot.*;
        slot.* = start;
        start += count;
    }
    const dest = flowerDest[0..list.len];
    for (list, dest) |flower, *to| {
        const slot = &next[@intFromFloat(flower.sortKey)];
        to.* = slot.*;
        slot.* += 1;
    }
    // Move each flower to its slot in place, instead of through a second list.
    for (0..list.len) |i| {
        while (dest[i] != i) {
            const to = dest[i];
            std.mem.swap(FlowerRenderData, &list[i], &list[to]);
            std.mem.swap(u16, &dest[i], &dest[to]);
        }
    }
}

fn rebuildFlowerList(world: *World, gridOffset: rl.Vector2, gridScale: f32) void {
    flowerCount = 0;
    // Frustum margin generous enough for a swaying SUPER flower's sprite.
    const flowerMargin: f32 = 96.0 * gridScale;

    // Same order as world.iterateFlowers(), but the entry already holds the slot.
    var flowerIter = world.entityToFlowerGrowth.iterator();
    while (flowerIter.next()) |entry| {
        const entity = entry.key_ptr.*;
        const growthIdx = entry.value_ptr.*;
        const gridPos = world.getGridPosition(entity) orelse continue;
        const spriteIdx = world.entityToSprite.get(entity) orelse continue;
        const tilePos = utils.isoToXY(gridPos.x, gridPos.y, 32, 32, gridOffset.x, gridOffset.y, gridScale);
        if (tilePos.x < -flowerMargin or tilePos.x > cachedScreenWidth + flowerMargin or
            tilePos.y < -flowerMargin or tilePos.y > cachedScreenHeight + flowerMargin)
        {
            continue;
        }
        // A SUPER flower anchors at the block's top-left cell but is drawn
        // at the 2x2 block's centre, sorted with the block's front edge.
        const isSuper = world.flowerGrowths.items[growthIdx].isSuper;
        const superOffset: f32 = if (isSuper) 0.5 else 0.0;
        if (flowerCount >= flowerList.len) break;
        flowerList[flowerCount] = .{
            .entity = entity,
            .gridX = gridPos.x + superOffset,
            .gridY = gridPos.y + superOffset,
            .sortKey = gridPos.x + gridPos.y + superOffset * 2,
            .isSuper = isSuper,
            .growthIdx = growthIdx,
            .lifeIdx = world.entityToLifespan.get(entity),
            .spriteIdx = spriteIdx,
        };
        flowerCount += 1;
    }
    sortFlowers(flowerList[0..flowerCount]);

    flowerListGen = world.flowerGen;
    flowerListOffset = gridOffset;
    flowerListScale = gridScale;
    flowerListW = cachedScreenWidth;
    flowerListH = cachedScreenHeight;
}

test "flower depth order matches a stable sort, including unexpected keys" {
    const components = @import("../components.zig");
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    defer resetCaches();
    const oldW = cachedScreenWidth;
    const oldH = cachedScreenHeight;
    defer {
        cachedScreenWidth = oldW;
        cachedScreenHeight = oldH;
    }
    cachedScreenWidth = 1e6;
    cachedScreenHeight = 1e6;
    const offset = rl.Vector2.init(5e5, 0);

    // The largest meadow, both corners included: far more flowers than keys.
    var prng = std.Random.DefaultPrng.init(1);
    const random = prng.random();
    const last = grid_mod.MAX_WIDTH - 1;
    for (0..grid_mod.MAX_WIDTH) |x| for (0..grid_mod.MAX_WIDTH) |y| {
        const corner = (x == 0 and y == 0) or (x == last and y == last);
        if (!corner and random.uintLessThan(u8, 10) < 6) continue;
        const entity = try world.createEntity();
        try world.addGridPosition(entity, components.GridPosition.init(@floatFromInt(x), @floatFromInt(y)));
        try world.addSprite(entity, components.Sprite.init(std.mem.zeroes(rl.Texture), 32, 32, 2));
        var growth = components.FlowerGrowth.init(.rose);
        growth.isSuper = corner or random.uintLessThan(u8, 5) == 0;
        try world.addFlowerGrowth(entity, growth);
    };

    // Whole keys use the counting sort; the rest must fall back safely.
    const middle = world.gridPositions.items.len / 2;
    for ([_]?f32{ null, 0.5, -3, 1000, -std.math.inf(f32), std.math.inf(f32) }) |odd| {
        if (odd) |x| world.gridPositions.items[middle] = components.GridPosition.init(x, 0);
        const Row = struct {
            entity: u32,
            key: f32,

            fn before(_: void, l: @This(), r: @This()) bool {
                return l.key < r.key;
            }
        };
        var expected: std.ArrayList(Row) = .empty;
        defer expected.deinit(std.testing.allocator);
        var it = world.iterateFlowers();
        while (it.next()) |entity| {
            const pos = world.getGridPosition(entity).?;
            if (!std.math.isFinite(pos.x)) continue; // Culled as off screen.
            const extra: f32 = if (world.getFlowerGrowth(entity).?.isSuper) 1 else 0;
            try expected.append(std.testing.allocator, .{ .entity = entity, .key = pos.x + pos.y + extra });
        }
        std.mem.sort(Row, expected.items, {}, Row.before);
        rebuildFlowerList(&world, offset, 1);
        try std.testing.expectEqual(expected.items.len, flowerCount);
        for (expected.items, flowerList[0..flowerCount]) |want, got| {
            try std.testing.expectEqual(want.entity, got.entity);
            try std.testing.expectEqual(want.key, got.sortKey);
            try std.testing.expectEqual(world.entityToFlowerGrowth.get(want.entity).?, got.growthIdx);
            try std.testing.expectEqual(world.entityToSprite.get(want.entity).?, got.spriteIdx);
        }
    }
}

var cachedScreenWidth: f32 = 0;
var cachedScreenHeight: f32 = 0;
const FRUSTUM_MARGIN: f32 = 50.0;

// Beehive cache — the beehive never moves within a run. Invalidated on
// prestige/expand via resetCaches().
const BeehiveCache = struct {
    entity: u32,
    gridX: f32,
    gridY: f32,
    texture: rl.Texture,
    scale: f32,
};
var cachedBeehive: ?BeehiveCache = null;
var drawnHive: ?struct { variant: Hive, rect: rl.Rectangle } = null;

/// Use the exact frame and breathing scale under the pointer on release.
pub fn hitHive(point: rl.Vector2) bool {
    const drawn = drawnHive orelse return false;
    return drawn.variant.contains(drawn.rect, point);
}

pub fn resetCaches() void {
    cachedBeehive = null;
    drawnHive = null;
    beeRenderCount = 0;
    flowerCount = 0;
    flowerListGen = 0;
}

fn flowerSway(growth: Growth, x: f32, y: f32, time: f32) f32 {
    if (growth.isRotten) return 0;
    const phase = x * 1.7 + y * 0.9;
    const bend = if (growth.landing > 0) 12 * growth.landing * @sin((1 - growth.landing) * 7) else 0;
    return @sin(time * 0.9 + phase) * 2.6 * (growth.state / 4.0) + bend;
}

// Undo drawSpriteAtGridPosition's bottom-centre rotation and zoom.
fn flowerHit(mask: *const Textures.Mask, dx: f32, dy: f32, pixel: f32, degrees: f32) bool {
    const angle = std.math.degreesToRadians(degrees);
    const x = 16 + (dx * @cos(angle) + dy * @sin(angle)) / pixel;
    const y = 32 + (dy * @cos(angle) - dx * @sin(angle)) / pixel;
    if (x < 0 or x >= 32 or y < 0 or y >= 32) return false;
    return mask.isSet(@as(usize, @intFromFloat(y)) * 32 + @as(usize, @intFromFloat(x)));
}

// Use the renderer's depth order, including SUPER offsets. Only examine
// rows within one maximum sprite diagonal of the pointer (48 at scale 1).
pub fn pickFlower(world: *World, offset: rl.Vector2, scale: f32, point: rl.Vector2, time: f32) ?grid_mod.Tile {
    cachedScreenWidth = ui_scale.width();
    cachedScreenHeight = ui_scale.height();
    if (!flowerListValid(world, offset, scale)) rebuildFlowerList(world, offset, scale);
    return pickVisible(world, offset, scale, point, time);
}

fn pickVisible(world: *World, offset: rl.Vector2, scale: f32, point: rl.Vector2, time: f32) ?grid_mod.Tile {
    const limit = (point.y - offset.y) / (8 * scale) - 1 + 6;
    var lo: usize = 0;
    var hi = flowerCount;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (flowerList[mid].sortKey <= limit) lo = mid + 1 else hi = mid;
    }
    while (lo > 0) {
        lo -= 1;
        const f = flowerList[lo];
        if (f.sortKey < limit - 12) break;
        const pos = utils.isoToXY(f.gridX, f.gridY, 32, 32, offset.x, offset.y, scale);
        const dx = point.x - (pos.x + 16 * scale);
        if (@abs(dx) > 48 * scale) continue;
        const dy = point.y - (pos.y + 8 * scale);
        const g = world.flowerGrowths.items[f.growthIdx];
        const sprite = world.sprites.items[f.spriteIdx];
        const pixel = sprite.scale * (if (g.isRotten) @as(f32, 0.92) else 1) * (scale / 3);
        const mask = if (g.isRotten)
            &Textures.wiltMasks[wilt.frame(g.flowerType)]
        else
            &Textures.masks[@intFromEnum(g.flowerType)][@intFromFloat(g.state)];
        if (flowerHit(mask, dx, dy, pixel, flowerSway(g, f.gridX, f.gridY, time))) {
            return .{ .x = @intFromFloat(f.gridX), .y = @intFromFloat(f.gridY) };
        }
    }
    return null;
}

pub fn draw(world: *World, gridOffset: rl.Vector2, gridScale: f32, worldTint: rl.Color, auraLevel: u16, auraReach: f32, hive: Hive, textures: *const Textures, hover: ?grid_mod.Tile) !void {
    const beeTexture = textures.bee;
    cachedScreenWidth = ui_scale.width();
    cachedScreenHeight = ui_scale.height();

    const time = @as(f32, @floatCast(clock.time()));

    if (cachedBeehive == null) {
        var beehiveIter = world.entityToBeehive.keyIterator();
        if (beehiveIter.next()) |entity| {
            if (world.getGridPosition(entity.*)) |gridPos| {
                if (world.getSprite(entity.*)) |sprite| {
                    cachedBeehive = .{
                        .entity = entity.*,
                        .gridX = gridPos.x,
                        .gridY = gridPos.y,
                        .texture = sprite.texture,
                        .scale = sprite.scale,
                    };
                }
            }
        }
    }

    const hoverX: f32 = if (hover) |tile| @floatFromInt(tile.x) else -1;
    const hoverY: f32 = if (hover) |tile| @floatFromInt(tile.y) else -1;

    if (cachedBeehive) |bh| {
        // Lab: Aura — expanding rings on the ground so the buff is visible.
        if (auraLevel > 0) drawAuraPulse(bh.gridX, bh.gridY, gridOffset, gridScale, auraLevel, auraReach, time);
        // Soft ground shadow + a gentle "breathing" pulse so the hive feels alive.
        drawGroundShadow(bh.gridX, bh.gridY, gridOffset, gridScale, 0.6, 0.28);
        if (hoverX == bh.gridX and hoverY == bh.gridY) {
            drawTargetRing(bh.gridX, bh.gridY, gridOffset, gridScale, time, rl.Color.init(255, 232, 161, 215));
        }
        const pulse = bh.scale * (1.0 + 0.03 * @sin(time * 1.4));
        drawBeehiveAtGridPosition(bh, pulse, hive, gridOffset, gridScale, worldTint, time);
    }

    if (!flowerListValid(world, gridOffset, gridScale)) rebuildFlowerList(world, gridOffset, gridScale);
    const growths = world.flowerGrowths.items;
    const sprites = world.sprites.items;

    // Plan ghosts: the planned type, translucent, on every empty planned
    // cell — the blueprint the meadow is growing into.
    if (meadow_plan.count() > 0) {
        const ghostMargin: f32 = 64.0 * gridScale;
        var ghost = worldTint;
        ghost.a = 105;
        for (0..@min(meadow_plan.height, meadow_plan.MAX)) |j| {
            for (0..@min(meadow_plan.width, meadow_plan.MAX)) |i| {
                const planned = meadow_plan.get(@intCast(i), @intCast(j)) orelse continue;
                if (world.hasFlowerAtGrid(@intCast(i), @intCast(j))) continue;
                const gx: f32 = @floatFromInt(i);
                const gy: f32 = @floatFromInt(j);
                const tilePos = utils.isoToXY(gx, gy, 32, 32, gridOffset.x, gridOffset.y, gridScale);
                if (tilePos.x < -ghostMargin or tilePos.x > cachedScreenWidth + ghostMargin or
                    tilePos.y < -ghostMargin or tilePos.y > cachedScreenHeight + ghostMargin) continue;
                const tex = textures.getFlowerTexture(planned);
                drawSpriteAtGridPosition(tex, gx, gy, rl.Rectangle.init(128, 0, 32, 32), 1.8, ghost, gridOffset, gridScale, 0);
            }
        }
    }

    // Ground shadows first as one same-texture pass (scaled with how grown the
    // flower is, and with the whole block for SUPER flowers). Keeping them out
    // of the sprite loop avoids a texture switch per flower.
    for (flowerList[0..flowerCount]) |flowerData| {
        const growth = growths[flowerData.growthIdx];
        const growthFrac = growth.state / 4.0;
        const shadowMul: f32 = if (flowerData.isSuper) 2.0 else 1.0;
        drawGroundShadow(flowerData.gridX, flowerData.gridY, gridOffset, gridScale, (0.34 + 0.14 * growthFrac) * shadowMul, 0.22);
    }

    for (flowerList[0..flowerCount]) |flowerData| {
        const growth = growths[flowerData.growthIdx];
        var sprite = sprites[flowerData.spriteIdx];
        // Living flowers all draw from one texture, so the meadow batches.
        // Withered ones draw from their own atlas below.
        sprite.texture = textures.meadow;
        const source = rl.Rectangle.init(growth.state * sprite.width, Textures.meadowRow(growth.flowerType), sprite.width, sprite.height);

        const phase = flowerData.gridX * 1.7 + flowerData.gridY * 0.9;
        const sway = flowerSway(growth, flowerData.gridX, flowerData.gridY, time);

        if (growth.isRotten) {
            const anchorX = flowerData.gridX - (if (flowerData.isSuper) @as(f32, 0.5) else 0.0);
            const anchorY = flowerData.gridY - (if (flowerData.isSuper) @as(f32, 0.5) else 0.0);
            const span: f32 = if (flowerData.isSuper) 2 else 1;
            const hovered = hoverX >= anchorX and hoverX < anchorX + span and hoverY >= anchorY and hoverY < anchorY + span;
            if (hovered) drawTargetRing(flowerData.gridX, flowerData.gridY, gridOffset, gridScale, time, rl.Color.init(243, 139, 168, 220));
            const dry = rl.Rectangle.init(@floatFromInt(wilt.frame(growth.flowerType) * 32), if (hovered) 32 else 0, 32, 32);
            drawSpriteAtGridPosition(textures.wilted, flowerData.gridX, flowerData.gridY, dry, sprite.scale * 0.92, if (hovered) rl.Color.white else worldTint, gridOffset, gridScale, 0);
            if (gridScale >= 1.2 and @mod(time + phase * 7, 29) < 1.8)
                drawVisitor(flowerData, gridOffset, gridScale, sprite.scale, time + phase);
            continue;
        }

        if (growth.state == 4 and growth.hasPollen) {
            // Pollen glow breathes and stays bright (untinted) so ready
            // flowers pop, even at night.
            const glowPulse = 0.1 + 0.05 * @sin(time * 3.0 + phase);
            drawSpriteAtGridPosition(sprite.texture, flowerData.gridX, flowerData.gridY, source, sprite.scale + glowPulse, theme.CatppuccinMocha.Color.pollenGlow, gridOffset, gridScale, sway);
        }

        drawSpriteAtGridPosition(sprite.texture, flowerData.gridX, flowerData.gridY, source, sprite.scale, worldTint, gridOffset, gridScale, sway);
        if (growth.state == 4) {
            if (flowerData.lifeIdx) |idx| {
                const life = world.lifespans.items[idx];
                const t = @mod(time + phase, 5.0);
                if (life.totalTimeAlive >= 0.85 * life.timeSpan and t < 1.6) {
                    const pos = utils.isoToXY(flowerData.gridX, flowerData.gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
                    const p = sprite.scale * gridScale / 3;
                    const petal = rl.Rectangle.init(pos.x + 16 * gridScale + (5 + 3 * @sin(t * 4)) * p, pos.y + 8 * gridScale - (22 - t * 13) * p, p * 3, p * 2);
                    rl.drawRectanglePro(petal, rl.Vector2.init(p, p), t * 160, paint_color.fade(paint_color.hex(0xffd696ff), @min(1, 2 * (1.6 - t))));
                }
            }
        }
    }

    // The golden flower: a glowing gold rose that pulses while its timer
    // ring runs down, drawn over the flowers so it can't hide behind one.
    if (golden_flower.active) {
        const gx: f32 = @floatFromInt(golden_flower.x);
        const gy: f32 = @floatFromInt(golden_flower.y);
        const tilePos = utils.isoToXY(gx, gy, 32, 32, gridOffset.x, gridOffset.y, gridScale);
        const cx = tilePos.x + 16 * gridScale;
        const cy = tilePos.y + 8 * gridScale;
        const pulse = 0.5 + 0.5 * @sin(time * 5.0);
        {
            const r = (26 + 8 * pulse) * gridScale / 3.0 * 2.0;
            soft.ellipse(.glow, cx, cy - 10 * gridScale / 3.0, r, r * 0.7, rl.Color.init(255, 226, 120, @intFromFloat(120 + 80 * pulse)));
        }
        const bob = @sin(time * 4.0) * 3.0 * gridScale / 3.0;
        const gold = if (golden_flower.rainbow) paint_color.hsv(@mod(time * 96, 360), 0.68, 1) else rl.Color.init(255, 222, 96, 255);
        drawSpriteAtGridPosition(if (golden_flower.rainbow) textures.getFlowerTexture(.iris) else textures.rose, gx, gy, rl.Rectangle.init(128, 0, 32, 32), 2.4 + 0.2 * pulse, gold, gridOffset, gridScale, bob);
        if (golden_flower.rainbow) {
            for (0..8) |i| {
                const angle = time * 2 + @as(f32, @floatFromInt(i)) * 0.785398;
                soft.disc(.solid, cx + 16 * gridScale * @cos(angle), cy - 9 * gridScale + 14 * gridScale * @sin(angle), @max(2, gridScale * 1.4), paint_color.hsv(@as(f32, @floatFromInt(i)) * 45, 0.6, 1));
            }
        }
        // Timer ring.
        const frac = std.math.clamp(golden_flower.lifeLeft / golden_flower.LIFETIME, 0, 1);
        const rr = 22 * gridScale / 3.0 * 2.0;
        rl.drawRing(rl.Vector2.init(cx, cy - 20 * gridScale / 3.0), rr - 2.5, rr, -90, -90 + 360 * frac, 40, rl.Color.init(255, 240, 180, 230));
    }

    buildBeeRenderList(world, gridScale, time);

    {
        const texture = beeTexture;
        const pollenColor = theme.CatppuccinMocha.Color.yellow;
        // Every bee shares the sprite scale (base 1, tied to the zoom).
        const beeScale = gridScale / 3.0;

        // Bees draw in three same-texture passes (shadows, glows, sprites) so
        // the whole swarm stays in a few render batches. Interleaving them
        // per-bee forces a texture switch per draw and, past a few thousand
        // bees, thousands of full batch flushes per frame.

        // Pass 1 — ground shadows. They stay near the resting baseline and
        // shrink/fade as the bee floats higher, selling the vertical motion.
        {
            for (0..beeRenderCount) |i| {
                const bee = beeRenderList[i];
                const bob = bee.bob;
                const cx = bee.x + 16 * beeScale;
                const lift = std.math.clamp(-bob / (3.0 * beeScale), -1.0, 1.0);
                const shadowScale = 1.0 - 0.25 * lift;
                const alpha: u8 = @intFromFloat(60 * (1.0 - 0.35 * lift));
                soft.ellipse(.shadow, cx, bee.y + 26 * beeScale, 8.5 * beeScale * shadowScale, 3.2 * beeScale * shadowScale, rl.Color.init(0, 0, 0, alpha));
            }
        }

        // Pass 2 — warm glow on pollen-carriers so laden bees are easy to track.
        {
            for (0..beeRenderCount) |i| {
                const bee = beeRenderList[i];
                if (!bee.carryingPollen) continue;
                const bob = bee.bob;
                const cx = bee.x + 16 * beeScale;
                const r = 16 * beeScale;
                soft.ellipse(.glow, cx, bee.y + bob + 14 * beeScale, r, r, rl.Color.init(255, 226, 120, 90));
            }
        }

        // Two motes behind each of at most 32 returning bees. No particle storage.
        if (world.bees.list.len <= 512 and gridScale >= 1.5) if (cachedBeehive) |bh| {
            const home = utils.isoToXY(bh.gridX, bh.gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
            var budget: usize = 32;
            for (beeRenderList[0..beeRenderCount], 0..) |bee, i| {
                if (!bee.carryingPollen) continue;
                const x = bee.x + 16 * beeScale;
                const y = bee.y + 14 * beeScale;
                const dx = x - home.x - 16 * gridScale;
                const dy = y - home.y - 8 * gridScale;
                const len = @sqrt(dx * dx + dy * dy);
                if (len < 26 * beeScale) continue;
                const step = beeScale / len;
                const t = @mod(time * 2 + @as(f32, @floatFromInt(i)) * 0.37, 1);
                for (0..2) |k| {
                    const d = (12 + 8 * (t + @as(f32, @floatFromInt(k)))) * step;
                    const size = if (k == 0) 3 * beeScale else 2 * beeScale;
                    rl.drawRectangleRec(rl.Rectangle.init(x + dx * d, y + dy * d, size, size), rl.Color.init(255, 219, 97, if (k == 0) 205 else 120));
                }
                budget -= 1;
                if (budget == 0) break;
            }
        };
        // Pass 3 — the bees themselves. Slow float bob + fast wing "buzz"
        // scale flutter = alive, cozy bees.
        for (0..beeRenderCount) |i| {
            const bee = beeRenderList[i];
            const phase = @as(f32, @floatFromInt(i)) * 0.7;
            const bob = bee.bob;
            const buzz = 1.0 + 0.06 * @sin(time * 26.0 + phase);
            const drawScale = beeScale * buzz;

            const base = if (bee.carryingPollen) pollenColor else bee.color;
            const color = paint_color.tint(base, worldTint);
            rl.drawTextureEx(texture, rl.Vector2.init(bee.x, bee.y + bob), 0, drawScale, color);
        }

        // Pass 4 — death puffs: a pale ring expands and fades where a bee
        // just died, so a shrinking colony reads as bees dying, not a bug.
        for (world.bees.puffs) |puff| {
            if (puff.age >= bees_mod.PUFF_LIFETIME) continue;
            const t = puff.age / bees_mod.PUFF_LIFETIME;
            const r = (4.0 + 12.0 * t) * beeScale;
            const alpha: u8 = @intFromFloat(200.0 * (1.0 - t));
            const cx = puff.x + 16 * beeScale;
            const cy = puff.y + 14 * beeScale;
            drawEllipseRing(cx, cy, r, r * 0.6, @max(1.0, 2.0 * beeScale), rl.Color.init(205, 214, 244, alpha));
        }
    }
}

/// Soft translucent ground shadow at an isometric grid cell's surface centre.
fn drawGroundShadow(gridX: f32, gridY: f32, gridOffset: rl.Vector2, gridScale: f32, radiusScale: f32, alphaScale: f32) void {
    const tilePos = utils.isoToXY(gridX, gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const cx = tilePos.x + 16 * gridScale;
    const cy = tilePos.y + 8 * gridScale;
    const rx = 26 * radiusScale * (gridScale / 3.0);
    const ry = rx * 0.5;
    soft.ellipse(.shadow, cx, cy, rx, ry, rl.Color.init(0, 0, 0, @intFromFloat(alphaScale * 255)));
}

/// Isometric rings that expand from the hive and fade out, repeating forever
/// (think "elixir collector" aura). Higher levels reach further and run more
/// staggered rings, so leveling Aura reads on the meadow at a glance.
fn drawAuraPulse(gridX: f32, gridY: f32, gridOffset: rl.Vector2, gridScale: f32, level: u16, reachTiles: f32, time: f32) void {
    const tilePos = utils.isoToXY(gridX, gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const cx = tilePos.x + 16 * gridScale;
    const cy = tilePos.y + 8 * gridScale;

    const period: f32 = 2.6;
    // A circle of radius r (tiles) in grid space projects to an ellipse whose
    // horizontal semi-axis is r*sqrt(2)*halfTileWidth — matches labs.isInAura.
    const maxRx = reachTiles * std.math.sqrt2 * 16 * gridScale;
    const rings: u32 = @min(@as(u32, level), 3);
    // Lavender reads far better than mauve against the green meadow.
    const base = theme.CatppuccinMocha.Color.lavender;

    var i: u32 = 0;
    while (i < rings) : (i += 1) {
        const phase = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(rings));
        const t = @mod(time / period + phase, 1.0);
        const eased = @sqrt(t); // fast start, slows as it fades
        const rx = maxRx * eased;
        const ry = rx * 0.5;
        const alpha: f32 = (1.0 - t) * 255.0;
        if (alpha < 6 or rx < 2) continue;
        const a: u8 = @intFromFloat(alpha);
        // Faint fill + a thick ring (segmented so thickness scales with zoom).
        rl.drawEllipse(@intFromFloat(cx), @intFromFloat(cy), rx, ry, rl.Color.init(base.r, base.g, base.b, a / 6));
        drawEllipseRing(cx, cy, rx, ry, @max(2.0, 2.0 * gridScale), rl.Color.init(base.r, base.g, base.b, a));
    }
}

fn drawEllipseRing(cx: f32, cy: f32, rx: f32, ry: f32, thick: f32, color: rl.Color) void {
    const segments: u32 = 48;
    var prev = rl.Vector2.init(cx + rx, cy);
    var k: u32 = 1;
    while (k <= segments) : (k += 1) {
        const ang = @as(f32, @floatFromInt(k)) / @as(f32, @floatFromInt(segments)) * std.math.tau;
        const p = rl.Vector2.init(cx + rx * @cos(ang), cy + ry * @sin(ang));
        rl.drawLineEx(prev, p, thick, color);
        prev = p;
    }
}

fn buildBeeRenderList(world: *World, zoom: f32, time: f32) void {
    beeRenderCount = 0;

    const slice = world.bees.list.slice();
    const positions = slice.items(.pos);
    const ais = slice.items(.ai);

    const limit = spriteBudget(cachedScreenWidth, cachedScreenHeight, zoom);
    // Bit-reversed order gives a stable spread across the type-grouped array.
    // A zoom change extends or shortens the same sample. Skip offscreen bees.
    const sample = positions.len > limit;
    const bits = if (sample) std.math.log2_int_ceil(usize, positions.len) else 0;
    const end = if (sample) @as(usize, 1) << @intCast(bits) else positions.len;
    for (0..end) |index| {
        if (beeRenderCount >= limit) break;
        const slot = if (sample) @bitReverse(index) >> @intCast(@bitSizeOf(usize) - @as(usize, bits)) else index;
        if (slot >= positions.len) continue;
        const position = positions[slot];
        const ai = ais[slot];

        if (position.x < -FRUSTUM_MARGIN or position.x > cachedScreenWidth + FRUSTUM_MARGIN or
            position.y < -FRUSTUM_MARGIN or position.y > cachedScreenHeight + FRUSTUM_MARGIN)
        {
            continue;
        }

        beeRenderList[beeRenderCount] = .{
            .bob = @sin(time * 2 + @as(f32, @floatFromInt(beeRenderCount)) * 0.7) * 2.2 * (zoom / 3),
            .x = position.x,
            .y = position.y,
            .carryingPollen = ai.carryingPollen,
            .color = ai.beeType.getColor(),
        };
        beeRenderCount += 1;
    }
}

fn drawSpriteAtGridPosition(texture: rl.Texture, i: f32, j: f32, sourceRect: rl.Rectangle, scale: f32, color: rl.Color, gridOffset: rl.Vector2, gridScale: f32, swayDeg: f32) void {
    const tilePosition = utils.isoToXY(i, j, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const effectiveScale = scale * (gridScale / 3.0);
    const tileWidth = 32 * gridScale;
    const tileHeight = 32 * gridScale;

    const destW = sourceRect.width * effectiveScale;
    const destH = sourceRect.height * effectiveScale;
    const centeredX = tilePosition.x + (tileWidth - destW) / 2.0;
    const centeredY = tilePosition.y + (tileHeight * 0.25) - destH;

    // Pivot the sway around the flower's base (bottom-centre) so it bends like a
    // stem in the breeze rather than sliding.
    const destination = rl.Rectangle.init(centeredX + destW / 2.0, centeredY + destH, destW, destH);
    const origin = rl.Vector2.init(destW / 2.0, destH);
    rl.drawTexturePro(texture, sourceRect, destination, origin, swayDeg, color);
}

fn drawBeehiveAtGridPosition(bh: BeehiveCache, scale: f32, hive: Hive, gridOffset: rl.Vector2, gridScale: f32, tint: rl.Color, time: f32) void {
    const pos = utils.isoToXY(bh.gridX, bh.gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const pixel = scale * gridScale / 3;
    const size = Hive.size * pixel;
    const x = pos.x + 16 * gridScale - size / 2;
    const y = pos.y + 16 * gridScale - size;
    const src = rl.Rectangle.init(@as(f32, @floatFromInt(hive.index())) * Hive.size, 0, Hive.size, Hive.size);
    const rect = rl.Rectangle.init(x, y, size, size);
    drawnHive = .{ .variant = hive, .rect = rect };
    rl.drawTexturePro(bh.texture, src, rect, rl.Vector2.init(0, 0), 0, tint);
    if (hive.mill) {
        const blade = 17 * pixel;
        const pivot = rl.Vector2.init(blade / 2, blade / 2);
        const rotor = rl.Rectangle.init(x + 10.5 * pixel, y + 21.5 * pixel, blade, blade);
        rl.drawTexturePro(bh.texture, rl.Rectangle.init(Hive.frames * Hive.size, 0, 17, 17), rotor, pivot, @mod(time * 36, 360), tint);
    }
}

fn drawVisitor(f: FlowerRenderData, offset: rl.Vector2, scale: f32, size: f32, t: f32) void {
    const pos = utils.isoToXY(f.gridX, f.gridY, 32, 32, offset.x, offset.y, scale);
    const p = size * scale / 3;
    const x = pos.x + scale * 16 + p * (6 + 6 * @sin(t * 3.5));
    const y = pos.y + scale * 8 - p * (22 + 2 * @sin(t * 5));
    const wings: f32 = if (@sin(t * 30) > 0) 4 else 2;
    rl.drawRectangleRec(rl.Rectangle.init(x - p * wings / 2, y - p, p * wings, p), paint_color.hex(0xfff9d9d0));
    rl.drawRectangleRec(rl.Rectangle.init(x - p, y, p * 2, p * 2), paint_color.hex(0x302030ff));
}

fn drawTargetRing(gridX: f32, gridY: f32, gridOffset: rl.Vector2, gridScale: f32, time: f32, color: rl.Color) void {
    const tilePos = utils.isoToXY(gridX, gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const cx = tilePos.x + 16 * gridScale;
    const cy = tilePos.y + 8 * gridScale;
    const pulse = 1.0 + 0.08 * @sin(time * 5.0);
    const rx = 15 * gridScale * pulse;
    drawEllipseRing(cx, cy, rx, rx * 0.5, @max(1.5, 1.2 * gridScale), color);
}

test "each withered flower hits its own tile across zooms, transparent corners miss" {
    const components = @import("../components.zig");
    var atlas = wilt.Atlas{};
    atlas.paint();
    const colors = atlas.pixels[0 .. wilt.width * 32];
    Textures.wiltMasks = Textures.flowerMasks(components.FlowerType.count, colors);
    defer Textures.wiltMasks = @splat(Textures.Mask.initEmpty());
    var world = World.init(std.testing.allocator);
    defer world.deinit();
    defer resetCaches();
    const entity = try world.createEntity();
    try world.addGridPosition(entity, components.GridPosition.init(2, 2));
    try world.addSprite(entity, components.Sprite.init(std.mem.zeroes(rl.Texture), 32, 32, 2));
    var growth = Growth.init(.rose);
    growth.isRotten = true;
    growth.state = 4;
    try world.addFlowerGrowth(entity, growth);
    const offset = rl.Vector2.init(20, 10);
    for ([_]f32{ 0.75, 1.5, 3 }) |scale| {
        for ([_]bool{ false, true }) |super| {
            world.getFlowerGrowth(entity).?.isSuper = super;
            const size: f32 = if (super) 4 else 2;
            world.getSprite(entity).?.scale = size;
            rebuildFlowerList(&world, offset, scale);
            const pixel = size * 0.92 * scale / 3;
            const baseY = offset.y + (if (super) @as(f32, 48) else 40) * scale;
            for (0..components.FlowerType.count) |kind| {
                world.getFlowerGrowth(entity).?.flowerType = @enumFromInt(kind);
                var behind: usize = 0;
                for (0..32) |y| for (0..32) |x| {
                    const point = rl.Vector2.init(offset.x + (@as(f32, @floatFromInt(x)) - 15.5) * pixel, baseY + (@as(f32, @floatFromInt(y)) - 31.5) * pixel);
                    const hit = pickVisible(&world, offset, scale, point, 0);
                    if (colors[y * wilt.width + kind * 32 + x].a == 0) {
                        try std.testing.expect(hit == null);
                    } else {
                        try std.testing.expectEqual(grid_mod.Tile{ .x = 2, .y = 2 }, hit.?);
                        const ground = utils.xyToIso(point.x, point.y, 32, 32, offset.x, offset.y, scale);
                        if (ground.x < 2 or ground.y < 2) behind += 1;
                    }
                };
                try std.testing.expect(behind > 0);
            }
        }
    }
}
