//! Field personalities belong to inspection slots, just like the field numbers.
//! No identity records, simulation randomness, or work for uninspected bees.
const std = @import("std");
const tr = @import("localization.zig").tr;

pub const Scene = enum { patrol, delivery, rain, snow };
const Voice = struct {
    trait: [:0]const u8,
    lines: [4][:0]const u8,
};
const Pair = struct { en: Voice, pt: Voice };
const cast = [_]Pair{
    .{
        .en = .{ .trait = "Polite", .lines = .{ "Thanks every daisy.", "Pollen, after you.", "Pardon my umbrella.", "Excuse me, snowflake." } },
        .pt = .{ .trait = "Gentil", .lines = .{ "Agradece a cada flor.", "Pólen, você primeiro.", "Licença, meu guarda-chuva!", "Licença, floquinho!" } },
    },
    .{
        .en = .{ .trait = "Poet", .lines = .{ "A rose. A pause. A buzz.", "An ode to pollen.", "Rain. Plane. Refrain.", "A blank page at last." } },
        .pt = .{ .trait = "Poeta", .lines = .{ "Uma rosa. Uma pausa.", "Ode ao pólen.", "Chuva rima com luva.", "Uma página em branco." } },
    },
    .{
        .en = .{ .trait = "Speedster", .lines = .{ "Races the sundial.", "Express pollen!", "Outruns raindrops.", "Skis on two petals." } },
        .pt = .{ .trait = "Apressada", .lines = .{ "Corre contra o sol.", "Pólen expresso!", "Mais rápida que a chuva!", "Esquia em pétalas." } },
    },
    .{
        .en = .{ .trait = "Shy", .lines = .{ "Waves at closed buds.", "A shy pollen drop.", "Hides under a leaf.", "Blends into a puff." } },
        .pt = .{ .trait = "Tímida", .lines = .{ "Acena pros botões.", "Pólen sem alarde.", "Se esconde na folha.", "Sumiu na neve." } },
    },
    .{
        .en = .{ .trait = "Chef", .lines = .{ "Sniffs out brunch.", "Pollen, lightly toasted.", "Soup weather!", "Free shaved ice!" } },
        .pt = .{ .trait = "Chef", .lines = .{ "Fareja o almoço.", "Pólen ao ponto.", "Clima de sopa!", "Raspadinha grátis!" } },
    },
    .{
        .en = .{ .trait = "Accountant", .lines = .{ "Counts petals twice.", "Pollen. Receipt?", "Who budgeted for rain?", "Six sides. Checks out." } },
        .pt = .{ .trait = "Contadora", .lines = .{ "Conta pétalas em dobro.", "Pólen. Quer nota?", "Chuva fora do orçamento!", "Seis lados. Confere." } },
    },
    .{
        .en = .{ .trait = "Detective", .lines = .{ "Interviews tulips.", "Pollen evidence.", "Wet footprints. Six.", "Six tiny tracks..." } },
        .pt = .{ .trait = "Detetive", .lines = .{ "Interroga tulipas.", "Prova de pólen.", "Seis pegadas molhadas.", "Seis pistas na neve..." } },
    },
    .{
        .en = .{ .trait = "Diva", .lines = .{ "Every bloom is a stage.", "Pollen encore!", "My wings! My hair!", "Cue the confetti!" } },
        .pt = .{ .trait = "Diva", .lines = .{ "Toda flor é um palco.", "Bis de pólen!", "Minhas asas! Meu cabelo!", "Soltem os confetes!" } },
    },
    .{
        .en = .{ .trait = "Captain", .lines = .{ "All wings on deck!", "Pollen aboard!", "Steady as she goes!", "Iceberg to port!" } },
        .pt = .{ .trait = "Capitã", .lines = .{ "Asas a postos!", "Pólen a bordo!", "Firme no rumo!", "Gelo a bombordo!" } },
    },
    .{
        .en = .{ .trait = "Dreamer", .lines = .{ "Clouds look like toast.", "Pollen for the moon.", "The sky is brewing tea.", "The stars fell asleep." } },
        .pt = .{ .trait = "Sonhadora", .lines = .{ "Nuvens de torrada!", "Pólen pra lua.", "O céu faz chá.", "As estrelas dormiram." } },
    },
    .{
        .en = .{ .trait = "Optimist", .lines = .{ "Every weed has a fan.", "Best pollen ever!", "Free wing wash!", "Tiny sky pillows!" } },
        .pt = .{ .trait = "Otimista", .lines = .{ "Até o mato tem fãs.", "O melhor pólen!", "Banho de graça!", "Almofadas do céu!" } },
    },
    .{
        .en = .{ .trait = "Sleepy", .lines = .{ "Five more petals...", "Pollen, then nap.", "A lullaby on leaves.", "Blanket delivery!" } },
        .pt = .{ .trait = "Dorminhoca", .lines = .{ "Só mais cinco pétalas...", "Pólen e depois soneca.", "Canção de ninar.", "Chegou o cobertor!" } },
    },
};
const names = [_][:0]const u8{ "Clover", "Bumble", "Pip", "Nectar", "Mochi", "Daisy", "Maple", "Pepper", "Barry", "Beetrice", "Fig", "Poppy", "Honeybun", "Basil", "Miso", "Sunny" };

pub const Profile = struct { name: [:0]const u8, trait: [:0]const u8, line: [:0]const u8 };

pub fn profile(slot: usize, scene: Scene) Profile {
    // Give a starter hive distinct voices. Rotate each dozen so the same
    // nickname can appear with different traits in a larger colony.
    const pair = &cast[(slot % cast.len + slot / cast.len) % cast.len];
    const index = @intFromEnum(scene);
    return .{
        .name = names[slot % names.len],
        .trait = tr(pair.en.trait, pair.pt.trait),
        .line = tr(pair.en.lines[index], pair.pt.lines[index]),
    };
}

pub fn situation(loaded: bool, wet: bool, winter: bool) Scene {
    if (loaded) return .delivery;
    if (!wet) return .patrol;
    return if (winter) .snow else .rain;
}

test "a field number keeps its character as weather and cargo change" {
    try std.testing.expectEqual(Scene.delivery, situation(true, true, true));
    try std.testing.expectEqual(Scene.rain, situation(false, true, false));
    try std.testing.expectEqual(Scene.snow, situation(false, true, true));
    try std.testing.expectEqual(Scene.patrol, situation(false, false, true));
    for ([_]usize{ 0, 1, 49999, 9999999 }) |slot| {
        const a = profile(slot, .patrol);
        for ([_]Scene{ .delivery, .rain, .snow }) |scene| {
            const b = profile(slot, scene);
            try std.testing.expectEqualStrings(a.name, b.name);
            try std.testing.expectEqualStrings(a.trait, b.trait);
            try std.testing.expect(!std.mem.eql(u8, a.line, b.line));
        }
    }
    try std.testing.expect(!std.mem.eql(u8, profile(0, .patrol).trait, profile(names.len, .patrol).trait));
}

test "both languages have concise responses for every personality" {
    for (cast) |pair| {
        for ([_]Voice{ pair.en, pair.pt }) |voice| {
            for (voice.lines) |line| {
                const length = try std.unicode.utf8CountCodepoints(line);
                try std.testing.expect(length > 0 and length <= 26);
            }
        }
    }
}

test "starter bees have distinct voices in both languages" {
    for (cast, 0..) |a, i| {
        for (cast[0..i]) |b| {
            try std.testing.expect(!std.mem.eql(u8, a.en.trait, b.en.trait));
            try std.testing.expect(!std.mem.eql(u8, a.pt.trait, b.pt.trait));
        }
    }
}
