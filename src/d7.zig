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
    var names, var instrs, var positions = try parseInputB(ctx);
    defer names.deinit();
    defer deinitInstrs(&instrs, ctx.gpa);
    defer positions.deinit(ctx.gpa);

    for (positions.items, 0..) |pos, i| {
        if (pos[0] != unset_position) {
            try propagate(&instrs, positions.items, i);
        }
    }

    const x_id = names.get("X") orelse return error.PositionNotFound;
    const x_pos = positions.items[x_id];
    if (x_pos[0] == unset_position) {
        return error.Underdetermined;
    }
    return ctx.gpa.print("{any},{any}", .{ x_pos[0], x_pos[1] });
}

fn propagate(instrs: *const InstrsB, positions: []Vec2, to_propagate: usize) error{Overdetermined}!void {
    std.debug.assert(positions[to_propagate][0] != unset_position);
    const this_pos = positions[to_propagate];
    for (instrs.items[to_propagate].items) |instr| {
        switch (instr) {
            .rel => |rel| {
                try setOrCheckAndPropagate(instrs, positions, rel.@"1", this_pos - rel.@"0");
            },
            .mid => |mid| {
                if (positions[mid.@"1"][0] != unset_position) {
                    const pos = this_pos - positions[mid.@"1"] + this_pos;
                    try setOrCheckAndPropagate(instrs, positions, mid.@"0", pos);
                }
                if (positions[mid.@"0"][0] != unset_position) {
                    const pos = this_pos - positions[mid.@"0"] + this_pos;
                    try setOrCheckAndPropagate(instrs, positions, mid.@"1", pos);
                }
            },
            .extend => |ext| {
                if (positions[ext.@"0"][0] != unset_position) {
                    const pos = (this_pos + positions[ext.@"0"]) / @as(Vec2, @splat(2));
                    try setOrCheckAndPropagate(instrs, positions, ext.@"1", pos);
                }
                if (positions[ext.@"1"][0] != unset_position) {
                    const pos = positions[ext.@"1"] - this_pos + positions[ext.@"1"];
                    try setOrCheckAndPropagate(instrs, positions, ext.@"0", pos);
                }
            },
        }
    }
}

fn setOrCheckAndPropagate(instrs: *const InstrsB, positions: []Vec2, id: usize, pos: Vec2) !void {
    if (positions[id][0] == unset_position) {
        positions[id] = pos;
        try propagate(instrs, positions, id);
    } else if (@reduce(.Or, positions[id] != pos)) {
        return error.Overdetermined;
    }
}

const no_instrs = std.ArrayList(InstrB).empty;

const InstrB = union(enum) {
    rel: struct { Vec2, usize },
    mid: struct { usize, usize },
    extend: struct { usize, usize },
};

const InstrsB = std.ArrayList(std.ArrayList(InstrB));

fn parseInputB(ctx: shared.Ctx) !struct { std.StringHashMap(usize), InstrsB, std.ArrayList(Vec2) } {
    // ...
}

fn deinitInstrs(instrs: *InstrsB, gpa: std.mem.Allocator) void {
    for (0..instrs.items.len) |i| {
        instrs.items[i].deinit(gpa);
    }
    instrs.deinit(gpa);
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
    // try shared.expectTaskStr(d7b, "-10,-10",
    //     \\A is at 0,0
    //     \\A is +10,+10 from X
    // );
    // try shared.expectTaskStr(d7b, "4,0",
    //     \\A is at 0,0
    //     \\B is at 2,0
    //     \\B is between A and X
    // );
    // try shared.expectTaskStr(d7b, "2,0",
    //     \\X is between D and B
    //     \\X is between A and B
    //     \\X is between A and C
    //     \\D is at 0,0
    //     \\C is at 4,0
    // );
}

