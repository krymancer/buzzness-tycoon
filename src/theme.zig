const rg = @import("raygui");
const rl = @import("raylib");
const std = @import("std");
const paint_color = @import("color.zig");
const tr = @import("localization.zig").tr;

/// Catppuccin Mocha color palette
/// https://github.com/catppuccin/catppuccin
pub const CatppuccinMocha = struct {
    // Accent colors (u32 for raygui)
    pub const rosewater: u32 = 0xf5e0dcff;
    pub const flamingo: u32 = 0xf2cdcdff;
    pub const pink: u32 = 0xf5c2e7ff;
    pub const mauve: u32 = 0xcba6f7ff;
    pub const red: u32 = 0xf38ba8ff;
    pub const maroon: u32 = 0xeba0acff;
    pub const peach: u32 = 0xfab387ff;
    pub const yellow: u32 = 0xf9e2afff;
    pub const green: u32 = 0xa6e3a1ff;
    pub const teal: u32 = 0x94e2d5ff;
    pub const sky: u32 = 0x89dcebff;
    pub const sapphire: u32 = 0x74c7ecff;
    pub const blue: u32 = 0x89b4faff;
    pub const lavender: u32 = 0xb4befeff;

    // Text colors
    pub const text: u32 = 0xcdd6f4ff;
    pub const subtext1: u32 = 0xbac2deff;
    pub const subtext0: u32 = 0xa6adc8ff;

    // Overlay colors
    pub const overlay2: u32 = 0x9399b2ff;
    pub const overlay1: u32 = 0x7f849cff;
    pub const overlay0: u32 = 0x6c7086ff;

    // Surface colors
    pub const surface2: u32 = 0x585b70ff;
    pub const surface1: u32 = 0x45475aff;
    pub const surface0: u32 = 0x313244ff;

    // Base colors
    pub const base: u32 = 0x1e1e2eff;
    pub const mantle: u32 = 0x181825ff;
    pub const crust: u32 = 0x11111bff;

    /// rl.Color versions for rendering
    pub const Color = struct {
        pub const rosewater = rl.Color.init(0xf5, 0xe0, 0xdc, 0xff);
        pub const flamingo = rl.Color.init(0xf2, 0xcd, 0xcd, 0xff);
        pub const pink = rl.Color.init(0xf5, 0xc2, 0xe7, 0xff);
        pub const mauve = rl.Color.init(0xcb, 0xa6, 0xf7, 0xff);
        pub const red = rl.Color.init(0xf3, 0x8b, 0xa8, 0xff);
        pub const maroon = rl.Color.init(0xeb, 0xa0, 0xac, 0xff);
        pub const peach = rl.Color.init(0xfa, 0xb3, 0x87, 0xff);
        pub const yellow = rl.Color.init(0xf9, 0xe2, 0xaf, 0xff);
        pub const green = rl.Color.init(0xa6, 0xe3, 0xa1, 0xff);
        pub const teal = rl.Color.init(0x94, 0xe2, 0xd5, 0xff);
        pub const sky = rl.Color.init(0x89, 0xdc, 0xeb, 0xff);
        pub const sapphire = rl.Color.init(0x74, 0xc7, 0xec, 0xff);
        pub const blue = rl.Color.init(0x89, 0xb4, 0xfa, 0xff);
        pub const lavender = rl.Color.init(0xb4, 0xbe, 0xfe, 0xff);

        pub const text = rl.Color.init(0xcd, 0xd6, 0xf4, 0xff);
        pub const subtext1 = rl.Color.init(0xba, 0xc2, 0xde, 0xff);
        pub const subtext0 = rl.Color.init(0xa6, 0xad, 0xc8, 0xff);

        pub const overlay2 = rl.Color.init(0x93, 0x99, 0xb2, 0xff);
        pub const overlay1 = rl.Color.init(0x7f, 0x84, 0x9c, 0xff);
        pub const overlay0 = rl.Color.init(0x6c, 0x70, 0x86, 0xff);

        pub const surface2 = rl.Color.init(0x58, 0x5b, 0x70, 0xff);
        pub const surface1 = rl.Color.init(0x45, 0x47, 0x5a, 0xff);
        pub const surface0 = rl.Color.init(0x31, 0x32, 0x44, 0xff);

        pub const base = rl.Color.init(0x1e, 0x1e, 0x2e, 0xff);
        pub const mantle = rl.Color.init(0x18, 0x18, 0x25, 0xff);
        pub const crust = rl.Color.init(0x11, 0x11, 0x1b, 0xff);

        // Utility colors for overlays and effects
        pub const modalOverlay = rl.Color.init(0, 0, 0, 150);
        pub const pauseOverlay = rl.Color.init(0, 0, 0, 180);
        pub const pollenGlow = rl.Color.init(255, 255, 100, 128);
        pub const rebirthGlow = rl.Color.init(0xa6, 0xe3, 0xa1, 100); // green with low alpha
        pub const rebirthBubble = rl.Color.init(0xa6, 0xe3, 0xa1, 220); // green with high alpha
    };
};

