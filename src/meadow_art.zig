//! Bake pixel variants once so terrain and hive additions share texture batches.
const std = @import("std");
const paint_color = @import("color.zig");
const rl = @import("raylib");
const assets = @import("assets.zig");

fn stamp(dst: *rl.Image, x: i32, y: i32, rows: []const []const u8) void {
    for (rows, 0..) |row, j| for (row, 0..) |ch, i| {
        const rgba: u32 = switch (ch) {
            'g' => 0x5caa83ff,
            'l' => 0xb6ec9cff,
            'd' => 0x477a72ff,
            'p' => 0x9298aeff,
            'w' => 0xdcdde3ff,
            'b' => 0x452d40ff,
            'a' => 0xc67949ff,
            'y' => 0xffc857ff,
            'h' => 0xffef9aff,
            'o' => 0x884c46ff,
            'v' => 0x409eb4ff,
            'u' => 0x475482ff,
            'r' => 0xf27793ff,
            't' => 0x72ebdeff,
            else => continue,
        };
        rl.imageDrawPixel(dst, x + @as(i32, @intCast(i)), y + @as(i32, @intCast(j)), paint_color.hex(rgba));
    };
}

// Independent additions keep prestige cosmetics from masking run upgrades.
pub const Hive = packed struct(u5) {
    storage: bool,
    mill: bool,
    loft: bool,
    lab: bool,
    royal: bool,

    pub const size = 48;
    pub const frames = 32;

    // Hit only the painted building. Moving sails should never steal a
    // click from a neighbouring plot as they swing over it.
    const Mask = std.StaticBitSet(size * size);
    var masks: [frames]Mask = @splat(Mask.initEmpty());

    pub fn contains(self: Hive, rect: rl.Rectangle, point: rl.Vector2) bool {
        if (!rl.checkCollisionPointRec(point, rect)) return false;
        const x: usize = @intFromFloat((point.x - rect.x) * size / rect.width);
        const y: usize = @intFromFloat((point.y - rect.y) * size / rect.height);
        return x < size and y < size and masks[self.index()].isSet(y * size + x);
    }

    pub fn fromLevels(storage: u16, doubler: u16, aura: u16, ascensions: u32) Hive {
        return .{ .storage = storage > 0, .mill = doubler > 0, .loft = storage >= 5, .lab = aura > 0, .royal = ascensions > 0 };
    }

    pub fn index(self: Hive) u5 {
        return @bitCast(self);
    }

    fn paint(self: Hive, dst: *rl.Image, off: i32, src: rl.Image) void {
        if (self.mill) stamp(dst, off + 5, 15, &.{
            "....bbb....", "...bhhyb...", "..bhyyaab..", ".bhyaaaoab.", "bhyaaooooab", "bbbbbbbbbbb",
            ".bhyybyyab.", ".bhyybyyab.", ".bayaayaab.", ".babbbbabb.", ".babwwbaab.", ".babyybaab.",
            ".babbbbaab.", ".baaaaaaab.", "bhhhhhhyyab", "baaooooooab", "bbbbbbbbbbb", ".baaaaaaab.",
            ".baaaaaaab.", ".baaaaaaab.", ".baaaaaaab.", "bhhhhhyyyab", "bbbbbbbbbbb",
        });
        if (self.lab) stamp(dst, off + 31, 10, &.{
            "......b......", ".....bwb.....", ".....btb.....", "......b......", "....bbbbb....", "...bhhyyab...",
            "...bbbbbbb...", "...bwtvvvb...", "...bwtuvvb...", "..bwwtuuvvb..", ".bwtttuuuvvb.", "bwttttttttvvb",
            "bwtwttvvttvvb", "btttttvvttvvb", "bvtttttttvvub", "buvvvvvvvvuub", ".buuuuuuuuub.", "..bbbbbbbbb..",
            ".bhhhyyyyyaab", ".bbbbbbbbbbb.", "..bvvvvvvvb..", "..buwubuwub..", "..butubutub..", "..buuuuuuub..",
            "..buuuuuuub..", "..buuuuuuub..", ".bhhhyyyyyaab", ".bbbbbbbbbbb.",
        });
        rl.imageDraw(dst, src, rl.Rectangle.init(0, 0, 32, 32), rl.Rectangle.init(@floatFromInt(off + 8), 16, 32, 32), rl.Color.white);
        if (self.storage) {
            for ([_]i32{ 2, 33 }) |dx| {
                if (self.loft) stamp(dst, off + dx + 1, 26, &.{
                    "....bbb....", "..bbhhhab..", ".bhhyyyyaab", "bbbbbbbbbbb", "bayaayaayab", "bayyyyyyyab", "bbbbbbbbbbb",
                });
                stamp(dst, off + dx, 32, &.{
                    "..bbbbbbbbb..", ".bhhhhhyyyab.", "bhyyyyyyaaaab", "bbbbbbbbbbbbb",
                    ".bahbbbbbaab.", ".bahbyhybaab.", ".bahbyyybaab.", ".bahbbbbbaab.",
                    ".baaooooooob.", "bhyyyyyyyyyab", "bbbbbbbbbbbbb",
                });
            }
        }
        if (self.royal) {
            // Nest the crown band into the eaves, clear of the mill sails.
            stamp(dst, off + 14, 16, &.{
                "......bbbbbbbb......",
                "....bbhyyyyyyybb....",
                "..bbhyyyyyyyyyaabb..",
                ".bhyyyyyyyyyyyyyaab.",
                "bhhhhhhhhhhhhhyyyyab",
                "baaaaaaaaaaaaaaaaaab",
                "bbbbbbbbbbbbbbbbbbbb",
            });
            stamp(dst, off + 17, 10, &.{
                "......bb......",
                ".....bhhb.....",
                "bb...byyb...bb",
                "bhb.bhyyhb.bhb",
                "byhbhyyyyhbhyb",
                "bayyyybbyyyyab",
                ".bayybttbyyab.",
                ".bhyybttbyyab.",
                ".bhhhhyyhhhab.",
                ".baaaaaaaaaab.",
            });
        }
    }
};

