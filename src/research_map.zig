//! Presentation coordinates only. Edges and unlock checks always come from
//! upgrade_tree, including multi-parent goals and specific level gates.
const std = @import("std");
const rl = @import("raylib");
const tree = @import("upgrade_tree.zig");
const Dir = @import("input.zig").Dir;
const Id = tree.NodeId;
const V = rl.Vector2;
const Rect = rl.Rectangle;

pub const Slot = struct {
    id: Id,
    col: f32,
    row: f32,

    fn at(id: Id, col: f32, row: f32) Slot {
        return .{ .id = id, .col = col, .row = row };
    }
};

const at = Slot.at;
// The starting worker is implicit. Top two rows are the four training
// routes and the gardeners. Honey and meadow meet in the middle at Prestige.
// Independent improvements fill the outer cells without invented gates.
pub const slots = [_]Slot{
    at(36, 0, 0),    at(37, 1, 0),   at(38, 2, 0),    at(39, 3, 0),    at(13, 4, 0),    at(40, 5, 0),
    at(4, 0.42, 1),  at(5, 1.42, 1), at(6, 2.42, 1),  at(26, 3.42, 1), at(27, 4.42, 1), at(28, 5.42, 1),
    at(24, 0, 2),    at(1, 1, 2),    at(16, 2, 2),    at(25, 3, 2),    at(19, 4, 2),    at(35, 5, 2),
    at(20, 0.42, 3), at(7, 1.42, 3), at(21, 2.42, 3), at(10, 3.42, 3), at(32, 4.42, 3), at(34, 5.42, 3),
    at(29, 1, 4),    at(31, 2, 4),   at(30, 3, 4),    at(33, 4, 4),
};

pub fn slot(id: Id) Slot {
    for (slots) |cell| if (cell.id == id) return cell;
    unreachable;
}

pub fn neighbor(id: Id, dir: Dir) Id {
    const origin = slot(id);
    var best = id;
    var score: f32 = std.math.inf(f32);
    for (slots) |cell| {
        const dx = cell.col - origin.col;
        const dy = cell.row - origin.row;
        const forward = switch (dir) {
            .left => -dx,
            .right => dx,
            .up => -dy,
            .down => dy,
        };
        const cross = @abs(switch (dir) {
            .left, .right => dy,
            .up, .down => dx,
        });
        if (forward <= 0 or cross > forward) continue;
        const distance = forward + cross * 1.8;
        if (distance < score) {
            best = cell.id;
            score = distance;
        }
    }
    return best;
}

pub const Path = std.StaticBitSet(tree.NODES.len);
fn mark(path: *Path, id: Id) void {
    if (id == tree.ROOT_ID) return;
    for (&tree.NODES, 0..) |*node, i| {
        if (node.id != id) continue;
        if (path.isSet(i)) return;
        path.set(i);
        for (node.prereqs) |req| mark(path, req.id);
        return;
    }
}
pub fn ancestors(id: Id) Path {
    var path = Path.initEmpty();
    mark(&path, id);
    return path;
}

