//! Illustrated field notebook. Direct page controls keep reading independent
//! of the free cursor. Honey only leaves through a pattern page's hint button.
const std = @import("std");
const paint_color = @import("../color.zig");
const rl = @import("raylib");
const book = @import("../handbook.zig");
const art = @import("field_art.zig");
const copy = @import("field_notes.zig");
const text = @import("../text.zig");
const input = @import("../input.zig");
const Textures = @import("../textures.zig").Textures;
const Flowers = @import("../textures.zig").Flowers;
const patterns = @import("../patterns.zig");
const plant_menu = @import("plant_menu.zig");
const format = @import("../format.zig");
const clock = @import("../clock.zig");
const tr = @import("../localization.zig").tr;
const C = @import("../theme.zig").CatppuccinMocha.Color;
const widgets = @import("widgets.zig");
const reporters = @import("reporters.zig");
const R = rl.Rectangle.init;
const ink = rl.Color.init(64, 45, 63, 255);
const muted = rl.Color.init(113, 73, 66, 255);
const paper = rl.Color.init(255, 238, 196, 255);
const binding = rl.Color.init(127, 65, 53, 255);
pub const Action = union(enum) { stay, close, discoveries, hint: Flowers };

fn label(value: [:0]const u8, x: f32, y: f32, width: f32, size: i32, color: rl.Color) void {
    var font = size;
    while (font > 10 and text.measure(value, font) > @as(i32, @intFromFloat(width))) font -= 1;
    text.draw(value, @intFromFloat(x), @intFromFloat(y), font, color);
}

fn spread(r: rl.Rectangle, fold: f32) void {
    const x = r.x;
    const y = r.y;
    const w = r.width;
    const h = r.height;
    rl.drawRectangleRounded(R(x - 10, y - 8, w + 20, h + 24), 0.05, 4, C.crust);
    rl.drawRectangleRounded(R(x - 6, y - 4, w + 12, h + 16), 0.04, 4, binding);
    rl.drawRectangleRounded(R(x, y + 6, w, h), 0.025, 4, paint_color.hex(0xbc8054ff));
    rl.drawRectangleRounded(R(x, y + 3, w, h), 0.025, 4, paint_color.hex(0xe2b576ff));
    rl.drawRectangleRounded(r, 0.025, 4, paper);
    rl.drawRectangleRec(R(x, y, fold - x, h), paint_color.hex(0xf5d69cff));
    for ([_]f32{ -9, 4 }) |dx| rl.drawRectangleRec(R(fold + dx, y, 6, h), paint_color.hex(0xe7bd80ff));
    rl.drawRectangleRec(R(fold - 3, y, 7, h), paint_color.hex(0xcb945eff));
    for (0..5) |i| {
        const yy = y + 42 + (h - 84) * @as(f32, @floatFromInt(i)) / 4;
        rl.drawRectangleRec(R(fold - 12, yy, 24, 7), muted);
        rl.drawRectangleRec(R(fold - 10, yy, 20, 3), C.yellow);
    }
}

