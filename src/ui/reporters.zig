//! Bee TV's 18-pixel portraits. Each row is drawn in runs of matching pixels.
const rl = @import("raylib");
const text = @import("../text.zig");
const input = @import("../input.zig");
const tr = @import("../localization.zig").tr;
const C = @import("../theme.zig").CatppuccinMocha.Color;
const clock = @import("../clock.zig");

pub const Host = enum {
    bea,
    bud,
    polly,
    misty,

    fn accent(self: Host) rl.Color {
        return switch (self) {
            .bea => C.pink,
            .bud => C.green,
            .polly => C.sky,
            .misty => C.mauve,
        };
    }

    fn name(self: Host) [:0]const u8 {
        return switch (self) {
            .bea => tr("Bea Buzz", "Bia Zum"),
            .bud => tr("Bud Bloom", "Flor Lima"),
            .polly => tr("Polly Pollen", "Poli Pólen"),
            .misty => tr("Misty", "Garoa"),
        };
    }
};

const base = [_]*const [18:0]u8{
    "...##........##...",
    "...##........##...",
    ".....#......#.....",
    "....##########....",
    "...##yyyyyyyy##...",
    "..##yywwyyyyyy##..",
    "..#yyyyyyyyyyyy#..",
    ".##yyyyyyyyyyyy##.",
    ".#yyyEEyyyyEEyyy#.",
    ".#yyyeeyyyyeeyyy#.",
    ".#yooppyMMyppooy#.",
    "..#oyyyyyyyyyyo#..",
    "...##oooooooo##...",
    "..ww.########.ww..",
    ".wbb##aawwaa##bbw.",
    ".ww##yyaaaayy##ww.",
    "...############...",
    "...#oyyyyyyyyo#...",
};

const bow = [_]*const [18:0]u8{
    "..........##...##.",
    ".........#aa#.#aa#",
    ".........#waa#aaw#",
    ".........#aasssaa#",
    "..........##...##.",
};
const hat = [_]*const [18:0]u8{
    "..........#aa#....",
    "....######aa#.....",
    "...#yyyyyy##y#....",
    "...#aaaaaaaaa#....",
    ".##ooooooooooo##..",
    "#yyyyyyyyyyyyyyyy#",
    ".################.",
};
const goggles = [_]*const [18:0]u8{
    "...#####..#####...",
    "..#bwwbb##bwwbb#..",
    ".##bwabb##bwabb##.",
    ".##baabb##baabb##.",
    "...#####..#####...",
};

fn paint(rows: []const *const [18:0]u8, x: i32, y: i32, scale: i32, host: Host, blink: bool, talk: bool) void {
    for (rows, 0..) |row, j| {
        var i: usize = 0;
        while (i < 18) {
            const start = i;
            const p = row[i];
            while (i < 18 and row[i] == p) i += 1;
            const color = switch (p) {
                '.' => continue,
                'y' => C.yellow,
                'o' => C.peach,
                'p' => C.flamingo,
                'a' => host.accent(),
                'w' => C.text,
                'b' => C.blue,
                's' => C.maroon,
                'E' => if (blink) C.yellow else C.crust,
                'M' => if (talk) C.maroon else C.crust,
                else => C.crust,
            };
            rl.drawRectangle(x + @as(i32, @intCast(start)) * scale, y + @as(i32, @intCast(j)) * scale, @as(i32, @intCast(i - start)) * scale, scale, color);
        }
    }
}

