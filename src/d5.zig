const std = @import("std");
const shared = @import("shared.zig");

pub fn d5a(ctx: shared.Ctx) anyerror!u64 {
    var buttons = try parseInput(ctx);
    defer buttons.deinit(ctx.gpa);
    var results = Results.init(ctx.gpa);
    defer results.deinit();

    try results.put(0, 0);
    try d5aRecursive(&results, buttons, 0, 0);

    var result: usize = 0;
    var iter = results.keyIterator();
    while (iter.next()) |num| {
        result += num.*;
    }
    return result;
}

fn d5aRecursive(results: *Results, buttons: std.ArrayList(Command), depth: usize, num: usize) !void {
    const new_depth = depth + 1;
    for (buttons.items) |btn| {
        const new_num = btn.apply(num);
        const existing = try results.getOrPut(new_num);
        if (existing.found_existing and existing.value_ptr.* <= new_depth) {
            continue;
        } else {
            existing.value_ptr.* = new_depth;
        }
        if (new_depth < 3) {
            try d5aRecursive(results, buttons, new_depth, new_num);
        }
    }
}

const Results = std.hash_map.AutoHashMap(usize, usize);

pub fn d5b(ctx: shared.Ctx) anyerror!u64 {
    var buttons = try parseInput(ctx);
    defer buttons.deinit(ctx.gpa);
    var results = try shared.BitArray.init(ctx.gpa, 10000);
    defer results.deinit(ctx.gpa);

    results.setBit(0, true);
    try d5bRecursive(&results, buttons, 0, 0);

    var result: usize = 0;
    var last_num: usize = 0;
    while (results.findBitInRange(last_num, 10000)) |num| {
        result += num;
        last_num = num + 1;
    }
    return result;
}

fn d5bRecursive(results: *shared.BitArray, buttons: std.ArrayList(Command), depth: usize, num: usize) !void {
    const new_depth = depth + 1;
    for (buttons.items) |btn| {
        const new_num = btn.apply(num);
        if (new_num > 9999) {
            continue;
        }
        if (results.getBit(new_num)) {
            continue;
        }
        results.setBit(new_num, true);
        try d5bRecursive(results, buttons, new_depth, new_num);
    }
}

const Command = union(enum) {
    push: usize,
    mul: usize,
    div: usize,
    replace: struct { usize, usize },
    oct,
    bksp,

    pub fn apply(cmd: Command, num: usize) usize {
        switch (cmd) {
            .push => |a| {
                return (num * 10) + a;
            },
            .mul => |a| {
                return num * a;
            },
            .div => |a| {
                return num / a;
            },
            .replace => |args| {
                const a, const b = args;
                var place: usize = 1;
                var result: usize = 0;
                while (true) {
                    if (place > num and place != 1) {
                        break;
                    }
                    const digit = (num / place) % 10;
                    if (digit == a) {
                        result += b * place;
                    } else {
                        result += digit * place;
                    }
                    place *= 10;
                }
                return result;
            },
            .oct => {
                var place_dec: usize = 1;
                var place_oct: usize = 1;
                var result: usize = 0;
                while (true) {
                    if (place_oct > num) {
                        break;
                    }
                    result += ((num / place_oct) % 8) * place_dec;
                    place_dec *= 10;
                    place_oct *= 8;
                }
                return result;
            },
            .bksp => {
                return num / 10;
            },
        }
    }
};

fn parseInput(ctx: shared.Ctx) !std.ArrayList(Command) {
    var input = std.mem.tokenizeAny(u8, ctx.input, " []");
    var count_iter = std.mem.tokenizeAny(u8, ctx.input, " []");
    const command_len = shared.countIter(&count_iter);
    var commands = try std.ArrayList(Command).initCapacity(ctx.gpa, command_len);
    while (input.next()) |cmd| {
        if (std.mem.eql(u8, cmd, "oct")) {
            commands.appendAssumeCapacity(.oct);
        } else if (std.mem.eql(u8, cmd, "bksp")) {
            commands.appendAssumeCapacity(.bksp);
        } else if (cmd[0] == '*') {
            const a = try std.fmt.parseInt(usize, cmd[1..], 10);
            commands.appendAssumeCapacity(.{ .mul = a });
        } else if (cmd[0] == '/') {
            const a = try std.fmt.parseInt(usize, cmd[1..], 10);
            commands.appendAssumeCapacity(.{ .div = a });
        } else if (std.mem.find(u8, cmd, "->")) |pos| {
            const a = try std.fmt.parseInt(usize, cmd[0..pos], 10);
            const b = try std.fmt.parseInt(usize, cmd[pos + 2 ..], 10);
            commands.appendAssumeCapacity(.{ .replace = .{ a, b } });
        } else {
            const a = try std.fmt.parseInt(usize, cmd, 10);
            commands.appendAssumeCapacity(.{ .push = a });
        }
    }
    return commands;
}

test "Command.apply" {
    try std.testing.expectEqual(3, Command.apply(.{ .push = 3 }, 0));
    try std.testing.expectEqual(23, Command.apply(.{ .push = 3 }, 2));
    try std.testing.expectEqual(0, Command.apply(.{ .mul = 11 }, 0));
    try std.testing.expectEqual(1353, Command.apply(.{ .mul = 11 }, 123));
    try std.testing.expectEqual(16, Command.apply(.{ .div = 7 }, 118));
    try std.testing.expectEqual(2, Command.apply(.{ .div = 7 }, 16));
    try std.testing.expectEqual(5, Command.apply(.{ .div = 2 }, 11));
    try std.testing.expectEqual(808, Command.apply(.{ .replace = .{ 1, 8 } }, 101));
    try std.testing.expectEqual(8, Command.apply(.{ .replace = .{ 0, 8 } }, 0));
    try std.testing.expectEqual(181, Command.apply(.{ .replace = .{ 0, 8 } }, 101));
    try std.testing.expectEqual(173, Command.apply(.oct, 123));
    try std.testing.expectEqual(255, Command.apply(.oct, 173));
    try std.testing.expectEqual(11, Command.apply(.oct, 9));
    try std.testing.expectEqual(2, Command.apply(.bksp, 26));
    try std.testing.expectEqual(0, Command.apply(.bksp, 2));
    try std.testing.expectEqual(0, Command.apply(.bksp, 0));
}

test "d5a" {
    try shared.expectTask(d5a, 4268, "[9] [*9] [/2] [1->9] [oct] [bksp]");
}

test "d5b" {
    try shared.expectTask(d5b, 35332647, "[9] [*9] [/2] [1->9] [oct] [bksp]");
}
