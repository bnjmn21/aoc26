const std = @import("std");
const shared = @import("shared.zig");

pub fn d4a(ctx: shared.Ctx) anyerror!u64 {
    var total: u64 = 0;
    var lines = std.mem.tokenizeScalar(u8, ctx.input, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, "\r");
        patterns: for (1..(line.len + 1)) |plen| {
            var pattern = try ctx.gpa.dupe(u8, line[0..plen]);
            defer ctx.gpa.free(pattern);
            for (plen..line.len) |i| {
                if (line[i] == '?') {
                    continue;
                } else if (pattern[i % plen] == '?') {
                    pattern[i % plen] = line[i];
                } else if (pattern[i % plen] != line[i]) {
                    continue :patterns;
                }
            }
            total += plen;
            break;
        }
    }
    return total;
}

pub fn d4b(ctx: shared.Ctx) anyerror!u64 {
    const line = try shared.removeOwned(ctx.input, ctx.gpa, "\n\r");
    defer ctx.gpa.free(line);
    patterns: for (1..(line.len + 1)) |plen| {
        var pattern = try ctx.gpa.dupe(u8, line[0..plen]);
        defer ctx.gpa.free(pattern);
        for (plen..line.len) |i| {
            if (line[i] == '?') {
                continue;
            } else if (pattern[i % plen] == '?') {
                pattern[i % plen] = line[i];
            } else if (pattern[i % plen] != line[i]) {
                continue :patterns;
            }
        }
        return plen;
    }
    unreachable;
}

test "d4a" {
    try shared.expectTask(d4a, 16,
        \\rgbrgbrgbr
        \\?rv
        \\o??v???y
        \\??bg?v??
        \\??b?????
        \\???
    );
}

test "d4a single line" {
    try shared.expectTask(d4a, 3, "rgbrgbrgbr");
    try shared.expectTask(d4a, 2, "?rv");
    try shared.expectTask(d4a, 5, "o??v???y");
    try shared.expectTask(d4a, 4, "??bg?v??");
    try shared.expectTask(d4a, 1, "??b?????");
    try shared.expectTask(d4a, 1, "???");
}

test "d4a extra" {
    try shared.expectTask(d4a, 6, "og?ryv");
}

test "d4b" {
    try shared.expectTask(d4b, 16,
        \\rro??
        \\?g
        \\?g???
        \\??r?????
        \\??g?
        \\??
        \\yy?v?o
        \\???v
        \\b?g??
        \\?y??v?or
        \\????r?o
        \\??
        \\?????
        \\?r??v?r
    );
}
