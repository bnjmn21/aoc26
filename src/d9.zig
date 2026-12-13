const std = @import("std");
const shared = @import("shared.zig");

pub fn d9a(ctx: shared.Ctx) anyerror!u64 {
    var board = try Board.parse(ctx);
    defer board.deinit(ctx.gpa);
    for (0..board.inner.len) |i| {
        try board.propagate(Vec2{ @intCast(i % board.width), @intCast(i / board.width) }, ctx.gpa);
    }
    return board.print_time();
}

pub fn d9b(ctx: shared.Ctx) anyerror!u64 {
    var board = try Board.parse(ctx);
    defer board.deinit(ctx.gpa);
    const target_size = board.inner.len - std.mem.countScalar(Trace, board.inner, .obstruction);

    for (0..board.inner.len) |i| {
        try board.propagate(Vec2{ @intCast(i % board.width), @intCast(i / board.width) }, ctx.gpa);
    }
    const first_i = std.mem.findScalar(Trace, board.inner, .none) orelse return board.print_time();
    const first_pos = Vec2{
        @intCast(first_i % board.width),
        @intCast(first_i / board.width),
    };
    return (try bRecursion(&board, first_pos, target_size, ctx.gpa)) orelse return error.InvalidBoard;
}

fn bRecursion(board: *const Board, pos: Vec2, target_size: usize, gpa: std.mem.Allocator) !?u64 {
    const tn = board.get(pos + Vec2{ 0, -1 });
    const te = board.get(pos + Vec2{ 1, 0 });
    const ts = board.get(pos + Vec2{ 0, 1 });
    const tw = board.get(pos + Vec2{ -1, 0 });
    for ([_]Trace{ .ns, .ew, .se, .sw, .ne, .nw }) |t| {
        if (tn != .none and canConnect(t, .n) != canConnect(tn, .s)) continue;
        if (te != .none and canConnect(t, .e) != canConnect(te, .w)) continue;
        if (ts != .none and canConnect(t, .s) != canConnect(ts, .n)) continue;
        if (tw != .none and canConnect(t, .w) != canConnect(tw, .e)) continue;

        var b = try board.clone(gpa);
        defer b.deinit(gpa);
        b.inner[b.pos_to_i(pos)] = t;
        b.propagate(pos + Vec2{ 0, -1 }, gpa) catch continue;
        b.propagate(pos + Vec2{ 1, 0 }, gpa) catch continue;
        b.propagate(pos + Vec2{ 0, 1 }, gpa) catch continue;
        b.propagate(pos + Vec2{ -1, 0 }, gpa) catch continue;
        switch (try b.loopSize(pos)) {
            .ok => |size| if (size == target_size) {
                return b.print_time();
            },
            .none => |next_pos| {
                if (try bRecursion(&b, next_pos, target_size, gpa)) |result| {
                    return result;
                }
            },
        }
    }
    return null;
}