pub fn draw(host: Host, x: i32, y: i32, s: i32, live: bool) void {
    const t = clock.time() + @as(f64, @floatFromInt(@intFromEnum(host))) * 1.37;
    const blink = @mod(t, 3.7) < 0.13;
    const talk = live and @mod(t, 1.9) < 1.35 and @mod(t, 0.26) < 0.13;
    paint(&base, x, y, s, host, blink, talk);
    if (talk) rl.drawRectangle(x + 8 * s, y + 11 * s, 2 * s, s, C.crust);
    switch (host) {
        .bea => {
            paint(&bow, x, y, s, host, false, false);
            rl.drawRectangle(x, y + 7 * s, 2 * s, 4 * s, C.mauve);
            rl.drawRectangle(x + s, y + 11 * s, 5 * s, s, C.crust);
            rl.drawRectangle(x + 5 * s, y + 10 * s, 2 * s, 2 * s, C.crust);
        },
        .bud => paint(&hat, x, y, s, host, false, false),
        .misty => {
            rl.drawRectangle(x + 2 * s, y + 3 * s, 14 * s, 2 * s, C.mauve);
            rl.drawRectangle(x + 4 * s, y + s, 10 * s, 2 * s, C.lavender);
            rl.drawRectangle(x + 7 * s, y, 4 * s, 5 * s, C.sky);
            rl.drawRectangle(x, y + 5 * s, 18 * s, s, C.crust);
            rl.drawRectangle(x + 16 * s, y + 6 * s, s, 10 * s, C.mauve);
        },
        .polly => paint(&goggles, x, y + 2 * s, s, host, false, false),
    }
}

pub fn cast(active: Host, width: f32, height: f32, event: bool) void {
    const y: i32 = if (event) 149 else 104;
    const col: i32 = @intFromFloat(@min(131, width / 4));
    const room = height - 398 - @as(f32, @floatFromInt(y));
    const short = room < 126 or col < 90;
    if (room < 52) return;
    const panel = rl.Rectangle.init(12, @floatFromInt(y), @floatFromInt(col * 4), if (short) 52 else 126);
    input.registerBlock(panel);
    rl.drawRectangleRounded(panel, 0.08, 4, C.mantle);
    for ([_]Host{ .bea, .bud, .polly, .misty }, 0..) |host, i| {
        const cx = 12 + @as(i32, @intCast(i)) * col + @divTrunc(col, 2);
        const live = active == host;
        if (live) rl.drawRectangleRounded(rl.Rectangle.init(@floatFromInt(cx - @divTrunc(col, 2) + 4), @floatFromInt(y + 4), @floatFromInt(col - 8), panel.height - 8), 0.1, 4, C.surface0);
        if (short) {
            draw(host, cx - 18, y + 8, 2, live);
            continue;
        }
        draw(host, cx - 36, y + 9, 4, live);
        const role = switch (host) {
            .bea => tr("Anchor", "Âncora"),
            .bud => tr("Garden", "Jardim"),
            .polly => tr("Sports", "Esportes"),
            .misty => tr("Weather", "Tempo"),
        };
        const name = host.name();
        const size: i32 = if (col < 115) 12 else 15;
        text.draw(name, cx - @divTrunc(text.measure(name, size), 2), y + 85, size, host.accent());
        text.draw(role, cx - @divTrunc(text.measure(role, 12), 2), y + 104, 12, C.subtext1);
    }
}

pub fn onAir(host: Host, happy: bool, concerned: bool) void {
    draw(host, 15, 63, 2, true);
    if (happy) {
        // Smiling eyes and a wide grin for achievements and challenge wins.
        for ([_]i32{ 25, 37 }) |x| {
            rl.drawRectangle(x, 79, 4, 4, C.yellow);
            rl.drawRectangle(x, 79, 4, 2, C.crust);
            rl.drawRectangle(x - 1, 81, 2, 2, C.crust);
            rl.drawRectangle(x + 3, 81, 2, 2, C.crust);
        }
        rl.drawRectangle(29, 83, 8, 2, C.crust);
        rl.drawRectangle(31, 85, 4, 2, C.maroon);
    } else if (concerned) {
        rl.drawRectangle(25, 77, 4, 2, C.crust);
        rl.drawRectangle(37, 75, 4, 2, C.crust);
        rl.drawRectangle(31, 83, 4, 4, C.crust);
    }
}