pub fn draw(state: *book.State, textures: *const Textures, w: f32, h: f32, honey: f32, found: usize, total: usize, unread: bool) Action {
    const pad = input.gamepadActive();
    const turn = input.shoulderCycle();
    if (turn != 0) state.move(true, turn) else if (input.dpadPressed(.up) or rl.isKeyPressed(.up)) state.move(true, -1) else if (input.dpadPressed(.down) or rl.isKeyPressed(.down)) state.move(true, 1) else if (input.dpadPressed(.left) or rl.isKeyPressed(.left)) state.move(false, -1) else if (input.dpadPressed(.right) or rl.isKeyPressed(.right)) state.move(false, 1);
    if (rl.isKeyPressed(.b) or input.plantPressed() or (state.page == .discoveries and rl.isKeyPressed(.enter))) return .discoveries;
    const bg = R(0, 0, w, h);
    input.registerBlock(bg);
    rl.drawRectangleRec(bg, C.mantle);
    const bw = @min(w - 44, 988);
    const bh = @min(h - 74, 626);
    const root = R(@round((w - bw) / 2), @round((h - bh) / 2) - 13, bw, bh);
    const narrow = bw < 785;
    const left = @round(@max(191, bw * 0.314));
    const fold = root.x + left;
    spread(root, fold);
    const margin: f32 = if (narrow) 12 else 21;
    const ax = root.x + margin;
    const aw = left - 2 * margin;
    const top = root.y;
    const bottom = top + bh;
    const head = if (narrow) @as(i32, 22) else 28;
    label(tr("Beekeeper's", "Manual do"), ax + 4, top + 21, aw - 4, head, muted);
    label(tr("Handbook", "Apicultor"), ax + 4, top + 51, aw - 4, head, ink);
    rl.drawRectangleRec(R(ax, top + 89, aw, 2), paint_color.hex(0xd5a367ff));
    const stride = @floor((bh - 155) / book.chapters.len);
    if (state.focusNext) {
        // A can turn the first page immediately. Park on the paper margin
        // of the button so the pointer never covers the text of the entry.
        const inset: f32 = if (narrow) 22 else 34;
        input.warpCursor(.{ .x = root.x + bw - inset - 14, .y = bottom - 40 });
        state.focusNext = false;
    }
    const pointer = input.pointerPos();
    for (book.chapters, 0..) |chapter, i| {
        const row = R(ax, top + 102 + @as(f32, @floatFromInt(i)) * stride, aw, stride - 5);
        const hot = rl.checkCollisionPointRec(pointer, row);
        if (hot and input.confirmPressed()) {
            input.consumeConfirm();
            if (chapter == .discoveries and state.page == .discoveries) return .discoveries;
            state.read(chapter.first());
        }
        const current = state.page.chapter() == chapter;
        if (current or hot) rl.drawRectangleRounded(row, 0.15, 4, if (current) ink else paint_color.hex(0xe5b87aff));
        const cy = row.y + row.height / 2;
        art.tab(textures, chapter, ax + 20, cy, if (narrow) 0.85 else 1);
        label(chapter.title(), ax + 41, cy - 8, aw - 46, if (narrow) 15 else 18, if (current) C.yellow else ink);
        if (unread and chapter == .discoveries) rl.drawCircleV(.{ .x = ax + 30, .y = cy - 10 }, 4, C.red);
        if (current) {
            var dx: f32 = 0;
            for (book.pages) |other| {
                if (other.chapter() != chapter) continue;
                rl.drawRectangleRec(R(ax + 42 + dx, cy + 12, 9, 3), if (other == state.page) C.yellow else C.overlay0);
                dx += 13;
            }
        }
    }
    const tally = rl.textFormat(tr("%d / %d discoveries", "%d / %d descobertas"), .{ @as(c_int, @intCast(found)), @as(c_int, @intCast(total)) });
    label(tally, ax + 4, bottom - 35, aw - 4, 15, muted);

    const page = state.page;
    const unlocked = state.available(page);
    const content = copy.entry(page, pad, unlocked);
    const right = root.x + bw;
    const inset: f32 = if (narrow) 22 else 34;
    const x = fold + inset;
    const width = right - inset - x;
    const compact = bh < 580 or width < 462;
    if (widgets.buttonEx(R(right - 55, top + 13, 40, 36), if (pad) "B" else "X", .{ .fontSize = 17, .face = C.red, .textColor = ink })) return .close;
    label(page.chapter().title(), x, top + 21, width - 49, 15, muted);
    label(content.title, x, top + 47, width - 12, if (compact) 23 else 30, ink);
    state.turn = @max(0, state.turn - rl.getFrameTime() * 5);
    const aside = R(x, bottom - 151, width, 72);
    var action: Action = .stay;
    if (page.flower()) |flower| {
        if (drawPattern(textures, flower, content.first, R(x, top + 87, width, aside.y - top - 99), honey, pad)) action = .{ .hint = flower };
    } else {
        const illustration = R(x, top + 87, width, if (compact) 76 else 105);
        art.illustrate(textures, page, illustration, unlocked);
        const bodyY = illustration.y + illustration.height + if (compact) @as(f32, 16) else 28;
        const collection = page == .discoveries;
        const availableHeight = aside.y - bodyY - (if (collection) @as(f32, 56) else 14);
        var font: i32 = if (compact) 17 else 21;
        while (font > 12 and text.wrappedHeight(content.first, width, font) + text.wrappedHeight(content.second, width, font) + 10 > availableHeight) font -= 1;
        const first = text.wrapped(content.first, x, bodyY, width, font, ink, 12);
        _ = text.wrapped(content.second, x, bodyY + first + 10, width, font, ink, 12);
        if (collection) {
            const call = if (pad) tr("X  View discoveries", "X  Ver descobertas") else tr("B  View discoveries", "B  Ver descobertas");
            if (widgets.buttonEx(R(x, aside.y - 51, @min(width, 260), 40), call, .{ .face = C.green, .fontSize = 16, .textColor = ink })) return .discoveries;
        }
    }
    rl.drawRectangleRounded(aside, 0.15, 4, paint_color.hex(0xf0ce95ff));
    reporters.draw(art.host(page.chapter()), @intFromFloat(x + 10), @intFromFloat(aside.y + 9), 3, false);
    var quoteSize: i32 = if (compact) 15 else 17;
    while (quoteSize > 12 and text.wrappedHeight(content.aside, width - 88, quoteSize) > 62) quoteSize -= 1;
    const quoteH = text.wrappedHeight(content.aside, width - 88, quoteSize);
    _ = text.wrapped(content.aside, x + 75, aside.y + (72 - quoteH) / 2 + 2, width - 88, quoteSize, muted, 5);
    if (state.turn > 0) {
        const flap = 36 * state.turn;
        rl.drawTriangle(rl.Vector2.init(right - flap, bottom), rl.Vector2.init(right, bottom), rl.Vector2.init(right, bottom - flap), paint_color.hex(0xd3a476ff));
    }

    const buttonW = @min(145, (width - 94) / 2);
    const opts = widgets.ButtonOpts{ .fontSize = if (narrow) 14 else 16, .face = C.yellow, .textColor = ink };
    const y = bottom - 61;
    if (widgets.buttonEx(R(x, y, buttonW, 42), tr("< Previous", "< Anterior"), opts)) state.move(false, -1);
    if (widgets.buttonEx(R(x + width - buttonW, y, buttonW, 42), tr("Next >", "Próxima >"), opts)) state.move(false, 1);
    const number = rl.textFormat("%d / %d", .{ @as(c_int, @intFromEnum(page)) + 1, @as(c_int, book.pages.len) });
    label(number, x + (width - @as(f32, @floatFromInt(text.measure(number, 16)))) / 2, y + 12, width - buttonW * 2, 16, ink);
    const controls = if (pad) tr("LB/RB  Chapters    Left/Right  Pages    X  Discoveries    B  Back", "LB/RB  Capítulos    Esq./Dir.  Páginas    X  Descobertas    B  Voltar") else tr("Tab  Chapters    Left/Right  Pages    B  Discoveries    Esc  Back", "Tab  Capítulos    Esq./Dir.  Páginas    B  Descobertas    Esc  Voltar");
    label(controls, root.x, bottom + 23, bw, 15, C.subtext1);
    return action;
}

