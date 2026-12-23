//! Small, reusable vignettes printed on the handbook pages. Sprites come
//! from the meadow atlases. No per-page textures or bee population queries.
const rl = @import("raylib");
const paint_color = @import("../color.zig");
const std = @import("std");
const book = @import("../handbook.zig");
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;
const icons = @import("icons.zig");
const text = @import("../text.zig");
const reporters = @import("reporters.zig");
const C = @import("../theme.zig").CatppuccinMocha.Color;
const clock = @import("../clock.zig");
const R = rl.Rectangle.init;
const V = rl.Vector2.init;
const ink = rl.Color.init(59, 43, 62, 255);

fn sprite(tex: rl.Texture, src: rl.Rectangle, x: f32, y: f32, s: f32, color: rl.Color) void {
    rl.drawTexturePro(tex, src, R(@round(x - s / 2), @round(y - s / 2), s, s), V(0, 0), 0, color);
}

fn bee(tex: *const Textures, x: f32, y: f32, s: f32, color: rl.Color) void {
    sprite(tex.bee, R(0, 0, 32, 32), x, y, s, color);
}

fn flower(tex: *const Textures, kind: Flowers, x: f32, y: f32, s: f32) void {
    sprite(tex.getFlowerTexture(kind), R(128, 0, 32, 32), x, y, s, rl.Color.white);
}

/// The outline of a flower nobody has seen.
pub fn shadow(tex: *const Textures, kind: Flowers, x: f32, y: f32, s: f32) void {
    sprite(tex.getFlowerTexture(kind), R(128, 0, 32, 32), x, y, s, ink);
}

pub fn tinyBook(x: f32, y: f32, s: f32) void {
    rl.drawRectangleRec(R(x - 9 * s, y - 6 * s, 18 * s, 13 * s), ink);
    rl.drawRectangleRec(R(x - 8 * s, y - 5 * s, 16 * s, 11 * s), C.peach);
    for ([_]f32{ -7, 1 }) |dx| {
        rl.drawRectangleRec(R(x + dx * s, y - 6 * s, 6 * s, 10 * s), C.yellow);
        rl.drawRectangleRec(R(x + dx * s, y - 5 * s, 6 * s, 8 * s), C.rosewater);
        for (0..3) |i| rl.drawRectangleRec(R(x + (dx + 1) * s, y + (@as(f32, @floatFromInt(i)) * 2 - 4) * s, 4 * s, s), C.maroon);
    }
    rl.drawRectangleRec(R(x - s, y - 5 * s, 2 * s, 11 * s), ink);
    rl.drawRectangleRec(R(x + 4 * s, y + s, 2 * s, 7 * s), C.red);
}

fn butterfly(x: f32, y: f32, s: f32, color: rl.Color) void {
    for ([_]f32{ -1, 1 }) |d| {
        rl.drawCircleV(V(x + d * 4 * s, y - 3 * s), 5 * s, ink);
        rl.drawCircleV(V(x + d * 4 * s, y - 3 * s), 4 * s, color);
        rl.drawCircleV(V(x + d * 4 * s, y - 4 * s), 1.4 * s, C.rosewater);
        rl.drawCircleV(V(x + d * 3 * s, y + 3 * s), 3.6 * s, ink);
        rl.drawCircleV(V(x + d * 3 * s, y + 3 * s), 2.6 * s, color);
    }
    rl.drawRectangleRec(R(x - s, y - 3 * s, 2 * s, 8 * s), ink);
}

