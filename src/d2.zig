const std = @import("std");
const shared = @import("shared.zig");

pub fn d2a(ctx: shared.Ctx) anyerror!u64 {
    var last_wp: u64 = 0;
    var pos: u64 = 0;
    for (ctx.input) |c| {
        const wp = try @as(error{UnexpectedCharacter}!u64, switch (c) {
            'r' => 0,
            'o' => 1,
            'y' => 2,
            'g' => 3,
            'b' => 4,
            'v' => 5,
            else => error.UnexpectedCharacter,
        });
        const raw_dist = (wp + 6) - last_wp;
        const dist = if (raw_dist > 6) raw_dist - 6 else raw_dist;
        pos += dist;
        last_wp = wp;
    }
    return pos;
}

pub fn d2b(ctx: shared.Ctx) anyerror!u64 {
    const counts = [_]usize{
        std.mem.countScalar(u8, ctx.input, 'v'),
        std.mem.countScalar(u8, ctx.input, 'b'),
        std.mem.countScalar(u8, ctx.input, 'g'),
        std.mem.countScalar(u8, ctx.input, 'y'),
        std.mem.countScalar(u8, ctx.input, 'o'),
    };
    var total: u64 = std.mem.countScalar(u8, ctx.input, 'r') * 6;
    var previous_i: u64 = 0;
    for (counts, 1..) |c, i| {
        if (c == 0) {
            continue;
        }
        const additional = (6 - (i - previous_i)) + ((c - 1) * 6);
        total += additional;
        previous_i = i;
    }
    return total;
}

test "d2a" {
    try shared.expectTask(d2a, 16, "obbvb");
    try shared.expectTask(d2a, 11, "roygbv");
    try shared.expectTask(d2a, 30, "vbgyor");
    try shared.expectTask(d2a, 35, "vvvvvv");
}

test "d2b" {
    try shared.expectTask(d2b, 32, "rybryb");
    try shared.expectTask(d2b, 33, "rvvvbg");
    try shared.expectTask(d2b, 55, "groovyyoyo");
    try shared.expectTask(d2b, 103, "roygbvroygbvroygbv");
}
