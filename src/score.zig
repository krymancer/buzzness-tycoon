//! A miniature chamber score for the meadow. All timing is in audio frames.
//! No allocator, locks, gameplay RNG or raylib calls in the renderer.
const std = @import("std");
const Season = @import("almanac.zig").Season;
pub const rate = 32000;
pub const Frame = [2]f32;
pub const Scene = packed struct(u8) {
    season: Season = .spring,
    wet: bool = false,
    night: bool = false,
    butterflies: bool = false,
    spare: u3 = 0,
};

const Instrument = enum { felt, nylon, bass, glass, reed };
const Chord = enum { C, Am, F, G, Dm, Em };
const Bar = struct { harmony: Chord, tune: [6]u8 };

// Six eighth notes per bar. Zero leaves space for the preceding note to ring.
// The opening E–G–A figure comes back in different registers throughout the year.
const songs = [4][8]Bar{
    // Spring — Window Boxes
    .{
        .{ .harmony = .C, .tune = .{ 64, 0, 67, 69, 0, 67 } },
        .{ .harmony = .Am, .tune = .{ 64, 0, 0, 0, 60, 62 } },
        .{ .harmony = .F, .tune = .{ 65, 0, 69, 72, 0, 69 } },
        .{ .harmony = .G, .tune = .{ 67, 0, 0, 62, 0, 0 } },
        .{ .harmony = .Em, .tune = .{ 64, 0, 67, 71, 0, 72 } },
        .{ .harmony = .Am, .tune = .{ 69, 0, 0, 64, 0, 60 } },
        .{ .harmony = .Dm, .tune = .{ 62, 0, 65, 69, 0, 65 } },
        .{ .harmony = .G, .tune = .{ 67, 0, 0, 0, 0, 62 } },
    },
    // Summer — Picnic for Six
    .{
        .{ .harmony = .F, .tune = .{ 0, 69, 72, 76, 0, 72 } },
        .{ .harmony = .G, .tune = .{ 71, 0, 67, 0, 69, 71 } },
        .{ .harmony = .C, .tune = .{ 72, 0, 67, 64, 67, 0 } },
        .{ .harmony = .Am, .tune = .{ 69, 0, 0, 0, 0, 67 } },
        .{ .harmony = .F, .tune = .{ 65, 69, 0, 72, 0, 69 } },
        .{ .harmony = .Dm, .tune = .{ 74, 0, 72, 69, 0, 65 } },
        .{ .harmony = .G, .tune = .{ 67, 0, 69, 71, 0, 74 } },
        .{ .harmony = .C, .tune = .{ 72, 0, 0, 67, 0, 0 } },
    },
    // Autumn — The Last Pear
    .{
        .{ .harmony = .Am, .tune = .{ 69, 0, 67, 64, 0, 0 } },
        .{ .harmony = .Em, .tune = .{ 59, 0, 62, 64, 0, 67 } },
        .{ .harmony = .F, .tune = .{ 65, 0, 0, 60, 0, 57 } },
        .{ .harmony = .C, .tune = .{ 55, 0, 0, 0, 60, 62 } },
        .{ .harmony = .Dm, .tune = .{ 65, 0, 64, 62, 0, 60 } },
        .{ .harmony = .Am, .tune = .{ 57, 0, 60, 64, 0, 0 } },
        .{ .harmony = .F, .tune = .{ 65, 0, 69, 67, 0, 65 } },
        .{ .harmony = .G, .tune = .{ 62, 0, 0, 0, 0, 0 } },
    },
    // Winter — Lantern Snow
    .{
        .{ .harmony = .C, .tune = .{ 76, 0, 0, 74, 0, 0 } },
        .{ .harmony = .Em, .tune = .{ 71, 0, 0, 67, 0, 0 } },
        .{ .harmony = .Am, .tune = .{ 69, 0, 72, 76, 0, 0 } },
        .{ .harmony = .F, .tune = .{ 72, 0, 0, 0, 0, 0 } },
        .{ .harmony = .Dm, .tune = .{ 69, 0, 0, 65, 0, 64 } },
        .{ .harmony = .G, .tune = .{ 62, 0, 67, 71, 0, 0 } },
        .{ .harmony = .C, .tune = .{ 72, 0, 0, 67, 0, 64 } },
        .{ .harmony = .C, .tune = .{ 60, 0, 0, 0, 0, 0 } },
    },
};

fn voicing(chord: Chord) [5]u8 {
    // Root, fifth, and a close right-hand voicing.
    return switch (chord) {
        .C => .{ 36, 43, 52, 55, 62 },
        .Am => .{ 33, 40, 48, 55, 64 },
        .F => .{ 41, 48, 52, 57, 60 },
        .G => .{ 43, 50, 53, 59, 62 },
        .Dm => .{ 38, 45, 53, 57, 60 },
        .Em => .{ 40, 47, 50, 55, 59 },
    };
}

