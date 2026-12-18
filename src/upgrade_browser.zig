//! Read-only projection of the purchase rules. No separate unlock state.
const std = @import("std");
const tree = @import("upgrade_tree.zig");
const Resources = @import("resources.zig").Resources;
pub const Id = tree.NodeId;
pub const Branch = enum { map, next, bees, honey, meadow, colony, labs };
pub const branches = std.enums.values(Branch);
const groups = [_][]const Id{
    &.{},
    &.{},
    &.{ 4, 5, 6, 26, 27, 28 },
    &.{ 1, 24, 13, 32 },
    &.{ 20, 7, 10, 21, 29, 31, 40 },
    &.{ 30, 33, 34, 35, 36, 37, 38, 39 },
    &.{ 16, 25, 19 },
};

pub fn branchOf(id: Id) Branch {
    for (groups, branches) |ids, b| if (std.mem.indexOfScalar(Id, ids, id) != null) return b;
    unreachable;
}

pub const Status = enum { ready, saving, storage, locked, owned, maxed };
pub const Offer = struct {
    node: *const tree.Node,
    level: u16,
    cost: f32,
    status: Status,
    pub fn done(self: Offer) bool {
        return self.status == .owned or self.status == .maxed;
    }
};

pub const Catalog = struct {
    state: *const tree.State,
    resources: *const Resources,
    multiplier: f32,
    ascensions: u32,

    pub fn offer(self: Catalog, id: Id) Offer {
        const node = tree.findNode(id).?;
        const level = self.state.level(id);
        const cost = self.state.nextCost(node, self.multiplier);
        const status: Status = if (node.isMaxed(level, self.ascensions)) (if (node.isRepeatable()) .maxed else .owned) else if (!self.state.isUnlocked(node)) .locked else if (self.resources.needsStorage(cost)) .storage else if (self.resources.honey < cost) .saving else .ready;
        return .{ .node = node, .level = level, .cost = cost, .status = status };
    }

    // Keep the completed selection visible until the player moves on. A
    // second click must never buy a different upgrade after a list changes.
    pub fn list(self: Catalog, branch: Branch, selected: ?Id, buf: *[tree.NODE_COUNT]Offer) []Offer {
        var len: usize = 0;
        if (branch != .next) {
            for (groups[@intFromEnum(branch)]) |id| {
                buf[len] = self.offer(id);
                len += 1;
            }
        } else {
            for (&tree.NODES) |*node| {
                if (node.id == tree.ROOT_ID) continue;
                const entry = self.offer(node.id);
                if (entry.status == .locked or (entry.done() and selected != node.id)) continue;
                buf[len] = entry;
                len += 1;
            }
            std.mem.sort(Offer, buf[0..len], {}, less);
        }
        return buf[0..len];
    }

    fn less(_: void, a: Offer, b: Offer) bool {
        if (a.cost != b.cost) return a.cost < b.cost;
        return a.node.id < b.node.id;
    }
};
pub const Location = struct { branch: Branch = .next, id: ?Id = null };
pub const Browser = struct {
    here: Location = .{},
    path: [tree.NODE_COUNT]Location = undefined,
    depth: usize = 0,

    // Snapshot price order for this visit. Refresh offers in place and
    // append new unlocks so a purchase never moves its neighbours.
    order: [tree.NODE_COUNT]Id = undefined,
    orderLen: usize = 0,

    pub fn offers(self: *Browser, catalog: Catalog, buf: *[tree.NODE_COUNT]Offer) []Offer {
        const current = catalog.list(self.here.branch, self.here.id, buf);
        if (self.here.branch != .next) return current;
        for (current) |entry| {
            if (std.mem.indexOfScalar(Id, self.order[0..self.orderLen], entry.node.id) != null) continue;
            self.order[self.orderLen] = entry.node.id;
            self.orderLen += 1;
        }
        for (self.order[0..self.orderLen], 0..) |id, i| buf[i] = catalog.offer(id);
        return buf[0..self.orderLen];
    }

    pub fn tab(self: *Browser, b: Branch) void {
        self.orderLen = 0;
        self.here = .{ .branch = b, .id = if (b == .map) self.here.id else null };
        self.depth = 0;
    }
    pub fn follow(self: *Browser, id: Id) void {
        if (self.here.id == id) return;
        for (self.path[0..self.depth], 0..) |entry, i| {
            if (entry.id == id) {
                self.here = entry;
                self.depth = i;
                return;
            }
        }
        if (self.here.id != null and self.depth < self.path.len) {
            self.path[self.depth] = self.here;
            self.depth += 1;
        }
        self.here = .{ .branch = if (self.here.branch == .map) .map else branchOf(id), .id = id };
    }
    pub fn back(self: *Browser) bool {
        if (self.depth == 0) return false;
        self.depth -= 1;
        self.here = self.path[self.depth];
        return true;
    }
};

test "branches cover every purchasable technology exactly once" {
    var count: usize = 0;
    for (groups, branches) |ids, b| for (ids, 0..) |id, i| {
        try std.testing.expect(tree.findNode(id) != null and id != tree.ROOT_ID);
        try std.testing.expectEqual(b, branchOf(id));
        try std.testing.expectEqual(i, std.mem.indexOfScalar(Id, ids, id).?);
        count += 1;
    };
    try std.testing.expectEqual(tree.NODE_COUNT, count);
}

