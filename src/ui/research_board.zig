//! Interactive honeycomb. Selecting a cell is deliberately separate from
//! buying it, so dragging and exploring cannot spend honey.
const std = @import("std");
const rl = @import("raylib");
const text = @import("../text.zig");
const input = @import("../input.zig");
const tr = @import("../localization.zig").tr;
const scale = @import("../ui_scale.zig");
const Palette = @import("../theme.zig").Ui;
const upgrade_tree = @import("../upgrade_tree.zig");
const model = @import("../upgrade_browser.zig");
const map = @import("../research_map.zig");
const Textures = @import("../textures.zig").Textures;
const widgets = @import("widgets.zig");
const icons = @import("icons.zig");
const V = rl.Vector2.init;
const R = rl.Rectangle.init;

pub const Board = struct {
    view: map.View = .{},
    drag: ?rl.Vector2 = null,
    moved: bool = false,

    pub fn draw(self: *Board, catalog: model.Catalog, textures: *const Textures, area: rl.Rectangle, selected: model.Id, focus: bool) model.Id {
        const C = Palette;
        const canvas = R(area.x, area.y, area.width, area.height - 42);
        const dt = @min(0.1, rl.getFrameTime());
        const mouse = input.pointerPos();
        const inside = rl.checkCollisionPointRec(mouse, canvas);
        const pad = input.gamepadActive();
        var chosen = selected;
        var refocus = focus;
        for (std.enums.values(input.Dir)) |dir| {
            const key: rl.KeyboardKey = switch (dir) {
                .up => .up,
                .down => .down,
                .left => .left,
                .right => .right,
            };
            if (input.dpadPressed(dir) or rl.isKeyPressed(key)) {
                chosen = map.neighbor(chosen, dir);
                refocus = true;
            }
        }
        var pan = V(0, 0);
        if (pad) {
            const stick = input.menuPan();
            pan = V(-stick.x, -stick.y);
        }
        if (inside and !focus) self.view.wheel(rl.getMouseWheelMoveV().y, rl.getTime());
        self.view.adjust(input.zoomAxis() * dt * 1.1);

        const options: widgets.ButtonOpts = .{ .face = C.surface0, .textColor = C.text, .fontSize = 16 };
        const y = canvas.y + canvas.height + 6;
        if (widgets.buttonEx(R(area.x, y, 38, 36), "-", options)) self.view.adjust(-0.2);
        if (widgets.buttonEx(R(area.x + 44, y, 92, 36), tr("Center", "Centrar"), options) or input.cinematicPressed() or rl.isKeyPressed(.home)) {
            self.view = .{};
            refocus = true;
        }
        if (widgets.buttonEx(R(area.x + 142, y, 38, 36), "+", options)) self.view.adjust(0.2);
        if (area.width >= 580) {
            const legend = [_][:0]const u8{ tr("Ready", "Pronta"), tr("Saving", "Juntando"), tr("Level", "Nível"), tr("Max", "Máx."), tr("Locked", "Bloqueada") };
            const colors = [_]rl.Color{ C.green, C.yellow, C.mauve, C.gold, C.overlay1 };
            const pitch = (area.width - 193) / legend.len;
            for (legend, colors, 0..) |title, color, i| {
                const x = area.x + 194 + pitch * @as(f32, @floatFromInt(i));
                rl.drawPoly(V(x, y + 17), 6, 6, 30, color);
                text.draw(title, @intFromFloat(x + 10), @intFromFloat(y + 10), if (pitch < 82) 12 else 14, color);
            }
        } else {
            text.draw(rl.textFormat("%d%%", .{@as(c_int, @intFromFloat(@round(self.view.zoom * 100)))}), @intFromFloat(area.x + 196), @intFromFloat(y + 10), 15, C.text);
        }

        // Pointer press selects on release. A drag must never select a cell
        // as the map slides beneath the pointer.
        if (inside and input.confirmPressed() and !pad) {
            self.drag = mouse;
            self.moved = false;
            input.consumeConfirm();
        }
        var click = inside and pad and input.confirmPressed();
        if (self.drag) |origin| {
            if (input.confirmReleased() or !input.confirmDown() or pad) {
                click = inside and input.confirmReleased() and !self.moved and !pad;
                self.drag = null;
            } else if (self.moved or @abs(mouse.x - origin.x) + @abs(mouse.y - origin.y) >= 5) {
                self.moved = true;
                pan = V(mouse.x - origin.x, mouse.y - origin.y);
                self.drag = mouse;
            }
        }
        self.view.update(canvas, dt, chosen, refocus, pan);
        const step = self.view.spacing(canvas);
        const radius = self.view.radius(canvas);
        const captions = step.x >= 88 and step.y >= 73;
        if (refocus) {
            const pos = self.view.point(canvas, map.slot(chosen));
            // Rest the tip on the rim so the stick cursor leaves the icon visible.
            input.warpCursor(V(pos.x + radius * 0.68, pos.y + radius * 0.24));
        }
        var hot: ?model.Id = null;
        if (inside and !refocus) {
            for (map.slots) |cell| {
                const p = self.view.point(canvas, cell);
                const hitW = @min(step.x - 2, if (captions) step.x * 0.93 else radius * 2.3);
                if (rl.checkCollisionPointRec(mouse, R(p.x - hitW / 2, p.y - radius - 3, hitW, radius * 2 + if (captions) @as(f32, 22) else 6))) {
                    hot = cell.id;
                    if (click) {
                        input.consumeConfirm();
                        chosen = cell.id;
                    }
                    break;
                }
            }
        }

        rl.drawRectangleRounded(canvas, 0.05, 5, C.crust);
        scale.beginScissor(canvas.x, canvas.y, canvas.width, canvas.height);
        defer scale.endScissor();
        const path = map.ancestors(chosen);
        for (&upgrade_tree.NODES, 0..) |*node, i| {
            if (node.id == upgrade_tree.ROOT_ID) continue;
            for (node.prereqs) |req| {
                if (req.id == upgrade_tree.ROOT_ID) continue;
                const parent = self.view.point(canvas, map.slot(req.id));
                const child = self.view.point(canvas, map.slot(node.id));
                const lit = path.isSet(i);
                const color = if (lit) (if (catalog.state.prereqMet(req)) C.green else C.yellow) else if (catalog.state.prereqMet(req)) C.teal else C.surface2;
                connection(parent, child, radius, color, lit);
            }
        }
        for (map.slots) |cell| {
            const p = self.view.point(canvas, cell);
            const offer = catalog.offer(cell.id);
            const active = chosen == cell.id;
            const hovered = cell.id == hot;
            const tint = rim(offer);
            if (active or hovered) {
                rl.drawPoly(p, 6, radius + (if (active) @as(f32, 5) else 3), 0, if (active) C.text else C.overlay1);
                rl.drawPoly(p, 6, radius + 2, 0, C.crust);
            }
            rl.drawPoly(p, 6, radius, 0, tint);
            rl.drawPoly(p, 6, radius - (if (active) @as(f32, 3.5) else 2.5), 0, if (active or hovered) C.surface1 else if (offer.status == .locked) C.base else C.surface0);
            drawNodeIcon(textures, offer.node, p.x, p.y, radius / 15, offer.status != .locked);
            badge(offer, p, radius, tint);
            if (captions) {
                const title = shortName(cell.id);
                var size: i32 = if (step.x >= 135) 16 else 14;
                while (size > 11 and text.measure(title, size) > @as(i32, @intFromFloat(step.x - 4))) size -= 1;
                const w: f32 = @floatFromInt(text.measure(title, size));
                const labelY = p.y + radius + 3;
                rl.drawRectangleRec(R(p.x - w / 2 - 2, labelY, w + 4, @as(f32, @floatFromInt(size)) + 2), C.crust);
                text.draw(title, @intFromFloat(p.x - w / 2), @intFromFloat(labelY), size, if (active) C.yellow else if (offer.status == .locked) C.subtext0 else C.text);
            }
        }
        return chosen;
    }
};