const Voice = struct {
    phase: u32 = 0,
    step: u32 = 0,
    kind: Instrument = .felt,
    gain: f32 = 0,
    decay: f32 = 0,
    brightness: f32 = 0,
    attack: f32 = 0,
    rise: f32 = 0,
    pan: f32 = 0,
    delay: usize = 0,
};
const Table = [2048]f32;
const silent: Frame = .{ 0, 0 };

pub const Player = struct {
    pluck: Table = undefined,
    tables: [5]Table = undefined,
    voices: [32]Voice = @splat(.{}),
    echo: [11200]Frame = @splat(silent),
    cursor: usize = 0,
    tick: u32 = 0,
    remaining: usize = 0,
    season: Season = .spring,
    mix: f32 = 1,

    pub fn init(self: *Player) void {
        self.* = .{};
        // Small periodic instrument tables keep the audio thread inexpensive.
        for (0..2048) |i| {
            const p = @as(f32, @floatFromInt(i)) * (std.math.tau / 2048.0);
            const s = @sin(p);
            const two = @sin(2 * p);
            const three = @sin(3 * p);
            self.pluck[i] = 0.32 * two + 0.21 * three + 0.14 * @sin(5 * p) + 0.09 * @sin(8 * p);
            self.tables[0][i] = 0.8 * s + 0.17 * two + 0.07 * three + 0.02 * @sin(5 * p);
            self.tables[1][i] = 0.65 * s + 0.24 * two + 0.13 * three + 0.06 * @sin(4 * p) + 0.025 * @sin(7 * p);
            self.tables[2][i] = 0.8 * s + 0.25 * two + 0.09 * three;
            self.tables[3][i] = 0.86 * s + 0.05 * two + 0.08 * @sin(4 * p);
            self.tables[4][i] = 0.76 * s + 0.15 * three + 0.045 * @sin(5 * p);
        }
    }

    fn note(self: *Player, kind: Instrument, key: u8, amp: f32, pan: f32, delay_ms: usize) void {
        if (key == 0) return;
        var voice = &self.voices[0];
        for (&self.voices) |*v| {
            if (v.gain == 0) {
                voice = v;
                break;
            }
            if (v.gain < voice.gain) voice = v;
        }
        const freq = 440 * @exp2((@as(f32, @floatFromInt(key)) - 69) / 12);
        const attack_ms: f32 = switch (kind) {
            .felt => 11,
            .nylon => 5,
            .bass => 24,
            .glass => 19,
            .reed => 98,
        };
        const tail: f32 = switch (kind) {
            .felt => 0.55,
            .nylon => 0.31,
            .bass => 0.54,
            .glass => 0.91,
            .reed => 0.61,
        };
        voice.* = .{
            .kind = kind,
            .gain = amp,
            .brightness = switch (kind) {
                .nylon => 1,
                .felt => 0.45,
                else => 0,
            },
            .pan = pan,
            .delay = delay_ms * (rate / 1000),
            .step = @intFromFloat(freq * (4294967296.0 / @as(comptime_float, rate))),
            .decay = @exp(-1 / (tail * rate)),
            .rise = 1000 / (attack_ms * rate),
        };
    }

    fn beat(self: *Player, scene: Scene) void {
        // Finish the current bar on a season change. Old notes decay naturally.
        if (self.tick % 6 == 0 and self.season != scene.season) {
            self.season = scene.season;
            self.tick = 0;
        }
        const season = @intFromEnum(self.season);
        const pulse = self.tick % 6;
        const bar = self.tick / 6 % 8;
        const verse = self.tick / 48 % 4;
        const phrase = songs[season][bar];
        const chord = voicing(phrase.harmony);
        const quiet = scene.night or scene.wet;
        const duration: usize = switch (self.season) {
            .spring => 10000,
            .summer => 8800,
            .autumn => 11200,
            .winter => 12800,
        };
        self.remaining = duration + switch (pulse) {
            1, 4 => @as(usize, 220),
            else => 0,
        };
        self.tick +%= 1;

        if (pulse == 0) {
            self.note(.bass, chord[0], 0.19, 0, 0);
            self.note(.felt, chord[2], 0.091, -0.27, 18);
            if (verse == 2 or quiet) self.note(.reed, chord[3], 0.073, 0.31, 41);
        }
        if (pulse == 3 and !quiet and self.season != .winter) self.note(.bass, chord[1], 0.09, 0, 7);
        const pattern = [_][6]u8{ .{ 0, 3, 4, 2, 0, 3 }, .{ 0, 4, 0, 3, 2, 0 }, .{ 0, 3, 2, 4, 0, 0 }, .{ 0, 2, 3, 0, 4, 3 } };
        const pick = pattern[verse][pulse];
        if (pick != 0 and !(quiet and pulse == 5)) {
            self.note(if (self.season == .winter or scene.wet) .felt else .nylon, chord[pick], if (pulse == 3) 0.106 else 0.084, -0.37, if (pulse % 2 == 0) 8 else 21);
        }
        // The middle eight rests the lead, then a reed answers the opening phrase.
        const key = phrase.tune[pulse];
        if (verse == 1) {
            if (pulse == 3 and bar % 2 == 0) self.note(.reed, chord[4], 0.13, 0.23, 24);
            if (pulse == 5 and bar % 2 == 0) self.note(.felt, chord[3] + 12, 0.11, 0.14, 6);
        } else if (key != 0 and !(scene.night and pulse % 3 == 2)) {
            const lead: Instrument = if (quiet) .felt else if (verse == 2) .reed else switch (self.season) {
                .spring => .felt,
                .summer => .nylon,
                .autumn => .reed,
                .winter => .glass,
            };
            self.note(lead, key, if (pulse % 3 == 0) 0.204 else 0.15, 0.16, if (pulse == 0) 34 else 10);
            if (verse == 3 and pulse == 0) self.note(.felt, key - 12, 0.08, -0.09, 53);
        }
        if (scene.butterflies and !quiet and bar % 2 == 1 and (pulse == 3 or pulse == 5))
            self.note(.glass, chord[if (pulse == 3) @as(usize, 3) else 4] + 12, 0.069, if (pulse == 3) -0.45 else 0.45, 35);
    }

    pub fn render(self: *Player, out: []Frame, scene: Scene) void {
        const target: f32 = if (scene.night) 0.67 else if (scene.wet) 0.8 else 1;
        for (out) |*frame| {
            if (self.remaining == 0) self.beat(scene);
            self.remaining -= 1;
            var dry = silent;
            for (&self.voices) |*v| {
                if (v.gain == 0) continue;
                if (v.delay != 0) {
                    v.delay -= 1;
                    continue;
                }
                v.attack = @min(1, v.attack + v.rise);
                const index = v.phase >> 21;
                const tone = self.tables[@intFromEnum(v.kind)][index] + self.pluck[index] * v.brightness;
                const sample = tone * v.gain * v.attack;
                // Upper harmonics die away first on a plucked or struck string.
                v.brightness *= 0.9995;
                dry[0] += sample * (1 - v.pan);
                dry[1] += sample * (1 + v.pan);
                v.phase +%= v.step;
                v.gain *= v.decay;
                if (v.gain < 0.0001) v.gain = 0;
            }
            const delayed = self.echo[self.cursor];
            self.echo[self.cursor] = .{ dry[0] + delayed[1] * 0.23, dry[1] + delayed[0] * 0.23 };
            self.cursor = (self.cursor + 1) % self.echo.len;
            self.mix += (target - self.mix) * 0.00006;
            for (0..2) |c| frame[c] = std.math.clamp((dry[c] + delayed[1 - c] * 0.16) * self.mix, -1, 1);
        }
    }
};

