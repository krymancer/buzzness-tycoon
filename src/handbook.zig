//! Field notes belong to the player. These bits are journal bookmarks, never
//! simulation gates. Old saves infer already discovered pages on load.
const std = @import("std");
const tr = @import("localization.zig").tr;

pub const Chapter = enum {
    start,
    garden,
    bees,
    honey,
    meadow,
    research,
    discoveries,

    pub fn title(self: Chapter) [:0]const u8 {
        return switch (self) {
            .start => tr("First steps", "Primeiros passos"),
            .garden => tr("Gardening", "Jardinagem"),
            .bees => tr("The crew", "As abelhas"),
            .honey => tr("Honey & trade", "Mel e mercado"),
            .meadow => tr("The meadow", "O campo"),
            .research => tr("Research", "Pesquisa"),
            .discoveries => tr("Discoveries", "Descobertas"),
        };
    }

    pub fn first(self: Chapter) Page {
        for (pages) |p| if (p.chapter() == self) return p;
        unreachable;
    }
};
pub const chapters = std.enums.values(Chapter);

// The order is for reading only. Persisted bits use explicit masks below.
pub const Page = enum {
    loop,
    camera,
    planting,
    wilt,
    clusters,
    hybrids,
    supers,
    roles,
    profiles,
    storage,
    exchange,
    visitors,
    seasons,
    weather,
    television,
    research,
    jelly,
    discoveries,

    pub fn chapter(self: Page) Chapter {
        return switch (self) {
            .loop, .camera => .start,
            .planting, .wilt, .clusters, .hybrids, .supers => .garden,
            .roles, .profiles => .bees,
            .storage, .exchange, .visitors => .honey,
            .seasons, .weather, .television => .meadow,
            .research, .jelly => .research,
            .discoveries => .discoveries,
        };
    }

    fn key(self: Page) u16 {
        return switch (self) {
            .hybrids => 1,
            .supers => 2,
            .jelly => 4,
            .visitors => 8,
            else => 0,
        };
    }

    fn hintBit(self: Page) u16 {
        return switch (self) {
            .planting => 1,
            .wilt => 2,
            .storage => 4,
            .seasons => 8,
            .supers => 16,
            .research => 32,
            .jelly => 64,
            .hybrids => 128,
            else => 0,
        };
    }

    pub fn tip(self: Page, pad: bool) [:0]const u8 {
        return switch (self) {
            .wilt => if (pad) tr("Clearing with A keeps your planting plan.", "Limpar com A mantém o plano de plantio.") else tr("Clearing by hand keeps your planting plan.", "A limpeza à mão mantém o plano de plantio."),
            .planting => tr("A plan keeps your next flower in line for free.", "O plano reserva a próxima flor de graça."),
            .storage => tr("Full hive? Find Storage in Research.", "Colmeia cheia? Veja Armazém na Pesquisa."),
            .seasons => tr("Butterflies refill pollen 50% faster.", "Com borboletas, o pólen volta 50% mais rápido."),
            .supers => tr("Plant four of a kind in a square for a SUPER.", "Quatro flores iguais em quadrado viram uma SUPER."),
            .research => tr("Select a locked cell to trace its path.", "Escolha um cadeado para ver o caminho."),
            .jelly => tr("Read the Royal Jelly notes before ascending.", "Leia sobre Geleia Real antes de ascender."),
            .hybrids => tr("A new hybrid! Its recipe is in the book.", "Uma híbrida! A receita está no manual."),
            else => "",
        };
    }
};

pub const pages = std.enums.values(Page);