pub const View = struct {
    zoom: f32 = 1,
    target: f32 = 1,
    offset: V = .{ .x = 0, .y = 0 },
    // One wheel tick is a small step. Clamp bursts from inertial trackpads
    // and leave no velocity behind when the player stops scrolling.
    lastWheel: f64 = -1,

    pub fn wheel(self: *View, delta: f32, now: f64) void {
        if (delta == 0 or now - self.lastWheel < 0.095) return;
        self.lastWheel = now;
        self.adjust(std.math.clamp(delta, -1, 1) * 0.085);
    }
    pub fn adjust(self: *View, change: f32) void {
        self.target = std.math.clamp(self.target + change, 0.8, 2.1);
    }
    pub fn spacing(self: View, area: Rect) V {
        return .{ .x = @min(162, area.width / 6.5) * self.zoom, .y = @min(136, area.height / 5) * self.zoom };
    }
    pub fn point(self: View, area: Rect, cell: Slot) V {
        const step = self.spacing(area);
        return .{
            .x = area.x + area.width * 0.5 + (cell.col - 2.71) * step.x + self.offset.x,
            .y = area.y + area.height * 0.5 + (cell.row - 2) * step.y + self.offset.y - 8,
        };
    }

    pub fn radius(self: View, area: Rect) f32 {
        const step = self.spacing(area);
        return @min(48, @min(step.x * 0.32, step.y * 0.285));
    }

    pub fn update(self: *View, area: Rect, dt: f32, selected: Id, focus: bool, pan: V) void {
        const before = self.point(area, slot(selected));
        self.zoom += (self.target - self.zoom) * @min(1, 14 * dt);
        if (@abs(self.target - self.zoom) < 0.002) self.zoom = self.target;
        const after = self.point(area, slot(selected));
        const step = self.spacing(area);
        const boundX = @max(0, (step.x * 6.5 - area.width) / 2);
        const boundY = @max(0, (step.y * 5 - area.height) / 2);
        self.offset.x += before.x - after.x + pan.x;
        self.offset.y += before.y - after.y + pan.y;
        if (focus) {
            // Keep a full cell in view, including its caption at high zoom.
            self.offset.x += area.x + area.width / 2 - before.x;
            self.offset.y += area.y + area.height / 2 - before.y;
        }
        self.offset.x = std.math.clamp(self.offset.x, -boundX, boundX);
        self.offset.y = std.math.clamp(self.offset.y, -boundY, boundY);
    }
};

test "every technology has one cell and is reachable from every other cell by D-pad" {
    try std.testing.expectEqual(tree.NODE_COUNT, slots.len);
    for (slots, 0..) |start, i| {
        try std.testing.expect(tree.findNode(start.id) != null and start.id != tree.ROOT_ID);
        for (slots[0..i]) |other| try std.testing.expect(other.id != start.id);
        var seen = [_]bool{false} ** slots.len;
        seen[i] = true;
        for (0..slots.len) |_| {
            for (slots, 0..) |from, j| {
                if (!seen[j]) continue;
                for (std.enums.values(Dir)) |dir| {
                    const to = neighbor(from.id, dir);
                    for (slots, 0..) |cell, k| if (cell.id == to) {
                        seen[k] = true;
                        break;
                    };
                }
            }
            if (std.mem.indexOfScalar(bool, &seen, false) == null) break;
        }
        try std.testing.expect(std.mem.indexOfScalar(bool, &seen, false) == null);
    }
}

test "both prestige routes are traced without unrelated upgrades" {
    const path = ancestors(tree.PRESTIGE_ID);
    const needed = [_]Id{ 1, 4, 5, 6, 16, 25, 7, 10, 20, 21, 19 };
    for (&tree.NODES, 0..) |*node, i| {
        try std.testing.expectEqual(std.mem.indexOfScalar(Id, &needed, node.id) != null, path.isSet(i));
    }
}

test "map fits the Deck and high UI scale and refocuses every cell after zoom" {
    for ([_]Rect{ Rect.init(18, 115, 702, 516), Rect.init(18, 115, 322, 396) }) |area| {
        var v = View{};
        v.wheel(100, 0);
        v.wheel(100, 0.02);
        try std.testing.expectApproxEqAbs(@as(f32, 1.085), v.target, 0.001);
        for ([_]f32{ 1, 2.1, 0.8 }) |zoom| {
            v.target = zoom;
            for (slots) |cell| {
                v.update(area, 1, cell.id, true, .{ .x = 0, .y = 0 });
                const p = v.point(area, cell);
                const r = v.radius(area);
                try std.testing.expect(p.x - r >= area.x and p.x + r <= area.x + area.width);
                try std.testing.expect(p.y - r >= area.y and p.y + r + 15 <= area.y + area.height);
            }
        }
    }
}