fn rim(offer: model.Offer) rl.Color {
    const C = Palette;
    if (offer.status == .maxed) return C.gold;
    if (offer.level > 0) return C.mauve;
    return switch (offer.status) {
        .ready => C.green,
        .saving, .storage => C.yellow,
        else => C.overlay0,
    };
}

fn connection(from: rl.Vector2, to: rl.Vector2, radius: f32, tint: rl.Color, lit: bool) void {
    const dx = to.x - from.x;
    const dy = to.y - from.y;
    const len = @sqrt(dx * dx + dy * dy);
    const ux = dx / len;
    const uy = dy / len;
    rl.drawLineEx(from, to, if (lit) 4 else 2, tint);
    const reach = if (dy < 0 and @abs(dx) < @abs(dy)) len * 0.47 else @max(len / 2, len - radius - 6);
    const tip = V(from.x + reach * ux, from.y + reach * uy);
    const s = @min(6, radius * 0.23);
    for ([_]f32{ -1, 1 }) |d| {
        rl.drawLineEx(tip, V(tip.x - ux * s + uy * s * d, tip.y - uy * s - ux * s * d), if (lit) 3 else 2, tint);
    }
}

fn badge(offer: model.Offer, p: rl.Vector2, r: f32, tint: rl.Color) void {
    const C = Palette;
    const x = p.x + r * 0.68;
    const y = p.y - r * 0.6;
    const s = std.math.clamp(r / 22, 0.7, 1.18);
    const side = 8 * s;
    const color = if (offer.status == .locked) C.subtext1 else if (offer.status == .ready) C.green else tint;
    const face = if (offer.level > 0 and !offer.done()) C.mauve else color;
    rl.drawCircleV(V(x, y), side + 1.5, C.crust);
    rl.drawCircleV(V(x, y), side, face);
    if (offer.level > 0 and !offer.done()) {
        const lv = rl.textFormat("%d", .{@as(c_int, offer.level)});
        const size: i32 = if (offer.level >= 10) 10 else 12;
        text.draw(lv, @as(i32, @intFromFloat(x)) - @divFloor(text.measure(lv, size), 2), @intFromFloat(y - @as(f32, @floatFromInt(size)) / 2), size, C.crust);
        if (offer.status == .ready) rl.drawCircleV(V(p.x - r * 0.66, y), 3.5 * s, C.green);
        return;
    }
    switch (offer.status) {
        .locked => {
            rl.drawRectangleRec(R(x - 4 * s, y - s, 8 * s, 6 * s), C.crust);
            rl.drawRectangleRec(R(x - 3 * s, y - 5 * s, 6 * s, 5 * s), C.crust);
            rl.drawRectangleRec(R(x - s, y - 3 * s, 2 * s, 2 * s), face);
        },
        .owned => {
            rl.drawLineEx(V(x - 4 * s, y), V(x - s, y + 3 * s), 2.5 * s, C.crust);
            rl.drawLineEx(V(x - s, y + 3 * s), V(x + 4 * s, y - 3 * s), 2.5 * s, C.crust);
        },
        .maxed => {
            for (0..5) |i| {
                const a = @as(f32, @floatFromInt(i)) * 2 * std.math.pi / 5;
                const tip = V(x + @sin(a) * 6.6 * s, y - @cos(a) * 6.6 * s);
                const left = V(x + @sin(a - 0.63) * 3 * s, y - @cos(a - 0.63) * 3 * s);
                const right = V(x + @sin(a + 0.63) * 3 * s, y - @cos(a + 0.63) * 3 * s);
                rl.drawTriangle(tip, left, right, C.crust);
                rl.drawTriangle(V(x, y), right, left, C.crust);
            }
        },
        .ready => {
            rl.drawRectangleRec(R(x - 4 * s, y - s, 8 * s, 2 * s), C.crust);
            rl.drawRectangleRec(R(x - s, y - 4 * s, 2 * s, 8 * s), C.crust);
        },
        .storage, .saving => icons.drawHoneyDrop(x, y + 2 * s, 4 * s, C.crust),
    }
}

