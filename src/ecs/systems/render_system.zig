const rl = @import("raylib");
const std = @import("std");
const World = @import("../world.zig").World;
const utils = @import("../../utils.zig");
const theme = @import("../../theme.zig");
const clock = @import("../../clock.zig");
const ui_scale = @import("../../ui_scale.zig");
const input = @import("../../input.zig");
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
    spriteIdx: usize,
};

pub fn deinit() void {
    if (shadowDiscTex) |tex| rl.unloadTexture(tex);
    shadowDiscTex = null;
    if (glowDiscTex) |tex| rl.unloadTexture(tex);
    glowDiscTex = null;
}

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

// Soft-disc textures for ground shadows and pollen glows (lazily created).
// Shadows/glows used to be immediate-mode triangle fans (DrawEllipse is 108
// vertices) interleaved with sprite quads, which forced a texture/mode switch
// per bee and fragmented the render batch into thousands of draw calls. As
// textured quads drawn in same-texture passes, the whole swarm batches.
const DISC_SIZE: i32 = 64;
const SHADOW_DENSITY: f32 = 0.55; // solid core, soft rim
const GLOW_DENSITY: f32 = 0.0; // linear falloff from centre, like DrawCircleGradient
var shadowDiscTex: ?rl.Texture = null;
var glowDiscTex: ?rl.Texture = null;

fn discTexture(slot: *?rl.Texture, density: f32) ?rl.Texture {
    if (slot.* == null) {
        // White with alpha falloff: tinting picks the colour, alpha stays linear.
        const img = rl.genImageGradientRadial(DISC_SIZE, DISC_SIZE, density, rl.Color.init(255, 255, 255, 255), rl.Color.init(255, 255, 255, 0));
        defer rl.unloadImage(img);
        const tex = rl.loadTextureFromImage(img) catch return null;
        rl.setTextureFilter(tex, .bilinear);
        slot.* = tex;
    }
    return slot.*;
}

pub fn resetCaches() void {
    cachedBeehive = null;
    beeRenderCount = 0;
    flowerCount = 0;
    flowerListGen = 0;
}

