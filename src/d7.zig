const std = @import("std");
const shared = @import("shared.zig");

pub fn d7a(ctx: shared.Ctx) anyerror![]u8 {
    return ctx.gpa.dupe(u8, "Hello, world!");
}

pub fn parseInput(ctx: shared.Ctx) !Input {
    const names = std.StringHashMap(usize).init(ctx.gpa);
    errdefer names.deinit();
    const instrs = try std.ArrayList(Instr).initCapacity(ctx.gpa, 10);
    errdefer instrs.deinit(ctx.gpa);

    return .{
        .names = names,
        .instrs = instrs,
    };
}

const Input = struct {
    names: std.StringHashMap(usize),
    instrs: std.ArrayList(Instr),
};
const Instr = union(enum) {
    abs: [2]i32,
    rel: struct {[2]i32, usize},
    mid: struct {usize, usize}
};