test "follow prerequisites across branches and return to the original goal" {
    var b: Browser = .{};
    b.follow(19);
    b.follow(16);
    b.follow(6);
    try std.testing.expectEqual(Branch.bees, b.here.branch);
    try std.testing.expect(b.back());
    try std.testing.expectEqual(16, b.here.id.?);
    b.follow(19);
    try std.testing.expect(!b.back());
}

test "aura moves from locked through storage and saving to ready and level cap" {
    var state = tree.State.init(std.testing.allocator);
    defer state.deinit();
    var res = Resources.init();
    var c: Catalog = .{ .state = &state, .resources = &res, .multiplier = 1, .ascensions = 0 };
    try std.testing.expectEqual(Status.locked, c.offer(16).status);
    try state.setLevel(1, 2);
    for ([_]Id{ 4, 5, 6 }) |id| try state.markPurchased(id);
    try std.testing.expectEqual(Status.locked, c.offer(16).status);
    try state.setLevel(1, 3);
    try std.testing.expectEqual(Status.storage, c.offer(16).status);
    res.honeyCapacity = 100000;
    try std.testing.expectEqual(Status.saving, c.offer(16).status);
    res.honey = 8000;
    try std.testing.expectEqual(Status.ready, c.offer(16).status);
    try state.setLevel(16, 15);
    try std.testing.expectEqual(Status.maxed, c.offer(16).status);
    c.ascensions = 1;
    try std.testing.expect(c.offer(16).status != .maxed);
}

test "next up agrees with the badge and never silently replaces a completed choice" {
    var state = tree.State.init(std.testing.allocator);
    defer state.deinit();
    var res = Resources.init();
    res.honey = 100;
    const c: Catalog = .{ .state = &state, .resources = &res, .multiplier = 1, .ascensions = 0 };
    var buf: [tree.NODE_COUNT]Offer = undefined;
    const rows = c.list(.next, null, &buf);
    try std.testing.expectEqual(20, rows[0].node.id);
    var ready: usize = 0;
    for (rows) |entry| {
        try std.testing.expect(entry.status != .locked);
        if (entry.status == .ready) ready += 1;
    }
    try std.testing.expectEqual(state.affordableCount(res.honey, 1, 0), ready);
    try state.markPurchased(20);
    try std.testing.expectEqual(Status.owned, c.list(.next, 20, &buf)[0].status);
    try std.testing.expect(c.list(.next, null, &buf)[0].node.id != 20);
}

test "Next up keeps neighbouring rows stable after a price change and new unlock" {
    var state = tree.State.init(std.testing.allocator);
    defer state.deinit();
    var res = Resources.init();
    const catalog = Catalog{ .state = &state, .resources = &res, .multiplier = 1, .ascensions = 0 };
    var browser: Browser = .{};
    var before: [tree.NODE_COUNT]Offer = undefined;
    var after: [tree.NODE_COUNT]Offer = undefined;
    const old = browser.offers(catalog, &before);
    try state.setLevel(1, 2);
    try state.markPurchased(20);
    const fresh = browser.offers(catalog, &after);
    try std.testing.expect(fresh.len > old.len);
    for (old, 0..) |entry, i| try std.testing.expectEqual(entry.node.id, fresh[i].node.id);
    browser.tab(.next);
    try std.testing.expect(browser.offers(catalog, &after)[0].node.id != 20);
}

test "map links stay on the map and back returns to the chosen goal" {
    var b: Browser = .{};
    b.tab(.map);
    b.follow(tree.PRESTIGE_ID);
    b.follow(tree.AURA_REACH_ID);
    b.follow(tree.AURA_ID);
    try std.testing.expectEqual(Branch.map, b.here.branch);
    try std.testing.expect(b.back());
    try std.testing.expectEqual(tree.AURA_REACH_ID, b.here.id.?);
    try std.testing.expect(b.back());
    try std.testing.expectEqual(tree.PRESTIGE_ID, b.here.id.?);
    try std.testing.expect(!b.back());
    b.tab(.next);
    try std.testing.expectEqual(0, b.depth);
}

test "Next up clears after the last level, and returns when Prestige raises caps" {
    var state = tree.State.init(std.testing.allocator);
    defer state.deinit();
    const res = Resources.init();
    var catalog = Catalog{ .state = &state, .resources = &res, .multiplier = 1, .ascensions = 0 };
    var browser: Browser = .{};
    var buf: [tree.NODE_COUNT]Offer = undefined;
    for (&tree.NODES) |*node| try state.setLevel(node.id, if (node.repeat) |rep| rep.capAt(0) else 1);
    try std.testing.expectEqual(0, browser.offers(catalog, &buf).len);
    catalog.ascensions = 1;
    const reopened = browser.offers(catalog, &buf);
    try std.testing.expect(reopened.len > 0);
    for (reopened) |offer| try std.testing.expect(!offer.done() and offer.node.isRepeatable());
}