pub fn tab(tex: *const Textures, chapter: book.Chapter, x: f32, y: f32, s: f32) void {
    switch (chapter) {
        .start => sprite(tex.beehive, R(0, 0, 48, 48), x, y - 3 * s, 49 * s, rl.Color.white),
        .garden => flower(tex, .rose, x, y, 34 * s),
        .recipes => {
            shadow(tex, .poppy, x, y, 34 * s);
            const mark = 14 * s;
            text.draw("?", @intFromFloat(x - mark / 4), @intFromFloat(y - mark / 2), @intFromFloat(mark), C.yellow);
        },
        .bees => bee(tex, x, y, 35 * s, rl.Color.white),
        .honey => icons.drawHoneyDropOutlined(x, y + 4 * s, 9 * s, C.yellow, ink),
        .meadow => butterfly(x, y, 1.35 * s, C.sky),
        .research => icons.drawAura(x, y, 11 * s, paint_color.hex(0x9362b4ff)),
        .discoveries => icons.drawCrown(x, y, 25 * s, paint_color.hex(0xc66a39ff), C.pink),
    }
}

pub fn host(chapter: book.Chapter) reporters.Host {
    return switch (chapter) {
        .meadow => .misty,
        .garden, .recipes => .bud,
        .bees, .honey => .polly,
        else => .bea,
    };
}

fn dots(x: f32, y: f32, w: f32) void {
    for (1..5) |i| rl.drawRectangleRec(R(x + w * @as(f32, @floatFromInt(i)) / 5 - 2, y - 2, 4, 4), paint_color.hex(0x90735cff));
}

