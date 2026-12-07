const std = @import("std");
const shared = @import("shared.zig");

pub fn d3a(ctx: shared.Ctx) anyerror!u64 {
    var bits, const width, const rows = try buildBitArray(ctx);
    defer bits.deinit(ctx.gpa);
    var total: usize = 0;
    for (0..rows) |row| {
        var last_pos: usize = 0;
        while (bits.findBitInRow(width, row, last_pos)) |pos| {
            var last_pos2: usize = pos + 1;
            while (bits.findBitInRow(width, row, last_pos2)) |pos2| {
                const side_len = pos2 - pos;
                if (row + side_len >= rows) {
                    break;
                }
                if (bits.getBit2d(width, row + side_len, pos) and bits.getBit2d(width, row + side_len, pos2)) {
                    total += 1;
                }
                last_pos2 = pos2 + 1;
            }
            last_pos = pos + 1;
        }
    }
    return total;
}

pub fn d3b(ctx: shared.Ctx) anyerror!u64 {
    var bits, const width, const rows = try buildBitArray(ctx);
    defer bits.deinit(ctx.gpa);
    var total: usize = 0;
    for (0..rows) |row| {
        var last_pos: usize = 0;
        while (bits.findBitInRow(width, row, last_pos)) |pos| {
            forBitD3b(&bits, &total, width, rows, row, pos);
            last_pos = pos + 1;
        }
    }
    return total;
}

fn forBitD3b(bits: *shared.BitArray, total: *usize, width: usize, rows: usize, row: usize, pos: usize) void {
    if (row + 1 == rows or pos + 1 == width) {
        return;
    }
    const max_row = @min(pos + row + 1, rows - 1);
    const min_start_pos = pos + 1;
    for (row..max_row) |row2| {
        const max_start_pos = @min(rows + pos - row2, width);
        var last_pos2 = min_start_pos;
        while (bits.findBitInRow(width, row2, last_pos2)) |pos2| {
            if (pos2 >= max_start_pos) {
                break;
            }
            const a = pos2 - pos;
            const b = row2 - row;
            if (bits.getBit2d(width, row2 + a, pos2 - b) and bits.getBit2d(width, row + a, pos - b)) {
                total.* += 1;
            }
            last_pos2 = pos2 + 1;
        }
    }
}

//bb#ab
//....b
//#...#
//....a
//..#.a

//b#aab
//....#
//....a
//#...a
//...#a

//.......   O: ok
//...#...   2: also ok
//......O   X: not ok
//.2...2X
//.XO....
//...2.O.
//    X

//bbbb#ab
//......b
//#.....b
//......b
//......#
//......a
//..#...a

// conditions:
// row2 - row <= pos
//       row2 <= pos + row
//       row2 <  pos + row + 1
//
// row2 + (pos2 - pos) < rows
//   row2 + pos2 - pos < rows
//                pos2 < rows + pos - row2

fn buildBitArray(ctx: shared.Ctx) !struct { shared.BitArray, usize, usize } {
    var bits = try shared.BitArray.init(ctx.gpa, ctx.input.len);
    var lines = std.mem.tokenizeScalar(u8, ctx.input, '\n');
    var width: usize = 0;
    var row: usize = 0;
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, "\r");
        if (width == 0) {
            width = line.len;
        } else if (width != line.len) {
            return error.LinesHaveDifferingLength;
        }
        var last_pos: usize = 0;
        while (std.mem.findScalarPos(u8, line, last_pos, '#')) |pos| {
            bits.setBit2d(width, row, pos, true);
            last_pos = pos + 1;
        }
        row += 1;
    }
    return .{ bits, width, row };
}

test "d3a" {
    try shared.expectTask(d3a, 1,
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
    );
    try shared.expectTask(d3a, 1,
        \\.#..#
        \\.....
        \\.....
        \\.#..#
        \\.....
    );
    try shared.expectTask(d3a, 1,
        \\.....
        \\.....
        \\.##..
        \\.##..
        \\.....
    );
    try shared.expectTask(d3a, 1,
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    );
    try shared.expectTask(d3a, 2,
        \\#..#
        \\.##.
        \\.##.
        \\#..#
    );
    try shared.expectTask(d3a, 2,
        \\#...#
        \\.....
        \\..#.#
        \\.....
        \\#.#.#
    );
    try shared.expectTask(d3a, 2,
        \\#...#..
        \\.......
        \\..#...#
        \\.......
        \\#...#..
        \\.......
        \\..#...#
    );
    try shared.expectTask(d3a, 2,
        \\.##..
        \\.##.#
        \\.....
        \\#.##.
        \\..##.
    );
    try shared.expectTask(d3a, 5,
        \\#.#.#
        \\.....
        \\#.#.#
        \\.....
        \\#.#.#
    );
    try shared.expectTask(d3a, 30,
        \\#####
        \\#####
        \\#####
        \\#####
        \\#####
    );
}

test "d3b" {
    try shared.expectTask(d3b, 1,
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
    );
    try shared.expectTask(d3b, 1,
        \\.#...
        \\....#
        \\.....
        \\#....
        \\...#.
    );
    try shared.expectTask(d3b, 1,
        \\..#..
        \\.....
        \\#...#
        \\.....
        \\..#..
    );
    try shared.expectTask(d3b, 1,
        \\....#..
        \\.......
        \\#......
        \\.......
        \\......#
        \\.......
        \\..#....
    );
    try shared.expectTask(d3b, 6,
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
    );
    try shared.expectTask(d3b, 6,
        \\..#....
        \\....#..
        \\.#....#
        \\...#...
        \\#....#.
        \\..#....
        \\....#..
    );
    try shared.expectTask(d3b, 5,
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    );
    try shared.expectTask(d3b, 5,
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    );
    try shared.expectTask(d3b, 196,
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
    );
}