/// The interface styles a player can pick. Only panels, text and controls
/// change. The meadow, sprites, reporters and the paper handbook keep their
/// own colours, so a rose is the same rose in every style.
pub const Style = enum(u8) {
    moonlight,
    honeycomb,
    picnic,

    pub fn name(self: Style) [:0]const u8 {
        return switch (self) {
            .moonlight => tr("Moonlight", "Luar"),
            .honeycomb => tr("Honeycomb", "Favo"),
            .picnic => tr("Picnic", "Piquenique"),
        };
    }

    pub fn scheme(self: Style) Scheme {
        return schemes[@intFromEnum(self)];
    }
};

pub const Scheme = struct {
    rosewater: rl.Color,
    flamingo: rl.Color,
    pink: rl.Color,
    mauve: rl.Color,
    red: rl.Color,
    maroon: rl.Color,
    peach: rl.Color,
    yellow: rl.Color,
    green: rl.Color,
    teal: rl.Color,
    sky: rl.Color,
    sapphire: rl.Color,
    blue: rl.Color,
    lavender: rl.Color,
    text: rl.Color,
    subtext1: rl.Color,
    subtext0: rl.Color,
    overlay2: rl.Color,
    overlay1: rl.Color,
    overlay0: rl.Color,
    surface2: rl.Color,
    surface1: rl.Color,
    surface0: rl.Color,
    base: rl.Color,
    mantle: rl.Color,
    crust: rl.Color,
    /// Honey as a fill: main buttons, meters and droplets. `yellow` is the
    /// same idea as text, which has to be much darker on cream.
    honey: rl.Color,
    onHoney: rl.Color,
    /// Finished research.
    gold: rl.Color,
};