test "crown persists independently of run unlocks" {
    const expect = std.testing.expect;
    try expect(Hive.fromLevels(0, 0, 0, 0).index() == 0);
    try expect(!Hive.fromLevels(4, 0, 0, 0).loft);
    const full = Hive.fromLevels(5, 3, 1, 1);
    try expect(full.storage and full.loft and full.lab and full.mill and full.royal);
    const reset = Hive.fromLevels(0, 0, 0, 1);
    try expect(reset.royal and !reset.storage and !reset.mill and !reset.lab);
}

pub fn hiveAtlas() !rl.Texture {
    const image = try bakeHive();
    defer rl.unloadImage(image);
    return rl.loadTextureFromImage(image);
}

fn bakeHive() !rl.Image {
    const src = try assets.loadImageFromMemory(assets.beehive_png);
    defer rl.unloadImage(src);
    var dst = rl.genImageColor((Hive.frames + 1) * Hive.size, Hive.size, rl.Color.blank);
    for (0..Hive.frames) |i| {
        const h: Hive = @bitCast(@as(u5, @intCast(i)));
        const off: i32 = @intCast(i * Hive.size);
        h.paint(&dst, off, src);
        for (0..Hive.size * Hive.size) |k| {
            const color = rl.getImageColor(dst, off + @as(i32, @intCast(k % Hive.size)), @intCast(k / Hive.size));
            Hive.masks[i].setValue(k, color.a != 0);
        }
    }
    // Mill sails use the last cell, sharing the hive texture batch.
    stamp(&dst, Hive.frames * Hive.size, 0, &.{
        ".......bbb.......", ".......bhb.......", ".......bhb.......", ".......bhb.......", ".......byb.......", ".......byb.......", ".......bab.......",
        "bbbbbbbbbbbbbbbbb", "bhhhhyybybyyhhhhb", "bbbbbbbbbbbbbbbbb", ".......bab.......", ".......byb.......", ".......byb.......", ".......bhb.......",
        ".......bhb.......", ".......bhb.......", ".......bbb.......",
    });
    return dst;
}

test "a poke hits the roof and built extensions but misses empty corners" {
    // Zig's test runner reserves stdout for its protocol.
    rl.setTraceLogLevel(.none);
    defer rl.setTraceLogLevel(.info);
    const image = try bakeHive();
    defer rl.unloadImage(image);
    const basic = Hive.fromLevels(0, 0, 0, 0);
    const full = Hive.fromLevels(5, 3, 1, 1);
    for ([_]f32{ 0.5, 1, 3.25 }) |px| {
        const rect = rl.Rectangle.init(50, 100, px * Hive.size, px * Hive.size);
        const roof = rl.Vector2.init(50 + 24 * px, 100 + 21 * px);
        const corner = rl.Vector2.init(50 + px, 100 + px);
        const annex = rl.Vector2.init(50 + 7 * px, 100 + 36 * px);
        try std.testing.expect(basic.contains(rect, roof) and full.contains(rect, roof));
        try std.testing.expect(!basic.contains(rect, corner) and !full.contains(rect, corner));
        try std.testing.expect(!basic.contains(rect, annex) and full.contains(rect, annex));
    }
}

pub fn grassAtlas() !rl.Texture {
    const src = try assets.loadImageFromMemory(assets.grass_cube_png);
    defer rl.unloadImage(src);
    var dst = rl.genImageColor(256, 32, rl.Color.blank);
    defer rl.unloadImage(dst);
    for (0..8) |i| {
        const off: i32 = @intCast(i * 32);
        rl.imageDraw(&dst, src, rl.Rectangle.init(0, 0, 32, 32), rl.Rectangle.init(@floatFromInt(off), 0, 32, 32), rl.Color.white);
        // Soften the dark seams of the grass diamond, keeping the cliff intact.
        for (0..16) |j| for (0..32) |k| {
            const x: i32 = @intCast(k);
            const y: i32 = @intCast(j);
            const c = rl.getImageColor(src, x, y);
            if (c.a > 0 and c.g < 100 and @abs(2 * x - 31) + 2 * @abs(2 * y - 16) <= 35)
                rl.imageDrawPixel(&dst, off + x, y, rl.Color.init(95, 160, 126, c.a));
        };
        switch (i) {
            1, 5 => stamp(&dst, off + (if (i == 1) @as(i32, 8) else 18), 6, &.{ ".l..l", "lg.g.", " .gg." }),
            2 => stamp(&dst, off + 19, 7, &.{ ".ww..", "wpp.p", ".dd.d" }),
            3, 6 => stamp(&dst, off + (if (i == 3) @as(i32, 11) else 17), 5, &.{ ".lg..", "lg.gl", ".ggg.", "..d.." }),
            4 => stamp(&dst, off + 12, 9, &.{ "l..l.g", ".gg.g." }),
            else => {},
        }
    }
    return rl.loadTextureFromImage(dst);
}

pub fn tileIndex(i: usize, j: usize) usize {
    var key = i *% 0x9e3779b1 +% j *% 0x85ebca77;
    key ^= key >> 16;
    return (key *% 0x27d4eb2d >> 13) & 7;
}
