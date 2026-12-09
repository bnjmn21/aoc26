const std = @import("std");
const shared = @import("shared.zig");

pub fn d7a(ctx: shared.Ctx) anyerror![]u8 {
    var names, var instrs = try parseInput(ctx);
    defer names.deinit();
    defer instrs.deinit(ctx.gpa);
    const positions = try ctx.gpa.alloc(Vec2, instrs.items.len);
    defer ctx.gpa.free(positions);
    @memset(positions, @splat(unset_position));
    const shovel_id = names.get("SHOVEL") orelse return error.PositionNotFound;
    const shovel = try find_position(instrs.items, positions, shovel_id);
    return ctx.gpa.print("{any},{any}", .{ shovel[0], shovel[1] });
}

pub fn find_position(instrs: []const Instr, positions: []Vec2, to_resolve: usize) !Vec2 {
    if (positions[to_resolve][0] != unset_position) {
        return positions[to_resolve];
    }
    switch (instrs[to_resolve]) {
        .invalid => return error.PositionNotFound,
        .abs => |pos| {
            positions[to_resolve] = pos;
            return pos;
        },
        .rel => |rel| {
            const rel_pos = try find_position(instrs, positions, rel.@"1");
            const result = rel.@"0" + rel_pos;
            positions[to_resolve] = result;
            return result;
        },
        .mid => |mid| {
            const a_pos = try find_position(instrs, positions, mid.@"0");
            const b_pos = try find_position(instrs, positions, mid.@"1");
            const result = (a_pos + b_pos) / @as(Vec2, @splat(2));
            positions[to_resolve] = result;
            return result;
        },
    }
}

fn parseInput(ctx: shared.Ctx) !struct { std.StringHashMap(usize), std.ArrayList(Instr) } {
    var names = std.StringHashMap(usize).init(ctx.gpa);
    errdefer names.deinit();
    var instrs = try std.ArrayList(Instr).initCapacity(ctx.gpa, 10);
    errdefer instrs.deinit(ctx.gpa);

    var lines = std.mem.tokenizeAny(u8, ctx.input, "\r\n");
    while (lines.next()) |line| {
        const name_end = std.mem.findScalar(u8, line, ' ') orelse {
            return error.InvalidFormat;
        };
        const id = try getOrInsertName(&names, line[0..name_end], instrs.items.len);
        try shared.expandSizeToContain(Instr, .invalid, &instrs, ctx.gpa, id);
        if (std.mem.find(u8, line, "at")) |at_pos| {
            const pos = try parseVec2(line[(at_pos + 3)..]);
            instrs.items[id] = .{ .abs = pos };
        } else if (std.mem.find(u8, line, "from")) |from_pos| {
            const is_pos = std.mem.find(u8, line, "is") orelse {
                return error.InvalidFormat;
            };
            const rel_id = try getOrInsertName(&names, line[(from_pos + 5)..], instrs.items.len);
            try shared.expandSizeToContain(Instr, .invalid, &instrs, ctx.gpa, rel_id);
            const pos = try parseVec2(line[(is_pos + 3)..(from_pos - 1)]);
            instrs.items[id] = .{ .rel = .{ pos, rel_id } };
        } else if (std.mem.find(u8, line, "between")) |between_pos| {
            const and_pos = std.mem.find(u8, line, "and") orelse {
                return error.InvalidFormat;
            };
            const a_id = try getOrInsertName(&names, line[(between_pos + 8)..(and_pos - 1)], instrs.items.len);
            try shared.expandSizeToContain(Instr, .invalid, &instrs, ctx.gpa, a_id);
            const b_id = try getOrInsertName(&names, line[(and_pos + 4)..], instrs.items.len);
            try shared.expandSizeToContain(Instr, .invalid, &instrs, ctx.gpa, b_id);
            instrs.items[id] = .{ .mid = .{ a_id, b_id } };
        } else return error.InvalidFormat;
    }

    return .{ names, instrs };
}

const Vec2 = @Vector(2, i32);
const unset_position: i32 = std.math.maxInt(i32);

const Instr = union(enum) {
    invalid,
    abs: Vec2,
    rel: struct { Vec2, usize },
    mid: struct { usize, usize },
};

pub fn d7b(ctx: shared.Ctx) anyerror![]u8 {
    var names, var instrs = try parseInput(ctx);
    defer names.deinit();
    defer instrs.deinit(ctx.gpa);
    const positions = try ctx.gpa.alloc(Vec2, instrs.items.len);
    defer ctx.gpa.free(positions);
    @memset(positions, @splat(unset_position));
    const shovel_id = names.get("X") orelse return error.PositionNotFound;
    const shovel = try find_position(instrs.items, positions, shovel_id);
    return ctx.gpa.print("{any},{any}", .{ shovel[0], shovel[1] });
}

const no_relations: []usize = {};

const AdvancedInput = struct {
    names: std.StringHashMap(usize),
    alloc: std.heap.ArenaAllocator,
    instrs: [][]AdvancedInstr,
};

const AdvancedInstr = union(enum) {
    abs: struct { name: usize, pos: Vec2 },
    rel: struct { dst: usize, rel: Vec2, src: usize },
    mid: struct { dst: usize, a: usize, b: usize },
};

fn parseInputAdvanced(ctx: shared.Ctx) !AdvancedInput {
    const arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    const allocator = arena.allocator();
    const relations = try std.ArrayList([]AdvancedInstr).initCapacity(ctx.gpa, 10);
    @memset(relations, no_relations);
    var lines = std.mem.tokenizeAny(u8, ctx.input, "\r\n");
}

fn getOrInsertName(names: *std.StringHashMap(usize), name: []const u8, new_id: usize) !usize {
    const existing = try names.getOrPut(name);
    if (existing.found_existing) {
        return existing.value_ptr.*;
    } else {
        existing.value_ptr.* = new_id;
        return new_id;
    }
}

fn parseVec2(input: []const u8) !Vec2 {
    const split_pos = std.mem.findScalar(u8, input, ',') orelse {
        return error.InvalidFormat;
    };
    return Vec2{
        try std.fmt.parseInt(i32, input[0..split_pos], 10),
        try std.fmt.parseInt(i32, input[(split_pos + 1)..], 10),
    };
}

test "d7a" {
    try shared.expectTaskStr(d7a, "10185,13797",
        \\A is at 10606,13707
        \\B is +17,-161 from A
        \\C is -91,+60 from D
        \\E is at 10379,13888
        \\G is +0,-0 from H
        \\SHOVEL is between F and C
        \\F is at 9960,13817
        \\D is between E and B
    );
}

test "d7b" {
    try shared.expectTaskStr(d7b, "0,2",
        \\A is at 0,0
        \\A is +10,+10 from Y
        \\C is +10,+12 from Y
        \\C is +0,+0 from X
    );
    try shared.expectTaskStr(d7b, "4,0",
        \\A is at 0,0
        \\B is at 2,0
        \\B is between A and X
    );
}