pub const State = struct {
    known: u16 = 0,
    seen: u16 = 0,
    page: Page = .loop,
    open: bool = false,
    focusNext: bool = false,
    fromPause: bool = false,
    inDiscoveries: bool = false,
    hint: ?Page = null,
    remaining: f32 = 0,
    cooldown: f32 = 0,
    turn: f32 = 0,

    pub fn available(self: State, page: Page) bool {
        return page.key() == 0 or self.known & page.key() != 0;
    }

    pub fn reveal(self: *State, page: Page) void {
        self.known |= page.key();
    }

    pub fn offer(self: *State, page: Page) void {
        if (self.cooldown > 0 or self.hint != null or self.open or
            !self.available(page) or page.hintBit() == 0 or self.seen & page.hintBit() != 0) return;
        self.hint = page;
        self.remaining = 7;
    }

    /// A note waiting behind a menu can stop being relevant before it appears.
    pub fn expireIrrelevant(self: *State, full: bool, migration: bool) void {
        const page = self.hint orelse return;
        if ((page == .storage and !full) or (page == .seasons and !migration)) {
            if (self.remaining < 7) self.readHint(page) else self.hint = null;
        }
    }

    fn readHint(self: *State, page: Page) void {
        self.seen |= page.hintBit();
        if (self.hint == page) {
            self.hint = null;
            self.cooldown = 24;
        }
    }

    // Only count time while visible. Menus, brushes and live events win.
    pub fn tick(self: *State, dt: f32) void {
        self.cooldown = @max(0, self.cooldown - dt);
        const page = self.hint orelse return;
        self.remaining -= dt;
        if (self.remaining <= 0) self.readHint(page);
    }

    pub fn read(self: *State, page: Page) void {
        self.page = page;
        self.turn = 1;
        if (self.available(page)) self.readHint(page);
    }

    pub fn move(self: *State, byChapter: bool, dir: i32) void {
        if (byChapter) {
            const next = @mod(@as(i32, @intFromEnum(self.page.chapter())) + dir, @as(i32, chapters.len));
            self.read(chapters[@intCast(next)].first());
        } else {
            const next = @mod(@as(i32, @intFromEnum(self.page)) + dir, @as(i32, pages.len));
            self.read(pages[@intCast(next)]);
        }
    }

    pub fn resetRun(self: *State) void {
        self.* = .{ .known = self.known, .seen = self.seen };
    }
};

test "the handbook browses every topic both ways and never hides a chapter" {
    var s = State{};
    for (pages) |p| {
        try std.testing.expectEqual(p, s.page);
        s.move(false, 1);
    }
    try std.testing.expectEqual(Page.loop, s.page);
    s.move(false, -1);
    try std.testing.expectEqual(Page.discoveries, s.page);
    s.move(true, 1);
    for (chapters) |c| {
        try std.testing.expectEqual(c, s.page.chapter());
        try std.testing.expect(s.available(s.page));
        s.move(true, 1);
    }
    s.move(true, -1);
    try std.testing.expectEqual(Page.discoveries, s.page);
}

test "tips do not interrupt each other, retrigger or expose locked recipes" {
    var s = State{};
    s.offer(.supers);
    try std.testing.expect(s.hint == null);
    s.read(.supers);
    try std.testing.expectEqual(0, s.seen);
    s.reveal(.supers);
    s.offer(.supers);
    s.offer(.planting);
    try std.testing.expectEqual(Page.supers, s.hint.?);
    s.tick(8);
    s.offer(.planting);
    try std.testing.expect(s.hint == null);
    s.tick(30);
    s.offer(.supers);
    try std.testing.expect(s.hint == null);
    s.offer(.wilt);
    s.read(.wilt);
    try std.testing.expect(s.hint == null);
    s.resetRun();
    s.offer(.wilt);
    try std.testing.expect(s.hint == null);
    try std.testing.expect(s.available(.supers) and !s.available(.jelly));
}

test "timed advice never announces a full hive or a migration after it ends" {
    var book = State{};
    book.offer(.storage);
    book.expireIrrelevant(false, true);
    try std.testing.expect(book.hint == null);
    // An unseen tip may come back the next time the hive fills up.
    book.offer(.storage);
    book.tick(0.5);
    book.expireIrrelevant(true, false);
    try std.testing.expect(book.hint == .storage);
    book.expireIrrelevant(false, false);
    book.tick(25);
    book.offer(.storage);
    try std.testing.expect(book.hint == null);
    book.offer(.seasons);
    book.expireIrrelevant(false, false);
    try std.testing.expect(book.hint == null);
    book.offer(.wilt);
    book.expireIrrelevant(false, false);
    try std.testing.expect(book.hint == .wilt);
}
