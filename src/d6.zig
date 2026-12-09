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
        current_i = try graph.sharedConnection(a, b, current_i);
        prev_a = a;
        prev_b = b;
    }

    return current_i;
}

pub fn d6b(ctx: shared.Ctx) anyerror![]u8 {
    return d6b_main(ctx, [2]i32{ 47, 30 }, [2]i32{ 29, 59 }, [2]i32{ 56, 35 }, 2026);
}

fn d6b_main(ctx: shared.Ctx, pos1: [2]i32, pos2: [2]i32, pos3: [2]i32, target_id: usize) anyerror![]u8 {
    var graph, _ = try parseInput(ctx);
    defer graph.deinit(ctx.gpa);
    const coordinates = try generateCoordinates(&graph, ctx.gpa);
    defer ctx.gpa.free(coordinates);

    if (coordinates[target_id][0] == unset_coord) {
        return error.TargetNotFound;
    }

    const translate = [2]i32{ pos1[0] - coordinates[1][0], pos1[1] - coordinates[1][1] };
    const rel12 = [2]i32{ coordinates[2][0] - coordinates[1][0], coordinates[2][1] - coordinates[1][1] };
    const exp12 = [2]i32{ pos2[0] - pos1[0], pos2[1] - pos1[1] };
    const rel13 = [2]i32{ coordinates[3][0] - coordinates[1][0], coordinates[3][1] - coordinates[1][1] };
    const exp13 = [2]i32{ pos3[0] - pos1[0], pos3[1] - pos1[1] };
    var rotation: ?Rotation = null;
    for (std.enums.values(Rotation)) |r| {
        const applied12 = r.apply(rel12);
        const applied13 = r.apply(rel13);
        if (std.mem.eql(i32, &exp12, &applied12) and std.mem.eql(i32, &exp13, &applied13)) {
            rotation = r;
        }
    }
    const rot = rotation orelse return error.InvalidGraph;

    const target = coordinates[target_id];
    const target_rel1 = rot.apply([2]i32{
        target[0] - coordinates[1][0],
        target[1] - coordinates[1][1],
    });
    const target_pos = [2]i32{
        target_rel1[0] + coordinates[1][0] + translate[0],
        target_rel1[1] + coordinates[1][1] + translate[1],
    };

    return ctx.gpa.print("{any},{any}", .{ target_pos[0], target_pos[1] });
}

const Rotation = enum {
    r0,
    r90,
    r180,
    r270,
    flip_r0,
    flip_r90,
    flip_r180,
    flip_r270,

    pub fn apply(rot: Rotation, pos: [2]i32) [2]i32 {
        const x = pos[0];
        const y = pos[1];
        return switch (rot) {
            .r0 => [2]i32{ x, y },
            .r90 => [2]i32{ y, -x },
            .r180 => [2]i32{ -x, -y },
            .r270 => [2]i32{ -y, x },
            .flip_r0 => [2]i32{ x, -y },
            .flip_r90 => [2]i32{ -y, -x },
            .flip_r180 => [2]i32{ -x, y },
            .flip_r270 => [2]i32{ y, x },
        };
    }
};

fn generateCoordinates(graph: *const Graph, gpa: std.mem.Allocator) ![][2]i32 {
    var coordinates = try gpa.alloc([2]i32, graph.inner.items.len);
    errdefer gpa.free(coordinates);
    @memset(coordinates, @splat(unset_coord));
    const first = try findCorner(graph);
    const first_conns = graph.inner.items[first];
    coordinates[first] = [2]i32{ 0, 0 };

    try discoverEdge(.x, graph, coordinates, first_conns[0], first);
    try discoverEdge(.y, graph, coordinates, first_conns[1], first);

    var queue = try std.ArrayList(usize).initCapacity(gpa, 10);
    defer queue.deinit(gpa);
    try queue.append(gpa, first_conns[0]);

    while (queue.pop()) |i| {
        const conns = graph.inner.items[i];
        for (conns) |conn| {
            if (conn == Graph.no_connection or coordinates[conn][0] != unset_coord) {
                continue;
            }
            const subconns = graph.inner.items[conn];
            var a: usize = Graph.no_connection;
            var a_coord: [2]i32 = undefined;
            var b: usize = Graph.no_connection;
            var b_coord: [2]i32 = undefined;
            for (subconns) |sc| {
                if (sc != Graph.no_connection and coordinates[sc][0] != unset_coord) {
                    if (a == Graph.no_connection) {
                        a = sc;
                        a_coord = coordinates[sc];
                    } else {
                        b = sc;
                        b_coord = coordinates[sc];
                    }
                }
            }
            if (a != Graph.no_connection and b != Graph.no_connection) {
                if (a_coord[0] == b_coord[0] + 1 and a_coord[1] + 1 == b_coord[1]) {
                    coordinates[conn][0] = a_coord[0];
                    coordinates[conn][1] = b_coord[1];
                } else if (b_coord[0] == a_coord[0] + 1 and b_coord[1] + 1 == a_coord[1]) {
                    coordinates[conn][0] = b_coord[0];
                    coordinates[conn][1] = a_coord[1];
                } else {
                    return error.InvalidGraph;
                }
                try queue.append(gpa, conn);
            }
        }
    }

    return coordinates;
}

fn discoverEdge(comptime dir: Direction, graph: *const Graph, coordinates: [][2]i32, start: usize, root: usize) !void {
    var prev = root;
    var current = start;
    var pos: usize = 1;
    while (true) {
        switch (dir) {
            .x => coordinates[current] = [2]i32{ @intCast(pos), 0 },
            .y => coordinates[current] = [2]i32{ 0, @intCast(pos) },
        }
        const conns = graph.inner.items[current];
        if (Graph.numConnections(&conns) == 2) {
            break;
        } else if (Graph.numConnections(&conns) != 3) {
            return error.InvalidGraph;
        }
        var match = false;
        for (conns) |conn| {
            const conn_conns = Graph.numConnections(&graph.inner.items[conn]);
            if (conn != prev and (conn_conns == 2 or conn_conns == 3)) {
                prev = current;
                current = conn;
                match = true;
                break;
            }
        }
        if (!match) {
            return error.InvalidGraph;
        }

        pos += 1;
        if (pos == 10000) {
            return error.InvalidGraph;
        }
    }
}

const unset_coord: i32 = std.math.maxInt(i32);
const QueueItem = struct {
    node: usize,
    direction: Direction,
    prev: usize,
};
const Direction = enum {
    x,
    y,
};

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

    pub fn sharedConnection(graph: *const Graph, a: usize, b: usize, exclude: usize) !usize {
        var result = Graph.no_connection;
        for (graph.inner.items[a]) |a_conn| {
            if (a_conn == exclude or a_conn == Graph.no_connection) {
                continue;
            }
            if (std.mem.findScalar(usize, &graph.inner.items[b], a_conn) != null) {
                result = a_conn;
                break;
            }
        }
        if (result == Graph.no_connection) {
            return error.NoSharedNeighbour;
        }
        return result;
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