pub fn illustrate(tex: *const Textures, page: book.Page, r: rl.Rectangle, available: bool) void {
    const t: f32 = @floatCast(clock.time());
    const x = r.x + r.width / 2;
    const y = r.y + r.height / 2;
    const s = @min(1.1, r.height / 94);
    const gap = @min(132 * s, r.width * 0.31);
    const left = x - gap;
    const right = x + gap;
    const bob = @sin(t * 2) * 3;
    const green = paint_color.hex(0xbad8aaff);
    const blue = paint_color.hex(0xadd8ddff);
    const pink = paint_color.hex(0xf0c6b1ff);
    const color = switch (page.chapter()) {
        .meadow, .start => blue,
        .research, .discoveries, .honey => pink,
        .garden, .recipes, .bees => green,
    };
    rl.drawRectangleRounded(r, 0.14, 4, color);
    for (0..12) |i| {
        const px = r.x + 12 + @mod(@as(f32, @floatFromInt(i)) * 79, r.width - 24);
        const py = r.y + 9 + @mod(@as(f32, @floatFromInt(i)) * 43, r.height - 18);
        rl.drawRectangleRec(R(px, py, 4, 4), paint_color.fade(rl.Color.white, 0.44));
    }
    if (!available) {
        rl.drawRectangleRec(R(x - 12 * s, r.y, 24 * s, r.height), paint_color.hex(0xac4d54ff));
        rl.drawCircleV(V(x, y), 31 * s, ink);
        rl.drawCircleV(V(x, y), 28 * s, C.maroon);
        rl.drawCircleV(V(x, y), 23 * s, paint_color.hex(0xac4d54ff));
        bee(tex, x, y, 46 * s, C.yellow);
        return;
    }
    switch (page) {
        .loop, .camera, .planting, .wilt => {
            dots(left + 33 * s, y, gap - 66 * s);
            dots(x + 33 * s, y, gap - 66 * s);
            if (page == .wilt) {
                sprite(tex.wilted, R(0, 0, 32, 32), left, y, 79 * s, rl.Color.white);
                icons.drawHoneyDropOutlined(x, y + 8 * s, 17 * s, C.yellow, ink);
                flower(tex, .tulip, right, y, 76 * s);
            } else if (page == .planting) {
                for (0..3) |i| sprite(tex.rose, R(64 * @as(f32, @floatFromInt(i)), 0, 32, 32), left + @as(f32, @floatFromInt(i)) * gap, y, 76 * s, rl.Color.white);
            } else {
                flower(tex, .rose, left, y, 74 * s);
                bee(tex, x, y + bob, 72 * s, rl.Color.white);
                sprite(tex.beehive, R(0, 0, 48, 48), right, y - 9 * s, 98 * s, rl.Color.white);
            }
        },
        .clusters, .hybrids, .supers, .dandelion, .pink_tulip, .poppy, .red_tulip, .hyacinth, .iris => {
            if (page == .supers) {
                for (0..4) |i| flower(tex, .rose, left + @as(f32, @floatFromInt(i % 2)) * 33 * s, y + (@as(f32, @floatFromInt(i / 2)) - 0.5) * 34 * s, 39 * s);
                icons.drawArrow(x, y, 11 * s, .right, ink);
                flower(tex, .rose, right - 12 * s, y, 88 * s);
            } else {
                flower(tex, .rose, left, y, 78 * s);
                if (page == .hybrids) shadow(tex, .pink_tulip, x, y, 78 * s) else flower(tex, .rose, x, y, 78 * s);
                flower(tex, if (page == .hybrids) .tulip else .rose, right, y, 78 * s);
                if (page == .hybrids) {
                    icons.drawArrow(x - gap * 0.5, y, 8 * s, .right, ink);
                    icons.drawArrow(x + gap * 0.5, y, 8 * s, .left, ink);
                }
            }
        },
        .roles, .profiles => {
            for ([_]rl.Color{ rl.Color.white, C.blue, C.green, C.pink }, 0..) |c, i| {
                const n: f32 = @floatFromInt(i);
                bee(tex, x + (n - 1.5) * gap * 0.74, y + @sin(t * 2 + n) * 4, 68 * s, c);
            }
        },
        .exchange, .storage => {
            for (0..7) |i| {
                const n: f32 = @floatFromInt(i);
                const h = ([_]f32{ 18, 30, 16, 38, 29, 47, 60 })[i] * s;
                const px = x + (n - 3) * gap * 0.23;
                rl.drawRectangleRec(R(px - 6 * s, y + 31 * s - h, 12 * s, h), ink);
                rl.drawRectangleRec(R(px - 4 * s, y + 34 * s - h, 8 * s, h - 5 * s), C.yellow);
            }
            icons.drawHoneyDropOutlined(left, y + 8 * s, 17 * s, C.yellow, ink);
            bee(tex, right, y + bob, 61 * s, rl.Color.white);
        },
        .weather, .seasons => {
            flower(tex, .hyacinth, left, y, 72 * s);
            flower(tex, .tulip, right, y, 72 * s);
            if (page == .weather) {
                for (0..8) |i| {
                    const n: f32 = @floatFromInt(i);
                    rl.drawRectangleRec(R(x + (n - 3.5) * 14 * s, r.y + 5 + @mod(n * 19 + t * 30, r.height - 20), 4, 10), paint_color.hex(0x537eaeff));
                }
                flower(tex, .rose, x, y, 76 * s);
            } else butterfly(x, y + bob, 3.1 * s, C.pink);
        },
        .television, .discoveries => {
            const f: i32 = if (r.height >= 88) 4 else 3;
            for ([_]reporters.Host{ .bud, .bea, .misty }, 0..) |h, i| reporters.draw(h, @as(i32, @intFromFloat(left + @as(f32, @floatFromInt(i)) * gap)) - 9 * f, @as(i32, @intFromFloat(y)) - 9 * f, f, i == 1);
        },
        .research => {
            rl.drawLineEx(V(left, y), V(right, y), 4, ink);
            for ([_]rl.Color{ C.green, C.yellow, C.mauve }, 0..) |c, i| {
                const cx = left + @as(f32, @floatFromInt(i)) * gap;
                rl.drawPoly(V(cx, y), 6, 33 * s, 0, ink);
                rl.drawPoly(V(cx, y), 6, 29 * s, 0, c);
            }
            bee(tex, left, y, 52 * s, rl.Color.white);
            icons.drawHoneyDropOutlined(x, y + 7 * s, 13 * s, C.yellow, ink);
            icons.drawCrown(right, y, 37 * s, ink, C.peach);
        },
        .jelly, .visitors => {
            bee(tex, left, y + bob, 62 * s, C.pink);
            icons.drawCrown(x, y, 74 * s, ink, C.yellow);
            bee(tex, right, y - bob, 62 * s, C.lavender);
        },
    }
}