fn gaussian_elimination(eqs: []Equation) !std.heap.ArenaAllocator {
    std.mem.sortUnstable(Equation, eqs, {}, Equation.ordering);
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    errdefer arena.deinit();
    const alloc = arena.allocator();

    for (0..eqs.len) |i| {
        if (eqs[i].terms.len == 0) {
            break;
        }
        const pivot = eqs[i].terms[0];
        for ((i + 1)..eqs.len) |j| {
            if (eqs[j].terms.len == 0) {
                break;
            }
            if (eqs[j].terms[0].variable > pivot.variable) {
                break;
            }
            const j_pivot = eqs[j].terms[0];
            std.debug.assert(j_pivot.variable == pivot.variable);
            const j_factor = @abs(j_pivot.factor);
            const i_factor = @abs(pivot.factor);
            const gcd = std.math.gcd(i_factor, j_factor);
            const sign: i64 = -std.math.sign(j_pivot.factor) * std.math.sign(pivot.factor);
            std.debug.assert(sign != 0);
            eqs[j] = try Equation.merge(eqs[i], @as(i64, @intCast(gcd / j_factor)) * sign, eqs[j], @as(i64, @intCast(gcd / i_factor)), alloc);
        }
        std.sort.insertion(Equation, eqs, {}, Equation.ordering);
    }

    return arena;
}

const Equation = struct {
    terms: []Term,
    rhs: @Vector(2, i64),

    pub fn new(terms: []Term, rhs: @Vector(2, i64)) Equation {
        std.mem.sortUnstable(Term, terms, {}, Term.ordering);
        return Equation{ .terms = terms, .rhs = rhs };
    }

    pub fn ordering(_: void, lhs: Equation, rhs: Equation) bool {
        if (rhs.terms.len == 0) {
            return lhs.terms.len != 0;
        }
        if (lhs.terms.len == 0) {
            return false;
        }
        return lhs.terms[0].variable < rhs.terms[0].variable;
    }

    pub fn merge(a: Equation, a_fac: i64, b: Equation, b_fac: i64, gpa: std.mem.Allocator) error{OutOfMemory}!Equation {
        std.debug.assert(a_fac != 0);
        std.debug.assert(b_fac != 0);
        const merged = try gpa.alloc(Term, a.terms.len + b.terms.len);
        var a_i: usize = 0;
        var b_i: usize = 0;
        var merged_i: usize = 0;
        while (a_i < a.terms.len and b_i < b.terms.len) {
            const a_var = a.terms[a_i].variable;
            const b_var = b.terms[b_i].variable;
            if (a_var == b_var) {
                const factor = a.terms[a_i].factor * a_fac + b.terms[b_i].factor * b_fac;
                if (factor != 0) {
                    merged[merged_i] = .{ .variable = a_var, .factor = factor };
                    merged_i += 1;
                }
                a_i += 1;
                b_i += 1;
            } else if (a_var < b_var) {
                merged[merged_i] = .{ .variable = a_var, .factor = a.terms[a_i].factor * a_fac };
                merged_i += 1;
                a_i += 1;
            } else {
                merged[merged_i] = .{ .variable = b_var, .factor = b.terms[b_i].factor * b_fac };
                merged_i += 1;
                b_i += 1;
            }
        }
        @memcpy(merged[merged_i..][0..(a.terms.len - a_i)], a.terms[a_i..]);
        merged_i += a.terms.len - a_i;
        @memcpy(merged[merged_i..][0..(b.terms.len - b_i)], b.terms[b_i..]);
        merged_i += b.terms.len - b_i;
        return .{
            .terms = merged[0..merged_i],
            .rhs = a.rhs * @Vector(2, i64){ a_fac, a_fac } + b.rhs * @Vector(2, i64){ b_fac, b_fac },
        };
    }

    pub fn simplify(self: *Equation) void {
        if (self.terms.len == 0) {
            std.debug.assert(self.rhs[0] == 0);
            std.debug.assert(self.rhs[1] == 0);
            return;
        }
        if (self.rhs[0] == 0 and self.rhs[1] == 0) {
            var gcd = @abs(self.terms[0].factor);
            for (self.terms[1..]) |term| {
                gcd = std.math.gcd(gcd, @abs(term.factor));
            }
            for (0..self.terms.len) |i| {
                self.terms[i].factor = @divExact(self.terms[i].factor, @as(i64, @intCast(gcd)));
            }
            return;
        }

        var gcd = if (self.rhs[0] == 0)
            @abs(self.rhs[1])
        else if (self.rhs[1] == 0)
            @abs(self.rhs[0])
        else
            std.math.gcd(@abs(self.rhs[0]), @abs(self.rhs[1]));
        for (self.terms) |term| {
            gcd = std.math.gcd(gcd, @abs(term.factor));
        }
        for (0..self.terms.len) |i| {
            self.terms[i].factor = @divExact(self.terms[i].factor, @as(i64, @intCast(gcd)));
        }
        self.rhs /= @splat(@intCast(gcd));
        return;
    }

    pub fn extract_var(self: *Equation) @Vector(2, i64) {
        std.debug.assert(self.terms.len == 1);
        return @divExact(self.rhs, @as(@Vector(2, i64), @splat(self.terms[0].factor)));
    }

    pub fn format(self: *const Equation, w: *std.Io.Writer) std.Io.Writer.Error!void {
        try w.print("{d},{d} = ", .{ self.rhs[0], self.rhs[1] });
        for (self.terms) |term| {
            try w.print(" {d}{s}", .{ term.factor, ([_][]const u8{ "a", "b", "c", "d", "x" })[term.variable] });
        }
    }
};