fn shortName(id: model.Id) [:0]const u8 {
    return switch (id) {
        1 => tr("Doubler", "Duplicador"),
        24 => tr("Boost", "Impulso"),
        4 => tr("Swift", "Veloz"),
        5 => tr("Efficient", "Eficiente"),
        6 => tr("Gardener", "Jardineira"),
        26 => tr("Green thumb", "Dedo verde"),
        27 => tr("Compost", "Adubo"),
        28 => tr("Scouts", "Batedoras"),
        36 => tr("Train worker", "Tr. operária"),
        37 => tr("Train swift", "Tr. veloz"),
        38 => tr("Train efficient", "Tr. eficiente"),
        39 => tr("Train gardener", "Tr. jardineira"),
        7 => tr("Grow speed", "Velocidade"),
        10 => tr("Grid ring", "Expansão"),
        32 => tr("Bulk buy", "Atacado"),
        13 => tr("Storage", "Armazém"),
        29 => tr("Fertile soil", "Solo fértil"),
        31 => tr("Hardy blooms", "Resistência"),
        30 => tr("Vitality", "Vitalidade"),
        33 => tr("Night shift", "Noturno"),
        34 => tr("Tailwind", "Vento"),
        35 => tr("Bags", "Alforjes"),
        16 => "Aura",
        25 => tr("Reach", "Alcance"),
        19 => tr("Prestige", "Prestígio"),
        20 => tr("Instant grow", "Crescer"),
        40 => tr("Eraser", "Borracha"),
        21 => tr("Supers", "Superflores"),
        else => unreachable,
    };
}

