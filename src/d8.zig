const std = @import("std");
const shared = @import("shared.zig");

pub fn d8a(ctx: shared.Ctx) anyerror![]u8 {
    const input = try parseInput(ctx);
    var output = try ctx.gpa.alloc(u8, input.pw_length);
    for (0..input.pw_length) |i| {
        output[i] = computeCharacter(input.seed, @as(u64, input.pw_start + i - 1));
    }
    return output;
}

pub fn d8b(ctx: shared.Ctx) anyerror![]u8 {
    const input = try parseInput(ctx);
    var output = try ctx.gpa.alloc(u8, input.pw_length);
    for (0..input.pw_length) |i| {
        output[i] = computeCharacter(input.seed, @as(u64, input.pw_start + i - 1) + 100000000000000);
    }
    return output;
}

fn computeCharacter(seed: []const u8, target: u64) u8 {
    var pos = target;
    while (pos >= seed.len) {
        const n: u64 = @divFloor(1 + std.math.sqrt(1 + 8 * (pos - seed.len)), 2) - 1;
        const src_start = n;
        const dst_end_incl: u64 = seed.len + @divExact(n * n + n, 2) + n;
        pos = (dst_end_incl - pos) + src_start;
    }
    return seed[pos];
}

const Input = struct {
    seed: []const u8,
    pw_start: usize,
    pw_length: usize,
};

fn parseInput(ctx: shared.Ctx) !Input {
    var lines = std.mem.tokenizeAny(u8, ctx.input, "\r\n");
    const seed_line = lines.next() orelse return error.InvalidFormat;
    const seed = seed_line[6..]; // "Seed: "
    const pw_start_line = lines.next() orelse return error.InvalidFormat;
    const pw_start = pw_start_line[16..]; // "Password start: "
    const pw_length_line = lines.next() orelse return error.InvalidFormat;
    const pw_length = pw_length_line[17..]; // "Password length: "
    return .{
        .seed = seed,
        .pw_start = try std.fmt.parseInt(usize, pw_start, 10),
        .pw_length = try std.fmt.parseInt(usize, pw_length, 10),
    };
}

test "d8a" {
    try shared.expectTaskStr(d8a, "dceacbed",
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    );
}

test "d8b" {
    try shared.expectTaskStr(d8b, "edebcaac",
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    );
}