const schemes = blk: {
    const M = CatppuccinMocha.Color;
    var moonlight: Scheme = undefined;
    for (@typeInfo(Scheme).@"struct".fields) |f| {
        if (@hasDecl(M, f.name)) @field(moonlight, f.name) = @field(M, f.name);
    }
    moonlight.honey = M.yellow;
    moonlight.onHoney = M.base;
    moonlight.gold = paint_color.hex(0xffbc46ff);
    // Toasted wax and lamplight. Same pastel accents, warmer panels.
    const honeycomb: Scheme = .{
        .rosewater = paint_color.hex(0xf7e1cfff),
        .flamingo = paint_color.hex(0xf2cbb8ff),
        .pink = paint_color.hex(0xf3b9c4ff),
        .mauve = paint_color.hex(0xd9b3ecff),
        .red = paint_color.hex(0xf08a7cff),
        .maroon = paint_color.hex(0xe8a08fff),
        .peach = paint_color.hex(0xffae73ff),
        .yellow = paint_color.hex(0xffd479ff),
        .green = paint_color.hex(0xb5d98aff),
        .teal = paint_color.hex(0x9ad9bdff),
        .sky = paint_color.hex(0x9cd6dfff),
        .sapphire = paint_color.hex(0x84c3dcff),
        .blue = paint_color.hex(0x9dbcf0ff),
        .lavender = paint_color.hex(0xc9c1f5ff),
        .text = paint_color.hex(0xfbeed7ff),
        .subtext1 = paint_color.hex(0xe5d2b3ff),
        .subtext0 = paint_color.hex(0xd3bd9bff),
        .overlay2 = paint_color.hex(0xc3a985ff),
        .overlay1 = paint_color.hex(0xae926cff),
        .overlay0 = paint_color.hex(0x967a55ff),
        .surface2 = paint_color.hex(0x7a5836ff),
        .surface1 = paint_color.hex(0x5a4028ff),
        .surface0 = paint_color.hex(0x422e1cff),
        .base = paint_color.hex(0x332315ff),
        .mantle = paint_color.hex(0x291b10ff),
        .crust = paint_color.hex(0x1b110aff),
        .honey = paint_color.hex(0xffd479ff),
        .onHoney = paint_color.hex(0x332315ff),
        .gold = paint_color.hex(0xffbc46ff),
    };
    // Cream paper in daylight. Accents darken so they stay readable as text.
    const picnic: Scheme = .{
        .rosewater = paint_color.hex(0x9a5546ff),
        .flamingo = paint_color.hex(0xa34852ff),
        .pink = paint_color.hex(0xa83673ff),
        .mauve = paint_color.hex(0x7a3fb0ff),
        .red = paint_color.hex(0xb1293aff),
        .maroon = paint_color.hex(0x9d3a44ff),
        .peach = paint_color.hex(0xa8480cff),
        .yellow = paint_color.hex(0x845600ff),
        .green = paint_color.hex(0x336a1eff),
        .teal = paint_color.hex(0x136862ff),
        .sky = paint_color.hex(0x15648aff),
        .sapphire = paint_color.hex(0x1a6192ff),
        .blue = paint_color.hex(0x2a5cc0ff),
        .lavender = paint_color.hex(0x4d57b5ff),
        .text = paint_color.hex(0x3d2e20ff),
        .subtext1 = paint_color.hex(0x54412cff),
        .subtext0 = paint_color.hex(0x655037ff),
        .overlay2 = paint_color.hex(0x6f5a3cff),
        .overlay1 = paint_color.hex(0x7d6545ff),
        .overlay0 = paint_color.hex(0x9a8059ff),
        .surface2 = paint_color.hex(0xcbb389ff),
        .surface1 = paint_color.hex(0xe2cfa8ff),
        .surface0 = paint_color.hex(0xf0e2c4ff),
        .base = paint_color.hex(0xfaf0daff),
        .mantle = paint_color.hex(0xfdf6e6ff),
        .crust = paint_color.hex(0xe6d5b0ff),
        .honey = paint_color.hex(0xf6b93bff),
        .onHoney = paint_color.hex(0x3d2e20ff),
        .gold = paint_color.hex(0xa8480cff),
    };
    break :blk [_]Scheme{ moonlight, honeycomb, picnic };
};

pub var style: Style = .moonlight;

/// Live interface colours. Read them as `Ui.mantle`, like the Mocha palette.
pub const Ui = struct {
    pub var rosewater: rl.Color = CatppuccinMocha.Color.rosewater;
    pub var flamingo: rl.Color = CatppuccinMocha.Color.flamingo;
    pub var pink: rl.Color = CatppuccinMocha.Color.pink;
    pub var mauve: rl.Color = CatppuccinMocha.Color.mauve;
    pub var red: rl.Color = CatppuccinMocha.Color.red;
    pub var maroon: rl.Color = CatppuccinMocha.Color.maroon;
    pub var peach: rl.Color = CatppuccinMocha.Color.peach;
    pub var yellow: rl.Color = CatppuccinMocha.Color.yellow;
    pub var green: rl.Color = CatppuccinMocha.Color.green;
    pub var teal: rl.Color = CatppuccinMocha.Color.teal;
    pub var sky: rl.Color = CatppuccinMocha.Color.sky;
    pub var sapphire: rl.Color = CatppuccinMocha.Color.sapphire;
    pub var blue: rl.Color = CatppuccinMocha.Color.blue;
    pub var lavender: rl.Color = CatppuccinMocha.Color.lavender;
    pub var text: rl.Color = CatppuccinMocha.Color.text;
    pub var subtext1: rl.Color = CatppuccinMocha.Color.subtext1;
    pub var subtext0: rl.Color = CatppuccinMocha.Color.subtext0;
    pub var overlay2: rl.Color = CatppuccinMocha.Color.overlay2;
    pub var overlay1: rl.Color = CatppuccinMocha.Color.overlay1;
    pub var overlay0: rl.Color = CatppuccinMocha.Color.overlay0;
    pub var surface2: rl.Color = CatppuccinMocha.Color.surface2;
    pub var surface1: rl.Color = CatppuccinMocha.Color.surface1;
    pub var surface0: rl.Color = CatppuccinMocha.Color.surface0;
    pub var base: rl.Color = CatppuccinMocha.Color.base;
    pub var mantle: rl.Color = CatppuccinMocha.Color.mantle;
    pub var crust: rl.Color = CatppuccinMocha.Color.crust;
    pub var honey: rl.Color = CatppuccinMocha.Color.yellow;
    pub var onHoney: rl.Color = CatppuccinMocha.Color.base;
    pub var gold: rl.Color = paint_color.hex(0xffbc46ff);

    pub const modalOverlay = CatppuccinMocha.Color.modalOverlay;
    pub const pauseOverlay = CatppuccinMocha.Color.pauseOverlay;
};

