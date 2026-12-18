const rl = @import("raylib");
const std = @import("std");

const score = @import("score.zig");

// Raylib has one audio device and its callback has no user pointer. Only the
// audio thread touches the player between playAudioStream and unloadAudioStream.
// The game publishes just a byte, never pointers into the simulation.
var player: score.Player = .{};
var sceneBits = std.atomic.Value(u8).init(0);

fn musicCallback(data: ?*anyopaque, frames: c_uint) callconv(.c) void {
    const samples: [*]score.Frame = @ptrCast(@alignCast(data orelse return));
    player.render(samples[0..frames], @bitCast(sceneBits.load(.monotonic)));
}

/// FX are generated once. The seasonal score streams independently of frame rate.
pub const Audio = struct {
    const SAMPLE_RATE: u32 = 44100;

    /// Baseline mix levels the channel sliders scale (0..1 each).
    const MUSIC_BASE: f32 = 0.40;
    const FX_BASE: f32 = 0.28;

    ready: bool,
    music: ?rl.AudioStream = null,
    rain: ?rl.Sound = null,
    rainGain: f32 = 0,
    chime: rl.Sound,
    fanfare: rl.Sound,
    chimeCooldown: f32,
    chimeIndex: usize,
    muted: bool,
    /// Channel volumes the player chose (0..1); mute is applied on top.
    musicVolume: f32,
    fxVolume: f32,

    pub fn init(allocator: std.mem.Allocator) Audio {
        rl.initAudioDevice();
        var self: Audio = .{
            .ready = rl.isAudioDeviceReady(),
            .chime = undefined,
            .fanfare = undefined,
            .chimeCooldown = 0,
            .chimeIndex = 0,
            .muted = false,
            .musicVolume = 0.7,
            .fxVolume = 0.7,
        };
        if (!self.ready) return self;

        errdefer_unload: {
            self.chime = buildChime(allocator) catch break :errdefer_unload;
            self.fanfare = buildFanfare(allocator) catch {
                rl.unloadSound(self.chime);
                break :errdefer_unload;
            };
            self.rain = buildRain(allocator) catch null;
            self.music = rl.loadAudioStream(score.rate, 32, 2) catch null;
            if (self.music) |stream| {
                player.init();
                rl.setAudioStreamCallback(stream, musicCallback);
            }
            self.applyVolume();
            // Start in update after the saved season and volume have loaded.
            return self;
        }
        self.ready = false;
        return self;
    }

    pub fn deinit(self: *Audio) void {
        if (self.ready) {
            if (self.music) |stream| rl.unloadAudioStream(stream);
            rl.unloadSound(self.chime);
            rl.unloadSound(self.fanfare);
            if (self.rain) |rain| rl.unloadSound(rain);
        }
        if (rl.isAudioDeviceReady()) rl.closeAudioDevice();
    }

    pub fn toggleMute(self: *Audio) void {
        self.muted = !self.muted;
        self.applyVolume();
    }

    pub fn setMusicVolume(self: *Audio, v: f32) void {
        self.musicVolume = std.math.clamp(v, 0.0, 1.0);
        self.applyVolume();
    }

    pub fn setFxVolume(self: *Audio, v: f32) void {
        self.fxVolume = std.math.clamp(v, 0.0, 1.0);
        self.applyVolume();
    }

    /// Mute cuts the master bus so both channels silence together and their
    /// slider values survive unmuting untouched.
    fn applyVolume(self: *Audio) void {
        if (!self.ready) return;
        rl.setMasterVolume(if (self.muted) 0.0 else 1.0);
        if (self.music) |stream| rl.setAudioStreamVolume(stream, MUSIC_BASE * self.musicVolume);
        if (self.rain) |rain| rl.setSoundVolume(rain, FX_BASE * self.fxVolume * self.rainGain);
        rl.setSoundVolume(self.chime, FX_BASE * self.fxVolume);
        rl.setSoundVolume(self.fanfare, FX_BASE * 1.3 * self.fxVolume);
    }

    fn fadeRain(gain: f32, wet: bool, dt: f32) f32 {
        return if (wet) @min(1, gain + dt * 1.5) else @max(0, gain - dt);
    }

    pub fn update(self: *Audio, dt: f32, scene: score.Scene) void {
        if (!self.ready) return;
        if (self.music) |stream| {
            sceneBits.store(@bitCast(scene), .monotonic);
            if (!rl.isAudioStreamPlaying(stream)) rl.playAudioStream(stream);
        }
        const wet = scene.wet and scene.season != .winter;
        if (self.rain) |rain| {
            if (wet or self.rainGain > 0) {
                const gain = fadeRain(self.rainGain, wet, dt);
                if (gain != self.rainGain) rl.setSoundVolume(rain, FX_BASE * self.fxVolume * gain);
                self.rainGain = gain;
                if (gain == 0) rl.stopSound(rain) else if (wet and !rl.isSoundPlaying(rain)) rl.playSound(rain);
            }
        }
        if (self.chimeCooldown > 0) self.chimeCooldown -= dt;
    }

    /// Keep the delivery answer in C major and leave room for the score.
    pub fn playCollect(self: *Audio) void {
        if (!self.ready or self.chimeCooldown > 0) return;
        const ratios = [_]f32{ 1.0, 1.25992, 1.49831, 1.12246, 0.84090, 1.0, 1.49831 };
        rl.setSoundPitch(self.chime, ratios[self.chimeIndex % ratios.len]);
        rl.playSound(self.chime);
        self.chimeIndex +%= 1;
        self.chimeCooldown = 0.72;
    }

    /// Bright high bell for a Royal Shop purchase (bypasses the throttle).
    pub fn playShopBuy(self: *Audio) void {
        if (!self.ready) return;
        rl.setSoundPitch(self.chime, 2.0);
        rl.playSound(self.chime);
        self.chimeCooldown = 0.3;
    }

    /// Rising arpeggio when the player ascends.
    pub fn playPrestige(self: *Audio) void {
        if (!self.ready) return;
        rl.playSound(self.fanfare);
    }

    fn waveFromSamples(samples: []i16) rl.Wave {
        return .{
            .frameCount = @intCast(samples.len),
            .sampleRate = SAMPLE_RATE,
            .sampleSize = 16,
            .channels = 1,
            .data = @ptrCast(samples.ptr),
        };
    }

    // Filtered noise for distant rainfall, punctuated by short, resonant
    // impacts on leaves. Keep the synthesizer independent of gameplay RNG.
    fn rainSamples(buf: []i16) void {
        var prng = std.Random.DefaultPrng.init(0x7261696e);
        const rng = prng.random();
        var soft: f32 = 0;
        var low: f32 = 0;
        var drop: f32 = 0;
        var velocity: f32 = 0;
        var spring: f32 = 0.04;
        for (buf, 0..) |*sample, i| {
            const noise = rng.float(f32) * 2 - 1;
            soft += 0.28 * (noise - soft);
            low += 0.024 * (soft - low);
            if (rng.int(u16) < 48) {
                spring = 0.012 + 0.14 * rng.float(f32);
                velocity = (0.025 + 0.22 * rng.float(f32)) * @sqrt(spring);
                drop = 0;
            }
            velocity = (velocity - spring * drop) * 0.992;
            drop += velocity;
            const edge = @as(f32, @floatFromInt(@min(i, buf.len - 1 - i, 441))) / 441;
            const value = (soft - low) * 0.48 + low * 0.65 + drop;
            sample.* = @intFromFloat(std.math.clamp(value, -1, 1) * edge * 32000);
        }
    }

    fn buildRain(allocator: std.mem.Allocator) !rl.Sound {
        // Longer than a normal 30-second shower. No synthesis during play.
        const buf = try allocator.alloc(i16, 32 * SAMPLE_RATE);
        defer allocator.free(buf);
        rainSamples(buf);
        return rl.loadSoundFromWave(waveFromSamples(buf));
    }

    test "rain fades smoothly and produces audible samples with silent edges" {
        try std.testing.expectEqual(@as(f32, 1), fadeRain(0, true, 1));
        try std.testing.expectEqual(@as(f32, 0.5), fadeRain(1, false, 0.5));
        try std.testing.expectEqual(@as(f32, 0), fadeRain(0.2, false, 1));
        var buf: [8192]i16 = undefined;
        rainSamples(&buf);
        try std.testing.expect(buf[0] == 0 and buf[buf.len - 1] == 0);
        try std.testing.expect(std.mem.max(i16, &buf) > 1000);
    }

    fn buildChime(allocator: std.mem.Allocator) !rl.Sound {
        const dur_s: f32 = 0.6;
        const n: usize = @intFromFloat(dur_s * @as(f32, @floatFromInt(SAMPLE_RATE)));
        const buf = try allocator.alloc(i16, n);
        defer allocator.free(buf);
        const acc = try allocator.alloc(f32, n);
        defer allocator.free(acc);
        @memset(acc, 0);

        const sr: f32 = @floatFromInt(SAMPLE_RATE);
        addBell(acc, 0.0, 523.25, 0.22, 0.63, sr); // C5 base; pitch-shifted at play
        floatToI16(acc, buf);

        const wave = waveFromSamples(buf);
        return rl.loadSoundFromWave(wave);
    }

    /// Prestige fanfare: a quick rising C-major arpeggio that lands on a
    /// shimmering high chord.
    fn buildFanfare(allocator: std.mem.Allocator) !rl.Sound {
        const dur_s: f32 = 2.4;
        const n: usize = @intFromFloat(dur_s * @as(f32, @floatFromInt(SAMPLE_RATE)));
        const buf = try allocator.alloc(i16, n);
        defer allocator.free(buf);
        const acc = try allocator.alloc(f32, n);
        defer allocator.free(acc);
        @memset(acc, 0);

        const sr: f32 = @floatFromInt(SAMPLE_RATE);
        const run = [_]struct { t: f32, f: f32 }{
            .{ .t = 0.0, .f = 392.0 }, // G4
            .{ .t = 0.12, .f = 523.25 }, // C5
            .{ .t = 0.24, .f = 659.25 }, // E5
            .{ .t = 0.36, .f = 783.99 }, // G5
        };
        for (run) |r| addBell(acc, r.t, r.f, 0.32, 1.0, sr);
        // Landing chord, held.
        addBell(acc, 0.55, 783.99, 0.28, 2.2, sr);
        addBell(acc, 0.55, 1046.50, 0.22, 2.2, sr);
        addBell(acc, 0.55, 1318.51, 0.20, 2.2, sr);
        applyLoopFade(acc, sr, 0.05);
        floatToI16(acc, buf);

        const wave = waveFromSamples(buf);
        return rl.loadSoundFromWave(wave);
    }

    /// Add a decaying sine bell (fundamental + soft octave) into `acc` at `start`.
    fn addBell(acc: []f32, start: f32, freq: f32, amp: f32, decay_s: f32, sr: f32) void {
        const startIdx: usize = @intFromFloat(start * sr);
        if (startIdx >= acc.len) return;
        var i: usize = startIdx;
        while (i < acc.len) : (i += 1) {
            const t = @as(f32, @floatFromInt(i - startIdx)) / sr;
            const env = std.math.exp(-t / (decay_s * 0.35));
            if (env < 0.001) break;
            const s = (@sin(t * std.math.tau * freq) * 0.7 + @sin(t * std.math.tau * freq * 2.0) * 0.3);
            acc[i] += s * env * amp;
        }
    }

    fn applyLoopFade(acc: []f32, sr: f32, fade_s: f32) void {
        const fn_: usize = @intFromFloat(fade_s * sr);
        const n = acc.len;
        for (0..@min(fn_, n)) |i| {
            const g = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(fn_));
            acc[i] *= g;
            acc[n - 1 - i] *= g;
        }
    }

    fn floatToI16(acc: []const f32, buf: []i16) void {
        for (acc, 0..) |v, i| {
            const clamped = std.math.clamp(v, -1.0, 1.0);
            buf[i] = @intFromFloat(clamped * 32000.0);
        }
    }
};
