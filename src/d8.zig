const std = @import("std");
const shared = @import("shared.zig");

pub fn d8a(ctx: shared.Ctx) anyerror![]u8 {
    const input = try parseInput(ctx);
    var state = try ctx.gpa.alloc(u8, input.pw_start + input.pw_length - 1);
    defer ctx.gpa.free(state);
    @memcpy(state[0..input.seed.len], input.seed);
    var len = input.seed.len;
    var n: usize = 0;
    while (len <= state.len) {
        const cutoff = if (len + n + 1 > state.len) (len + n + 1) - state.len else 0;
        const src_start = n + cutoff;
        const src_end = n + n + 1;
        const dst_start = len;
        var rev_iter = std.mem.reverseIterator(state[src_start..src_end]);
        var i = dst_start;
        while (rev_iter.next()) |val| {
            state[i] = val;
            i += 1;
        }
        len += n + 1;
        n += 1;
    }
    return ctx.gpa.dupe(u8, state[(input.pw_start - 1)..]);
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