/// The pattern itself, as much of it as the player has paid for. Returns
/// true when they ask for the next hint.
fn drawPattern(textures: *const Textures, flower: Flowers, about: [:0]const u8, area: rl.Rectangle, honey: f32, pad: bool) bool {
    const r = patterns.recipeFor(flower).?;
    const known = patterns.isKnown(flower);
    const cols = r.width();
    const rows = r.height();
    const n: f32 = @floatFromInt(@max(cols, rows));
    const side = @floor(@min(area.height, @min(area.width * 0.54, 330)));
    const board = R(area.x, area.y, side, side);
    rl.drawRectangleRounded(board, 0.06, 4, paint_color.hex(0xbad8aaff));
    const cell = @floor(@min((side - 16) / n, 74));
    const ox = @round(board.x + (side - cell * @as(f32, @floatFromInt(cols))) / 2);
    const oy = @round(board.y + (side - cell * @as(f32, @floatFromInt(rows))) / 2);
    const time: f32 = @floatCast(clock.time());
    for (0..rows) |j| for (0..cols) |i| {
        const tile = R(ox + cell * @as(f32, @floatFromInt(i)) + 1, oy + cell * @as(f32, @floatFromInt(j)) + 1, cell - 2, cell - 2);
        const cx = tile.x + tile.width / 2;
        const cy = tile.y + tile.height / 2;
        switch (patterns.clue(r, i, j)) {
            .hidden => {
                rl.drawRectangleRounded(tile, 0.18, 3, paint_color.hex(0x86a878ff));
                const size: i32 = @intFromFloat(@min(30, cell * 0.55));
                text.draw("?", @as(i32, @intFromFloat(cx)) - @divTrunc(text.measure("?", size), 2), @as(i32, @intFromFloat(cy)) - @divTrunc(size, 2), size, paint_color.hex(0xd9ebceff));
            },
            .blank => rl.drawRectangleRounded(tile, 0.18, 3, paint_color.hex(0xaeceA0ff)),
            .sprout => {
                rl.drawRectangleRounded(tile, 0.18, 3, paint_color.hex(0xe3c9f2ff));
                const s = cell * (0.13 + 0.03 * @sin(time * 3 + @as(f32, @floatFromInt(i * 2 + j))));
                rl.drawRectangleRec(R(cx - 1.5 * s, cy - s / 2, 3 * s, s), paint_color.hex(0x9362b4ff));
                rl.drawRectangleRec(R(cx - s / 2, cy - 1.5 * s, s, 3 * s), paint_color.hex(0x9362b4ff));
            },
            .flower => |f| {
                rl.drawRectangleRounded(tile, 0.18, 3, paint_color.hex(0x9cc48bff));
                bloom(textures, f, cx, cy, cell);
            },
        }
    };

    const x = area.x + side + 16;
    const w = area.x + area.width - x;
    const small = w < 200;
    const icon: f32 = if (small) 54 else 76;
    if (known) plant_menu.drawBloom(textures, flower, x - 4, area.y - 6, icon, rl.Color.white) else art.shadow(textures, flower, x - 4 + icon / 2, area.y - 6 + icon / 2, icon);
    label(rl.textFormat("%d x %d", .{ @as(c_int, @intCast(cols)), @as(c_int, @intCast(rows)) }), x + icon, area.y + 8, w - icon, if (small) 20 else 26, ink);
    label(tr("tiles", "células"), x + icon, area.y + (if (small) @as(f32, 30) else 38), w - icon, 15, muted);

    // Flowers it takes, or a row of question marks before the first hint.
    var y = area.y + icon + 2;
    label(tr("Made with", "Feita com"), x, y, w, 15, muted);
    y += 18;
    var ix = x + 17;
    var it = patterns.ingredients(r).iterator();
    while (it.next()) |f| {
        if (known or patterns.hints[@intFromEnum(flower)] > 0) {
            if (patterns.isKnown(f)) bloom(textures, f, ix, y + 17, 40) else art.shadow(textures, f, ix, y + 17, 40);
        } else label("?", ix - 6, y + 6, 20, 24, muted);
        ix += 40;
    }
    y += 42;

    const button = R(area.x + side + 16, area.y + area.height - 42, w, 42);
    const cost = patterns.hintCost(flower);
    const limit = if (cost != null) button.y - 22 else button.y + button.height;
    var size: i32 = if (small) 15 else 18;
    while (size > 11 and text.wrappedHeight(about, w, size) > limit - y) size -= 1;
    _ = text.wrapped(about, x, y, w, size, ink, 12);
    const price = cost orelse return false;
    var b1: [32]u8 = undefined;
    var b2: [32]u8 = undefined;
    label(rl.textFormat(tr("You have %s honey", "Você tem %s de mel"), .{format.formatShort(honey, &b1).ptr}), x, button.y - 19, w, 14, muted);
    const line = rl.textFormat(if (pad) tr("Y  Hint · %s honey", "Y  Dica · %s mel") else tr("Buy hint · %s honey", "Comprar dica · %s mel"), .{format.formatShort(price, &b2).ptr});
    const enough = honey >= price;
    const clicked = widgets.buttonEx(button, line, .{ .enabled = enough, .fontSize = if (small) 13 else 16, .face = C.green, .textColor = ink });
    return clicked or (enough and (rl.isKeyPressed(.enter) or input.pauseBookPressed()));
}

