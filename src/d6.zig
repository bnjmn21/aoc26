const std = @import("std");
const shared = @import("shared.zig");

pub fn d6a(ctx: shared.Ctx) anyerror!u64 {
    var graph, const node_count = try parseInput(ctx);
    defer graph.deinit(ctx.gpa);

    const corner = try findCorner(&graph);
    const side_len = std.math.sqrt(node_count) - 1;
    const center_dist = side_len / 2;
    var current_i = corner;
    var prev_a = Graph.no_connection;
    var prev_b = Graph.no_connection;
    for (0..center_dist) |_| {
        var a = Graph.no_connection;
        for (graph.inner.items[current_i]) |conn| {
            if (conn == prev_a or conn == prev_b or conn == Graph.no_connection) {
                continue;
            }
            a = conn;
            break;
        }
        if (a == Graph.no_connection) {
            return error.InvalidGraph;
        }
        var b = Graph.no_connection;
        for (graph.inner.items[current_i]) |conn| {
            if (conn == prev_a or conn == prev_b or conn == a or conn == Graph.no_connection) {
                continue;
            }
            b = conn;
            break;
        }
        if (b == Graph.no_connection) {
            return error.InvalidGraph;
        }
        var i = Graph.no_connection;
        for (graph.inner.items[a]) |a_conn| {
            if (a_conn == current_i or a_conn == Graph.no_connection) {
                continue;
            }
            if (std.mem.findScalar(usize, &graph.inner.items[b], a_conn) != null) {
                i = a_conn;
                break;
            }
        }
        if (i == Graph.no_connection) {
            return error.InvalidGraph;
        }
        current_i = i;
        prev_a = a;
        prev_b = b;
    }

    return current_i;
}

pub fn d6b(ctx: shared.Ctx) anyerror![]u8 {
    return d6b_main(ctx, [2]i32{ 47, 30 }, [2]i32{ 29, 59 }, [2]i32{ 56, 35 }, 2026);
}

fn d6b_main(ctx: shared.Ctx, pos1: [2]i32, pos2: [2]i32, pos3: [2]i32, target_id: usize) anyerror![]u8 {
    var graph, const node_count = try parseInput(ctx);
    defer graph.deinit(ctx.gpa);
    _ = pos1;
    _ = pos2;
    _ = pos3;
    _ = target_id;
    _ = node_count;
    return ctx.gpa.dupe(u8, "Hello, world!");
}

fn findCorner(graph: *const Graph) !usize {
    for (graph.inner.items, 0..) |node, i| {
        if (Graph.numConnections(&node) == 2) {
            return i;
        }
    }
    return error.NoCornersFound;
}

fn parseInput(ctx: shared.Ctx) !struct { Graph, usize } {
    var graph = try Graph.init(ctx.gpa, 100);
    var lines = std.mem.tokenizeAny(u8, ctx.input, "\r\n");
    var node_count: usize = 0;
    while (lines.next()) |line| {
        const dash = std.mem.findScalar(u8, line, '-') orelse {
            return error.InvalidFormat;
        };
        const start_id = try std.fmt.parseInt(usize, line[0..dash], 10);
        if (!graph.exists(start_id)) {
            node_count += 1;
        }
        var ids = std.mem.tokenizeScalar(u8, line[(dash + 1)..], ',');
        std.debug.assert(ids.peek() != null);
        while (ids.next()) |id_str| {
            const end_id = try std.fmt.parseInt(usize, id_str, 10);
            if (!graph.exists(end_id)) {
                node_count += 1;
            }
            try graph.addConnection(ctx.gpa, start_id, end_id);
        }
    }
    return .{ graph, node_count };
}

const Graph = struct {
    inner: std.ArrayList([4]usize),

    pub const no_connection: usize = std.math.maxInt(usize);

    pub fn init(gpa: std.mem.Allocator, initial_capacity: usize) !Graph {
        return .{ .inner = try std.ArrayList([4]usize).initCapacity(gpa, initial_capacity) };
    }

    pub fn deinit(graph: *Graph, gpa: std.mem.Allocator) void {
        graph.inner.deinit(gpa);
    }

    pub fn addConnection(graph: *Graph, gpa: std.mem.Allocator, a: usize, b: usize) !void {
        try graph.inner.ensureTotalCapacity(gpa, @max(a, b) + 1);
        const previous_len = graph.inner.items.len;
        graph.inner.expandToCapacity();
        @memset(graph.inner.items[previous_len..graph.inner.capacity], @splat(no_connection));
        try addConnectionFromTo(graph, a, b);
        try addConnectionFromTo(graph, b, a);
    }

    fn addConnectionFromTo(graph: *Graph, from: usize, to: usize) !void {
        const node = &graph.inner.items[from];
        const free_connection = std.mem.findScalar(usize, node, no_connection) orelse {
            return error.TooManyConnections;
        };
        node[free_connection] = to;
    }

    pub fn numConnections(node: *const [4]usize) usize {
        return std.mem.findScalar(usize, node, no_connection) orelse 4;
    }

    pub fn exists(graph: *const Graph, node: usize) bool {
        return graph.inner.items.len > node and graph.inner.items[node][0] != no_connection;
    }
};

test "d6a" {
    try shared.expectTask(d6a, 6,
        \\7-8
        \\6-9,8
        \\1-4,6
        \\5-7,6,2
        \\9-2,4
        \\3-1
        \\8-3
    );
}

fn d6b_test(ctx: shared.Ctx) anyerror![]u8 {
    return d6b_main(ctx, [2]i32{ 11, 20 }, [2]i32{ 10, 22 }, [2]i32{ 12, 20 }, 7);
}

test "d6b" {
    try shared.expectTaskStr(d6b_test, "12,22",
        \\7-8
        \\6-9,8
        \\1-4,6
        \\5-7,6,2
        \\9-2,4
        \\3-1
        \\8-3
    );
}
