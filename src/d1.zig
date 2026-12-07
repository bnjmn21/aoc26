const std = @import("std");
const shared = @import("shared.zig");

pub fn d1a(ctx: shared.Ctx) anyerror!u64 {
    var lines = std.mem.tokenizeScalar(u8, ctx.input, '\n');
    var counts = try std.ArrayList(u32).initCapacity(ctx.gpa, 10);
    defer counts.deinit(ctx.gpa);
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, "\r");
        const num = try std.fmt.parseInt(u32, line, 10);
        if (counts.items.len <= num) {
            try counts.appendNTimes(ctx.gpa, 0, num - counts.items.len + 1);
        }
        counts.items[num] += 1;
    }
    var top3: [3]struct { u32, u32 } = @splat(.{ 0, 0 });
    for (counts.items, 0..) |count, i| {
        insertSortedAscending(3, struct { u32, u32 }, &top3, .{ @intCast(i), count }, bySecond);
    }
    return top3[0].@"0" * top3[1].@"0" * top3[2].@"0";
}

pub fn d1b(ctx: shared.Ctx) anyerror!u64 {
    var lines = std.mem.tokenizeScalar(u8, ctx.input, '\n');
    var counts = try std.ArrayList(u32).initCapacity(ctx.gpa, 10);
    defer counts.deinit(ctx.gpa);
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, "\r");
        const num = try std.fmt.parseInt(u32, line, 10);
        if (counts.items.len <= num) {
            try counts.appendNTimes(ctx.gpa, 0, num - counts.items.len + 1);
        }
        counts.items[num] += 1;
    }
    var top3: [3]struct { u32, u32 } = @splat(.{ 0, 9999 });
    for (counts.items, 0..) |count, i| {
        if (count == 0) {
            continue;
        }
        insertSortedDescending(3, struct { u32, u32 }, &top3, .{ @intCast(i), count }, bySecond);
    }
    return top3[0].@"0" * top3[1].@"0" * top3[2].@"0";
}

fn bySecond(v: struct { u32, u32 }) u32 {
    return v.@"1";
}

fn insertSortedAscending(comptime n: usize, comptime T: type, array: *[n]T, item: T, comptime by: fn (T) u32) void {
    for (array, 0..) |v, i| {
        if (by(item) > by(v)) {
            @memmove(array[i + 1 ..], array[i .. array.len - 1]);
            array[i] = item;
            return;
        }
    }
}

fn insertSortedDescending(comptime n: usize, comptime T: type, array: *[n]T, item: T, comptime by: fn (T) u32) void {
    for (array, 0..) |v, i| {
        if (by(item) < by(v)) {
            @memmove(array[i + 1 ..], array[i .. array.len - 1]);
            array[i] = item;
            return;
        }
    }
}

test "d1a" {
    try shared.expectTask(d1a, 186276,
        \\57
        \\57
        \\55
        \\57
        \\76
        \\78
        \\57
        \\45
        \\43
        \\78
        \\43
        \\76
        \\43
        \\78
        \\57
        \\45
        \\57
        \\76
        \\43
        \\43
        \\76
    );
}

test "d1b" {
    try shared.expectTask(d1b, 193050,
        \\57
        \\57
        \\55
        \\57
        \\76
        \\78
        \\57
        \\45
        \\43
        \\78
        \\43
        \\76
        \\43
        \\78
        \\57
        \\45
        \\57
        \\76
        \\43
        \\43
        \\76
    );
}