pub fn setStyle(next: Style) void {
    style = next;
    const scheme = next.scheme();
    inline for (@typeInfo(Scheme).@"struct".fields) |f| @field(Ui, f.name) = @field(scheme, f.name);
}

fn luminance(c: rl.Color) f32 {
    var sum: f32 = 0;
    for ([_]u8{ c.r, c.g, c.b }, [_]f32{ 0.2126, 0.7152, 0.0722 }) |channel, weight| {
        const v = @as(f32, @floatFromInt(channel)) / 255;
        sum += weight * (if (v <= 0.04045) v / 12.92 else std.math.pow(f32, (v + 0.055) / 1.055, 2.4));
    }
    return sum;
}

fn contrast(a: rl.Color, b: rl.Color) f32 {
    const x = luminance(a);
    const y = luminance(b);
    return (@max(x, y) + 0.05) / (@min(x, y) + 0.05);
}

test "every style keeps text and accents readable on its panels" {
    for (std.enums.values(Style)) |s| {
        const c = s.scheme();
        for ([_]rl.Color{ c.base, c.mantle, c.surface0 }) |panel| {
            for ([_]rl.Color{ c.text, c.subtext1, c.subtext0 }) |ink| try std.testing.expect(contrast(ink, panel) >= 4.5);
            for ([_]rl.Color{ c.pink, c.mauve, c.red, c.peach, c.yellow, c.green, c.teal, c.sky, c.blue, c.lavender }) |ink|
                try std.testing.expect(contrast(ink, panel) >= 4.5);
        }
        // Button labels print in the base colour over an accent face.
        try std.testing.expect(contrast(c.onHoney, c.honey) >= 4.5);
        for ([_]rl.Color{ c.peach, c.green, c.sky, c.mauve, c.red }) |face| try std.testing.expect(contrast(c.base, face) >= 4.5);
        try std.testing.expect(contrast(c.text, c.surface1) >= 4.5);
    }
}

pub fn applyCatppuccinMochaTheme() void {
    rg.loadStyleDefault();

    rg.setStyle(rg.Control.default, .{ .default = rg.DefaultProperty.background_color }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.base))));
    rg.setStyle(rg.Control.default, .{ .default = rg.DefaultProperty.text_size }, 19);
    rg.setStyle(rg.Control.default, .{ .default = rg.DefaultProperty.text_spacing }, 1);

    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.base_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.yellow))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.base_color_focused }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.peach))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.base_color_pressed }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.peach))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.base_color_disabled }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface0))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.text_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.base))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.text_color_focused }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.base))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.text_color_pressed }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.base))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.text_color_disabled }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.subtext0))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.border_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface1))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.border_color_focused }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface2))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.border_color_pressed }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface2))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.border_color_disabled }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface0))));
    rg.setStyle(rg.Control.button, .{ .control = rg.ControlProperty.border_width }, 1);

    rg.setStyle(rg.Control.label, .{ .control = rg.ControlProperty.text_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.text))));
    rg.setStyle(rg.Control.label, .{ .control = rg.ControlProperty.text_color_focused }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.text))));
    rg.setStyle(rg.Control.label, .{ .control = rg.ControlProperty.text_color_pressed }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.text))));

    rg.setStyle(rg.Control.default, .{ .control = rg.ControlProperty.base_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface0))));
    rg.setStyle(rg.Control.default, .{ .control = rg.ControlProperty.border_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.surface1))));
    rg.setStyle(rg.Control.default, .{ .control = rg.ControlProperty.text_color_normal }, @bitCast(@as(i32, @bitCast(CatppuccinMocha.text))));

    // Route raygui through our readable TTF (loadStyleDefault above reset it).
    @import("text.zig").applyToRaygui();
}