test "season changes wait for the next downbeat" {
    var p: Player = .{};
    p.init();
    var block: [10000]Frame = undefined;
    p.render(&block, .{});
    for (0..5) |_| p.render(&block, .{ .season = .summer });
    p.render(block[0..440], .{ .season = .summer });
    try std.testing.expectEqual(Season.spring, p.season);
    p.render(block[0..1], .{ .season = .summer });
    try std.testing.expectEqual(Season.summer, p.season);
    try std.testing.expectEqual(1, p.tick);
}

test "stereo music is independent of callback size and leaves mix headroom" {
    var p: Player = .{};
    var q: Player = .{};
    p.init();
    q.init();
    var a: [1024]Frame = undefined;
    var b: [1024]Frame = undefined;
    for (std.enums.values(Season)) |season| {
        const scene: Scene = .{ .season = season, .night = season == .winter, .wet = season == .autumn, .butterflies = season == .summer };
        var stereo = false;
        for (0..160) |_| {
            p.render(&a, scene);
            q.render(b[0..319], scene);
            q.render(b[319..], scene);
            try std.testing.expectEqualSlices(u8, std.mem.asBytes(&a), std.mem.asBytes(&b));
            for (a) |frame| {
                for (frame) |v| try std.testing.expect(@abs(v) < 0.95);
                if (@abs(frame[0] - frame[1]) > 0.01) stereo = true;
            }
        }
        try std.testing.expect(stereo);
        try std.testing.expectEqual(season, p.season);
    }
}