fn bloom(textures: *const Textures, f: Flowers, x: f32, y: f32, size: f32) void {
    plant_menu.drawBloom(textures, f, @round(x - size / 2), @round(y - size / 2), size, rl.Color.white);
}

/// A single, temporary footnote. It only runs when the meadow can show it.
pub fn tip(state: *book.State, w: f32, bottom: f32, left: f32, dt: f32) ?book.Page {
    state.tick(dt);
    const page = state.hint orelse return null;
    const pad = input.gamepadActive();
    const line = page.tip(pad);
    const size = @min(w - left - 14, @as(f32, @floatFromInt(text.measure(line, 15))) + 84);
    const box = R(@max(left, (w - size) / 2), bottom - 37, size, 37);
    input.registerBlock(box);
    const hot = rl.checkCollisionPointRec(input.pointerPos(), box);
    rl.drawRectangleRounded(box, 0.23, 4, if (hot) C.surface0 else C.mantle);
    art.tinyBook(box.x + 20, box.y + 18, 1.3);
    label(line, box.x + 40, box.y + 11, size - 68, 15, C.yellow);
    label(if (pad) ">" else "F1", box.x + size - 26, box.y + 12, 23, 13, C.subtext1);
    if (hot and input.confirmPressed()) {
        input.consumeConfirm();
        return page;
    }
    return null;
}