const Term = struct {
    variable: usize,
    factor: i64,

    pub fn ordering(_: void, lhs: Term, rhs: Term) bool {
        return lhs.variable < rhs.variable;
    }
};

test "equation new" {
    var terms = [4]Term{
        .{ .variable = 2, .factor = 1 },
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 0, .factor = 1 },
        .{ .variable = 3, .factor = 1 },
    };
    var ordered_terms = [4]Term{
        .{ .variable = 0, .factor = 1 },
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 2, .factor = 1 },
        .{ .variable = 3, .factor = 1 },
    };
    try std.testing.expectEqualDeep(
        Equation.new(&ordered_terms, @splat(0)),
        Equation.new(&terms, @splat(0)),
    );
}

test "equation ordering" {
    var terms1 = [_]Term{
        .{ .variable = 0, .factor = 1 },
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 2, .factor = 1 },
    };
    var terms2 = [_]Term{
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 2, .factor = 1 },
    };
    var terms3 = [_]Term{};

    var eqs = [_]Equation{
        .{ .terms = &terms3, .rhs = @splat(0) },
        .{ .terms = &terms1, .rhs = @splat(0) },
        .{ .terms = &terms2, .rhs = @splat(0) },
    };
    const ordered_eqs = [_]Equation{
        .{ .terms = &terms1, .rhs = @splat(0) },
        .{ .terms = &terms2, .rhs = @splat(0) },
        .{ .terms = &terms3, .rhs = @splat(0) },
    };
    std.mem.sortUnstable(Equation, &eqs, {}, Equation.ordering);
    try std.testing.expectEqualDeep(ordered_eqs, eqs);
}

test "gaussian elim" {
    // X is between D and B
    // X is between A and B
    // X is between A and C
    // D is at 0,0
    // C is at 4,0

    // 0,0 =    1B   +1D-2X
    // 0,0 = 1A+1B      -2X
    // 0,0 = 1A   +1C   -2X
    // 0,0 =          1D
    // 4,0 =       1C

    // X = 2,0

    var terms1 = [_]Term{
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 3, .factor = 1 },
        .{ .variable = 4, .factor = -2 },
    };
    var terms2 = [_]Term{
        .{ .variable = 0, .factor = 1 },
        .{ .variable = 1, .factor = 1 },
        .{ .variable = 4, .factor = -2 },
    };
    var terms3 = [_]Term{
        .{ .variable = 0, .factor = 1 },
        .{ .variable = 2, .factor = 1 },
        .{ .variable = 4, .factor = -2 },
    };
    var terms4 = [_]Term{
        .{ .variable = 3, .factor = 1 },
    };
    var terms5 = [_]Term{
        .{ .variable = 2, .factor = 1 },
    };
    var eqs = [_]Equation{
        .{ .terms = &terms1, .rhs = @splat(0) },
        .{ .terms = &terms2, .rhs = @splat(0) },
        .{ .terms = &terms3, .rhs = @splat(0) },
        .{ .terms = &terms4, .rhs = @splat(0) },
        .{ .terms = &terms5, .rhs = @Vector(2, i64){ 4, 0 } },
    };
    const arena = try gaussian_elimination(&eqs);
    defer arena.deinit();
    try std.testing.expectEqual(5, eqs.len);
    try std.testing.expectEqual(1, eqs[4].terms.len);
    try std.testing.expectEqual(4, eqs[4].terms[0].variable);
    const result = eqs[4].extract_var();
    try std.testing.expectEqual(@Vector(2, i64){ 2, 0 }, result);
}