pub fn draw(world: *World, gridOffset: rl.Vector2, gridScale: f32, worldTint: rl.Color, auraLevel: u16, auraReach: f32, hive: Hive, textures: *const Textures) !void {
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

    if (cachedBeehive) |bh| {
        // Lab: Aura — expanding rings on the ground so the buff is visible.
        if (auraLevel > 0) drawAuraPulse(bh.gridX, bh.gridY, gridOffset, gridScale, auraLevel, auraReach, time);
        // Soft ground shadow + a gentle "breathing" pulse so the hive feels alive.
        drawGroundShadow(bh.gridX, bh.gridY, gridOffset, gridScale, 0.6, 0.28);
        const pulse = bh.scale * (1.0 + 0.03 * @sin(time * 1.4));
        drawBeehiveAtGridPosition(bh, pulse, hive, gridOffset, gridScale, worldTint, time);
    }

    if (!flowerListValid(world, gridOffset, gridScale)) rebuildFlowerList(world, gridOffset, gridScale);
    const growths = world.flowerGrowths.items;
    const sprites = world.sprites.items;

    // Cell under the mouse, for the rotten-flower hover hint.
    const mouseIso = utils.xyToIso(input.pointerPos().x, input.pointerPos().y, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const hoverX: f32 = @floor(mouseIso.x);
    const hoverY: f32 = @floor(mouseIso.y);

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
        // Withered ones keep their own sheets, with the frames at the top.
        if (!growth.isRotten) sprite.texture = textures.meadow;
        const row: f32 = if (growth.isRotten) 0 else Textures.meadowRow(growth.flowerType);
        const source = rl.Rectangle.init(growth.state * sprite.width, row, sprite.width, sprite.height);

        // Grown flowers are taller → they sway more. Per-flower phase from
        // grid position keeps the meadow from swaying in lockstep.
        const growthFrac = growth.state / 4.0;
        const phase = flowerData.gridX * 1.7 + flowerData.gridY * 0.9;
        const bend = if (growth.landing > 0) 12 * growth.landing * @sin((1 - growth.landing) * 7) else 0;
        const sway = @sin(time * 0.9 + phase) * 2.6 * growthFrac + bend;

        if (growth.isRotten) {
            // Withered: the pre-baked grayscale sheet, a touch darker and
            // slumped, no sway. Hovering brightens it and shows a clear-me
            // ring so the player learns it's clickable.
            const anchorX = flowerData.gridX - (if (flowerData.isSuper) @as(f32, 0.5) else 0.0);
            const anchorY = flowerData.gridY - (if (flowerData.isSuper) @as(f32, 0.5) else 0.0);
            const span: f32 = if (flowerData.isSuper) 2 else 1;
            const hovered = hoverX >= anchorX and hoverX < anchorX + span and hoverY >= anchorY and hoverY < anchorY + span;
            const dim: f32 = if (hovered) 1.0 else 0.7;
            const tint = rl.Color.init(
                @intFromFloat(@as(f32, @floatFromInt(worldTint.r)) * dim),
                @intFromFloat(@as(f32, @floatFromInt(worldTint.g)) * dim),
                @intFromFloat(@as(f32, @floatFromInt(worldTint.b)) * dim),
                worldTint.a,
            );
            if (hovered) drawClearHint(flowerData.gridX, flowerData.gridY, gridOffset, gridScale, time);
            drawSpriteAtGridPosition(textures.grayFor(growth.flowerType), flowerData.gridX, flowerData.gridY, source, sprite.scale * 0.92, tint, gridOffset, gridScale, 0);
            continue;
        }

        if (growth.state == 4 and growth.hasPollen) {
            // Pollen glow breathes and stays bright (untinted) so ready
            // flowers pop, even at night.
            const glowPulse = 0.1 + 0.05 * @sin(time * 3.0 + phase);
            drawSpriteAtGridPosition(sprite.texture, flowerData.gridX, flowerData.gridY, source, sprite.scale + glowPulse, theme.CatppuccinMocha.Color.pollenGlow, gridOffset, gridScale, sway);
        }

        drawSpriteAtGridPosition(sprite.texture, flowerData.gridX, flowerData.gridY, source, sprite.scale, worldTint, gridOffset, gridScale, sway);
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
        if (discTexture(&glowDiscTex, GLOW_DENSITY)) |disc| {
            const r = (26 + 8 * pulse) * gridScale / 3.0 * 2.0;
            drawDisc(disc, cx, cy - 10 * gridScale / 3.0, r, r * 0.7, rl.Color.init(255, 226, 120, @intFromFloat(120 + 80 * pulse)));
        }
        const bob = @sin(time * 4.0) * 3.0 * gridScale / 3.0;
        const gold = rl.Color.init(255, 222, 96, 255);
        drawSpriteAtGridPosition(textures.rose, gx, gy, rl.Rectangle.init(128, 0, 32, 32), 2.4 + 0.2 * pulse, gold, gridOffset, gridScale, bob);
        // Timer ring.
        const frac = std.math.clamp(golden_flower.lifeLeft / golden_flower.LIFETIME, 0, 1);
        const rr = 22 * gridScale / 3.0 * 2.0;
        rl.drawRing(rl.Vector2.init(cx, cy - 20 * gridScale / 3.0), rr - 2.5, rr, -90, -90 + 360 * frac, 40, rl.Color.init(255, 240, 180, 230));
    }

    buildBeeRenderList(world, gridScale);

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
        if (discTexture(&shadowDiscTex, SHADOW_DENSITY)) |disc| {
            for (0..beeRenderCount) |i| {
                const bee = beeRenderList[i];
                const phase = @as(f32, @floatFromInt(i)) * 0.7;
                const bob = @sin(time * 2.0 + phase) * 2.2 * beeScale;
                const cx = bee.x + 16 * beeScale;
                const lift = std.math.clamp(-bob / (3.0 * beeScale), -1.0, 1.0);
                const shadowScale = 1.0 - 0.25 * lift;
                const alpha: u8 = @intFromFloat(60 * (1.0 - 0.35 * lift));
                drawDisc(disc, cx, bee.y + 26 * beeScale, 8.5 * beeScale * shadowScale, 3.2 * beeScale * shadowScale, rl.Color.init(0, 0, 0, alpha));
            }
        }

        // Pass 2 — warm glow on pollen-carriers so laden bees are easy to track.
        if (discTexture(&glowDiscTex, GLOW_DENSITY)) |disc| {
            for (0..beeRenderCount) |i| {
                const bee = beeRenderList[i];
                if (!bee.carryingPollen) continue;
                const phase = @as(f32, @floatFromInt(i)) * 0.7;
                const bob = @sin(time * 2.0 + phase) * 2.2 * beeScale;
                const cx = bee.x + 16 * beeScale;
                const r = 16 * beeScale;
                drawDisc(disc, cx, bee.y + bob + 14 * beeScale, r, r, rl.Color.init(255, 226, 120, 90));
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
            const bob = @sin(time * 2.0 + phase) * 2.2 * beeScale;
            const buzz = 1.0 + 0.06 * @sin(time * 26.0 + phase);
            const drawScale = beeScale * buzz;

            const base = if (bee.carryingPollen) pollenColor else bee.color;
            const color = rl.colorTint(base, worldTint);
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
    drawEllipseSoft(cx, cy, rx, ry, @intFromFloat(alphaScale * 255));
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

fn drawEllipseSoft(cx: f32, cy: f32, rx: f32, ry: f32, alpha: u8) void {
    if (discTexture(&shadowDiscTex, SHADOW_DENSITY)) |disc| {
        drawDisc(disc, cx, cy, rx, ry, rl.Color.init(0, 0, 0, alpha));
    } else {
        rl.drawEllipse(@intFromFloat(cx), @intFromFloat(cy), rx, ry, rl.Color.init(0, 0, 0, alpha));
    }
}

/// One textured quad: the soft disc stretched to an ellipse centred at (cx, cy).
fn drawDisc(disc: rl.Texture, cx: f32, cy: f32, rx: f32, ry: f32, tint: rl.Color) void {
    const source = rl.Rectangle.init(0, 0, @floatFromInt(disc.width), @floatFromInt(disc.height));
    const destination = rl.Rectangle.init(cx - rx, cy - ry, rx * 2, ry * 2);
    rl.drawTexturePro(disc, source, destination, rl.Vector2.init(0, 0), 0, tint);
}

/// Linear sweep of the dense bee store: frustum-cull, cap at MAX_BEES.
fn buildBeeRenderList(world: *World, zoom: f32) void {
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
    rl.drawTexturePro(bh.texture, src, rl.Rectangle.init(x, y, size, size), rl.Vector2.init(0, 0), 0, tint);
    if (hive.mill) {
        const blade = 17 * pixel;
        const pivot = rl.Vector2.init(blade / 2, blade / 2);
        const rotor = rl.Rectangle.init(x + 10.5 * pixel, y + 21.5 * pixel, blade, blade);
        rl.drawTexturePro(bh.texture, rl.Rectangle.init(Hive.frames * Hive.size, 0, 17, 17), rotor, pivot, @mod(time * 36, 360), tint);
    }
}

/// Pulsing ring on the ground under a hovered rotten flower: "click to clear".
fn drawClearHint(gridX: f32, gridY: f32, gridOffset: rl.Vector2, gridScale: f32, time: f32) void {
    const tilePos = utils.isoToXY(gridX, gridY, 32, 32, gridOffset.x, gridOffset.y, gridScale);
    const cx = tilePos.x + 16 * gridScale;
    const cy = tilePos.y + 8 * gridScale;
    const pulse = 1.0 + 0.08 * @sin(time * 5.0);
    const rx = 15 * gridScale / 3.0 * 3.0 * pulse;
    drawEllipseRing(cx, cy, rx, rx * 0.5, @max(1.5, 1.2 * gridScale), rl.Color.init(243, 139, 168, 220));
}