const Board = struct {
    inner: []Trace,
    allocation: []Trace,
    width: usize,

    pub fn deinit(board: Board, gpa: std.mem.Allocator) void {
        gpa.free(board.allocation);
    }

    pub fn clone(board: *const Board, gpa: std.mem.Allocator) !Board {
        const allocation = try gpa.dupe(Trace, board.allocation[0..board.inner.len]);
        return .{
            .allocation = allocation,
            .inner = allocation,
            .width = board.width,
        };
    }

    pub fn propagate(board: *Board, start_pos: Vec2, gpa: std.mem.Allocator) !void {
        if (board.get(start_pos) != .none) {
            return;
        }
        var queue = try std.ArrayList(Vec2).initCapacity(gpa, 10);
        defer queue.deinit(gpa);
        try queue.append(gpa, start_pos);
        queue: while (queue.pop()) |pos| {
            const tn = board.get(pos + Vec2{ 0, -1 });
            const te = board.get(pos + Vec2{ 1, 0 });
            const ts = board.get(pos + Vec2{ 0, 1 });
            const tw = board.get(pos + Vec2{ -1, 0 });
            var possible_trace: ?Trace = null;
            for ([_]Trace{ .ns, .ew, .se, .sw, .ne, .nw }) |t| {
                if (tn != .none and canConnect(t, .n) != canConnect(tn, .s)) continue;
                if (te != .none and canConnect(t, .e) != canConnect(te, .w)) continue;
                if (ts != .none and canConnect(t, .s) != canConnect(ts, .n)) continue;
                if (tw != .none and canConnect(t, .w) != canConnect(tw, .e)) continue;

                if (possible_trace != null) {
                    continue :queue;
                }
                possible_trace = t;
            }
            const trace = possible_trace orelse return error.Overdetermined;
            board.inner[board.pos_to_i(pos)] = trace;
            if (tn == .none) try queue.append(gpa, pos + Vec2{ 0, -1 });
            if (te == .none) try queue.append(gpa, pos + Vec2{ 1, 0 });
            if (ts == .none) try queue.append(gpa, pos + Vec2{ 0, 1 });
            if (tw == .none) try queue.append(gpa, pos + Vec2{ -1, 0 });
        }
    }

    pub fn get(board: *const Board, pos: Vec2) Trace {
        if (pos[0] < 0 or pos[0] >= board.width or pos[1] < 0 or @as(usize, @intCast(pos[1])) * board.width >= board.inner.len) {
            return .obstruction;
        }
        return board.inner[board.pos_to_i(pos)];
    }

    pub fn loopSize(board: *const Board, initial_pos: Vec2) !union(enum) { ok: usize, none: Vec2 } {
        var pos = initial_pos;
        var i: usize = board.pos_to_i(initial_pos);
        var dir: Direction = switch (board.inner[i]) {
            .ns => .s,
            .ew => .e,
            .se => .s,
            .sw => .s,
            .ne => .e,
            .nw => .n,
            else => unreachable,
        };
        var len: usize = 0;
        for (0..(board.inner.len + 1)) |_| {
            switch (dir) {
                .n => {
                    if (i < board.width) {
                        return error.InvalidBoard;
                    }
                    i -= board.width;
                    pos[1] -= 1;
                },
                .e => {
                    i += 1;
                    pos[0] += 1;
                },
                .s => {
                    i += board.width;
                    pos[1] += 1;
                },
                .w => {
                    if (i == 0) {
                        return error.InvalidBoard;
                    }
                    i -= 1;
                    pos[0] -= 1;
                },
            }
            if (pos[0] > board.width or i > board.inner.len) {
                return error.InvalidBoard;
            }
            dir = switch (board.inner[i]) {
                .none => return .{ .none = pos },
                .ns => dir,
                .ew => dir,
                .se => switch (dir) { // F
                    .n => .e,
                    .w => .s,
                    else => return error.InvalidBoard,
                },
                .sw => switch (dir) { // 7
                    .n => .w,
                    .e => .s,
                    else => return error.InvalidBoard,
                },
                .ne => switch (dir) { // L
                    .s => .e,
                    .w => .n,
                    else => return error.InvalidBoard,
                },
                .nw => switch (dir) { // J
                    .e => .n,
                    .s => .w,
                    else => return error.InvalidBoard,
                },
                .obstruction => return error.InvalidBoard,
            };
            len += 1;
            if (@reduce(.And, pos == initial_pos)) {
                return .{ .ok = len };
            }
        }
        return error.InfiniteLoop;
    }

    pub fn pos_to_i(board: *const Board, pos: Vec2) usize {
        return @as(usize, @intCast(pos[0])) + @as(usize, @intCast(pos[1])) * board.width;
    }

    pub fn print_time(board: *const Board) u64 {
        var total: u64 = 0;
        for (0..board.inner.len) |i| {
            if (board.inner[i] == .none or board.inner[i] == .obstruction) {
                continue;
            }
            const x = i % board.width;
            const y = i / board.width;
            const base: usize = switch (board.inner[i]) {
                .ns => 2,
                .ew => 3,
                .se => 5,
                .sw => 7,
                .ne => 11,
                .nw => 13,
                else => unreachable,
            };
            total += base * (1 + y + (x * 1000));
        }
        return total;
    }

    pub fn format(board: *const Board, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        var lines = std.mem.window(Trace, board.inner, board.width, board.width);
        while (lines.next()) |line| {
            for (line) |trace| {
                try writer.writeByte(switch (trace) {
                    .none => '.',
                    .ns => '|',
                    .ew => '-',
                    .se => 'F',
                    .sw => '7',
                    .ne => 'L',
                    .nw => 'J',
                    .obstruction => '#',
                });
            }
            try writer.writeByte('\n');
        }
    }

    pub fn parse(ctx: shared.Ctx) !Board {
        const allocation = try ctx.gpa.alloc(Trace, ctx.input.len);
        var lines = std.mem.tokenizeAny(u8, ctx.input, "\r\n");
        var i: usize = 0;
        var row: usize = 0;
        var width: usize = 0;
        while (lines.next()) |line| {
            for (line) |char| {
                allocation[i] = switch (char) {
                    '.' => .none,
                    '|' => .ns,
                    '-' => .ew,
                    'F' => .se,
                    '7' => .sw,
                    'L' => .ne,
                    'J' => .nw,
                    '#' => .obstruction,
                    else => return error.InvalidFormat,
                };
                i += 1;
            }
            if (row == 0) {
                width = i;
            }
            row += 1;
        }

        return .{
            .inner = allocation[0..i],
            .allocation = allocation,
            .width = width,
        };
    }
};

const Vec2 = @Vector(2, i32);

const Trace = enum(u8) {
    none, // .
    ns, // |
    ew, // -
    se, // F
    sw, // 7
    ne, // L
    nw, // J
    obstruction, // #
};

const Direction = enum(u8) { n, e, s, w };

fn canConnect(trace: Trace, to: Direction) bool {
    if (trace == .none) {
        return true;
    }
    return switch (to) {
        .n => trace == .ns or trace == .ne or trace == .nw,
        .e => trace == .ew or trace == .se or trace == .ne,
        .s => trace == .ns or trace == .se or trace == .sw,
        .w => trace == .ew or trace == .sw or trace == .nw,
    };
}

test "d9a" {
    try shared.expectTask(d9a, 50104,
        \\F-7
        \\|#|
        \\L-J
    );
    try shared.expectTask(d9a, 290521,
        \\...#..
        \\......
        \\F...F.
        \\L..7..
        \\......
        \\...#..
    );
    try shared.expectTask(d9a, 1853455,
        \\..........
        \\.|.F..|...
        \\..|....-..
        \\...L.F-..J
        \\L...#...-.
        \\.....-...|
        \\..7#L..|..
        \\|.........
        \\..||..-.-.
        \\..........
    );
}

test "d9b" {
    try shared.expectTask(d9b, 662985,
        \\...#..
        \\......
        \\F...F.
        \\L..7..
        \\......
        \\...#..
    );
    try shared.expectTask(d9b, 2663193,
        \\..........
        \\.|.F..|...
        \\..|....-..
        \\...L.F-..J
        \\L...#...-.
        \\.....-...|
        \\..7#L..|..
        \\|.........
        \\..||..-.-.
        \\..........
    );
}