/// Small effect glyph on the node's left edge, from the shared primitive
/// icons plus the bee/flower sprites. Locked nodes draw it dimmed.
pub fn drawNodeIcon(textures: *const Textures, node: *const upgrade_tree.Node, cx: f32, cy: f32, s: f32, unlocked: bool) void {
    const C = Palette;
    const dim = C.overlay0;
    switch (node.effect) {
        .honey_factor_mul => icons.drawHoneyDrop(cx, cy + 3 * s, 6 * s, if (unlocked) C.honey else dim),
        .storage_add => {
            // Honey pot: body + lid.
            const col = if (unlocked) C.peach else dim;
            const w = 13 * s;
            rl.drawRectangleRounded(rl.Rectangle.init(cx - w / 2, cy - 3 * s, w, 9 * s), 0.5, 4, col);
            rl.drawRectangleRounded(rl.Rectangle.init(cx - w / 2 - 1.5 * s, cy - 7 * s, w + 3 * s, 4 * s), 0.6, 4, col);
        },
        .bee_unlock_worker, .bee_unlock_swift, .bee_unlock_efficient, .bee_unlock_gardener, .bee_lifespan_mul, .bulk_buy_tier, .bee_speed_mul, .bee_carry_add, .bee_training => {
            // Bees keep their meadow colours in every style.
            const Bee = @import("../theme.zig").CatppuccinMocha.Color;
            const accent = switch (node.effect) {
                .bee_unlock_swift => Bee.blue,
                .bee_unlock_efficient => Bee.green,
                .bee_unlock_gardener => Bee.pink,
                .bee_lifespan_mul => Bee.teal,
                .bulk_buy_tier => Bee.yellow,
                .bee_speed_mul => Bee.sky,
                .bee_carry_add => Bee.peach,
                // Drills wear their type's colour so the column reads as
                // "one per bee".
                .bee_training => switch (upgrade_tree.trainingType(node.id) orelse 0) {
                    1 => Bee.blue,
                    2 => Bee.green,
                    3 => Bee.pink,
                    else => Bee.text,
                },
                else => Bee.text,
            };
            const size = 22 * s;
            rl.drawTexturePro(
                textures.bee,
                rl.Rectangle.init(0, 0, 32, 32),
                rl.Rectangle.init(cx - size / 2, cy - size / 2, size, size),
                rl.Vector2.init(0, 0),
                0,
                if (unlocked) accent else dim,
            );
        },
        .gardener_chance, .gardener_compost, .gardener_sow, .growth_cd_sub, .growth_boost_unlock, .flower_growth_mul, .rot_chance_sub => icons.drawSprout(cx, cy + 7 * s, 14 * s, if (unlocked) C.green else dim),
        .grid_expand => {
            // Isometric tile diamond (both windings so culling can't hide it).
            const col = if (unlocked) C.lavender else dim;
            const rx = 9 * s;
            const ry = 6 * s;
            const top = rl.Vector2.init(cx, cy - ry);
            const left = rl.Vector2.init(cx - rx, cy);
            const right = rl.Vector2.init(cx + rx, cy);
            const bottom = rl.Vector2.init(cx, cy + ry);
            for ([_][3]rl.Vector2{ .{ top, left, right }, .{ bottom, right, left } }) |p| {
                rl.drawTriangle(p[0], p[1], p[2], col);
                rl.drawTriangle(p[2], p[1], p[0], col);
            }
        },
        .lab_aura, .aura_reach => icons.drawAura(cx, cy, 8 * s, if (unlocked) C.lavender else dim),
        .night_penalty_sub => {
            // Full moon with craters, echoing the night sky's moon.
            const col = if (unlocked) C.lavender else dim;
            const crater = if (unlocked) C.overlay1 else C.surface1;
            rl.drawCircle(@intFromFloat(cx), @intFromFloat(cy), 7 * s, col);
            rl.drawCircle(@intFromFloat(cx - 2 * s), @intFromFloat(cy - 1.5 * s), 1.5 * s, crater);
            rl.drawCircle(@intFromFloat(cx + 2 * s), @intFromFloat(cy + 1.5 * s), 2 * s, crater);
            rl.drawCircle(@intFromFloat(cx + 0.5 * s), @intFromFloat(cy - 4 * s), 1.2 * s, crater);
        },
        .prestige_unlock => {
            // Crown dots, same motif as the prestige card.
            const col1 = if (unlocked) C.mauve else dim;
            const col2 = if (unlocked) C.pink else dim;
            rl.drawCircle(@intFromFloat(cx - 6 * s), @intFromFloat(cy + 2 * s), 3 * s, col1);
            rl.drawCircle(@intFromFloat(cx), @intFromFloat(cy - 3 * s), 3.5 * s, col2);
            rl.drawCircle(@intFromFloat(cx + 6 * s), @intFromFloat(cy + 2 * s), 3 * s, col1);
        },
        .flower_removal_unlock => {
            const col = if (unlocked) C.peach else dim;
            icons.drawSprout(cx, cy + 7 * s, 14 * s, col);
            rl.drawLineEx(rl.Vector2.init(cx - 8 * s, cy + 8 * s), rl.Vector2.init(cx + 8 * s, cy - 8 * s), 2 * s, if (unlocked) C.red else dim);
        },
        .super_flower_unlock => {
            // Bloomed rose frame (state 4 of the 5-frame sheet).
            const size = 20 * s;
            rl.drawTexturePro(
                textures.getFlowerTexture(.rose),
                rl.Rectangle.init(128, 0, 32, 32),
                rl.Rectangle.init(cx - size / 2, cy - size / 2, size, size),
                rl.Vector2.init(0, 0),
                0,
                if (unlocked) rl.Color.white else dim,
            );
        },
    }
}
