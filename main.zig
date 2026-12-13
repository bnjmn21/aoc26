const std = @import("std");
const shared = @import("src/shared.zig");
const Ctx = shared.Ctx;
const d1 = @import("src/d1.zig");
const d2 = @import("src/d2.zig");
const d3 = @import("src/d3.zig");
const d4 = @import("src/d4.zig");
const d5 = @import("src/d5.zig");
const d6 = @import("src/d6.zig");
const d7 = @import("src/d7.zig");
const d8 = @import("src/d8.zig");
const d9 = @import("src/d9.zig");

pub fn main(init: std.process.Init) !u8 {
    var args = try init.minimal.args.iterateAllocator(init.gpa);
    defer args.deinit();
    _ = args.next();
    const task = args.next() orelse {
        std.debug.print("Please specify a task such as `1a`.\n", .{});
        return 1;
    };
    const filename = args.next() orelse {
        std.debug.print("Please specify a filename as input.", .{});
        return 1;
    };
    const file = try std.Io.Dir.cwd().openFile(init.io, filename, .{ .mode = .read_only });
    defer file.close(init.io);
    var read_buf: [4096]u8 = undefined;
    var reader = file.reader(init.io, &read_buf);
    const input = try reader.interface.allocRemaining(init.gpa, .unlimited);
    defer init.gpa.free(input);

    const tasks = .{
        .@"1a" = d1.d1a,
        .@"1b" = d1.d1b,
        .@"2a" = d2.d2a,
        .@"2b" = d2.d2b,
        .@"3a" = d3.d3a,
        .@"3b" = d3.d3b,
        .@"4a" = d4.d4a,
        .@"4b" = d4.d4b,
        .@"5a" = d5.d5a,
        .@"5b" = d5.d5b,
        .@"6a" = d6.d6a,
        .@"6b" = d6.d6b,
        .@"7a" = d7.d7a,
        .@"7b" = d7.d7b,
        .@"8a" = d8.d8a,
        .@"8b" = d8.d8b,
        .@"9a" = d9.d9a,
        .@"9b" = d9.d9b,
    };
    return try run_task(
        &.{ .gpa = init.gpa, .input = input },
        task,
        tasks,
    );
}

fn run_task(ctx: Ctx, task: [:0]const u8, tasks: anytype) anyerror!u8 {
    const tasksInfo = @typeInfo(@TypeOf(tasks));
    const structInfo = tasksInfo.@"struct";
    inline for (0..structInfo.field_names.len) |i| {
        const name = structInfo.field_names[i];
        const Ty = structInfo.field_types[i];
        if (Ty != fn (ctx: Ctx) anyerror!u64 and Ty != @TypeOf(d6.d6b)) {
            @compileError(std.fmt.comptimePrint("Invalid type {any}", .{Ty}));
        }
        if (std.mem.eql(u8, task, name)) {
            const result = try @field(tasks, name)(ctx);
            if (Ty == fn (ctx: Ctx) anyerror!u64) {
                std.debug.print("{d}\n", .{result});
            } else if (Ty == @TypeOf(d6.d6b)) {
                std.debug.print("{s}\n", .{result});
                ctx.gpa.free(result);
            }
            return 0;
        }
    }
    std.debug.print("Task: `{s}` not found.\n", .{task});
    return 1;
}
