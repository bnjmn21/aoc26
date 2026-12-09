const std = @import("std");

pub const Ctx = *const struct {
    gpa: std.mem.Allocator,
    input: []const u8,
};

pub fn expectTask(task: fn (Ctx) anyerror!u64, expected: u64, input: []const u8) !void {
    try std.testing.expectEqual(expected, task(&.{ .gpa = std.testing.allocator, .input = input }));
}

pub fn expectTaskStr(task: fn (Ctx) anyerror![]u8, expected: []const u8, input: []const u8) !void {
    const result = try task(&.{ .gpa = std.testing.allocator, .input = input });
    defer std.testing.allocator.free(result);
    if (!std.mem.eql(u8, expected, result)) {
        std.debug.print("Expected: `{s}`, got: `{s}`\n", .{ expected, result });
        return error.TestUnexpectedResult;
    }
}

pub fn removeOwned(input: []const u8, gpa: std.mem.Allocator, remove: []const u8) ![]u8 {
    var output = try gpa.alloc(u8, input.len);
    var i: usize = 0;
    for (input) |c| {
        if (std.mem.findScalar(u8, remove, c) == null) {
            output[i] = c;
            i += 1;
        }
    }
    const new_output = try gpa.realloc(output, i);
    return new_output;
}

pub fn countIter(iter: anytype) usize {
    var count: usize = 0;
    while (iter.next()) |_| {
        count += 1;
    }
    return count;
}

pub inline fn expandSizeToContain(comptime T: type, default: T, array: *std.ArrayList(T), gpa: std.mem.Allocator, i: usize) !void {
    if (i >= array.items.len) {
        try array.appendNTimes(gpa, default, i - array.items.len + 1);
    }
}

pub const BitArray = struct {
    inner: []Backing,

    const Backing = u64;
    const backing_size = 64;
    const backing_size_log2 = 6;
    const backing_size_bitmask = 0b111111;
    const BackingSize = u6;

    pub fn init(gpa: std.mem.Allocator, size: usize) !BitArray {
        const bit_array: BitArray = .{ .inner = try gpa.alloc(Backing, (size >> backing_size_log2) + 1) };
        @memset(bit_array.inner, 0);
        return bit_array;
    }

    pub fn deinit(ba: *BitArray, gpa: std.mem.Allocator) void {
        gpa.free(ba.inner);
    }

    pub fn getBit(ba: *const BitArray, i: usize) bool {
        return (ba.inner[i >> backing_size_log2] >> @intCast(i & backing_size_bitmask)) & 1 == 1;
    }

    pub fn setBit(ba: *BitArray, i: usize, value: bool) void {
        const mask = @as(Backing, 1) << @intCast(i & backing_size_bitmask);
        if (value) {
            ba.inner[i >> backing_size_log2] |= mask;
        } else {
            ba.inner[i >> backing_size_log2] &= ~mask;
        }
    }

    pub fn getBit2d(ba: *const BitArray, width: usize, row: usize, col: usize) bool {
        std.debug.assert(col < width);
        return ba.getBit(col + (row * width));
    }

    pub fn setBit2d(ba: *BitArray, width: usize, row: usize, col: usize, value: bool) void {
        std.debug.assert(col < width);
        ba.setBit(col + (row * width), value);
    }

    pub fn findBitInRange(ba: *const BitArray, start: usize, end: usize) ?usize {
        const start_word = start >> backing_size_log2;
        const start_pos: BackingSize = @intCast(start & backing_size_bitmask);
        const end_word = end >> backing_size_log2;
        const end_pos: BackingSize = @intCast(end & backing_size_bitmask);
        if (start_word == end_word) {
            const len = end - start;
            const mask = (@as(Backing, 1) << @intCast(len)) - 1;
            const result: usize = @ctz((ba.inner[start_word] >> start_pos) & mask);
            if (result == backing_size) {
                return null;
            } else {
                return result + start;
            }
        }
        const start_result: usize = @ctz(ba.inner[start_word] >> start_pos);
        if (start_result != backing_size) {
            return start_result + start;
        }
        for ((start_word + 1)..end_word) |i| {
            const result = @ctz(ba.inner[i]);
            if (result != backing_size) {
                return result + (i * backing_size);
            }
        }
        const mask = (@as(Backing, 1) << end_pos) - 1;
        const end_result: usize = @ctz(ba.inner[end_word] & mask);
        if (end_result == backing_size) {
            return null;
        } else {
            return end_result + (backing_size * end_word);
        }
    }

    pub fn findBitInRow(ba: *const BitArray, width: usize, row: usize, start: usize) ?usize {
        const start1d = start + (width * row);
        const end1d = width * (row + 1);
        const result = findBitInRange(ba, start1d, end1d) orelse {
            return null;
        };
        return result - (width * row);
    }

    pub fn debugPrint2d(ba: *const BitArray, width: usize, gpa: std.mem.Allocator) void {
        const bits = ba.inner.len * backing_size;
        var result = gpa.alloc(u8, bits + (bits / width) + 1) catch |err| {
            std.debug.panic("error allocating result: {any}", .{err});
        };
        defer gpa.free(result);
        var pos: usize = 0;
        for (0..bits) |i| {
            if (ba.getBit(i)) {
                result[pos] = '#';
            } else {
                result[pos] = '.';
            }
            pos += 1;
            if (i % width == width - 1) {
                result[pos] = '\n';
                pos += 1;
            }
        }
        std.debug.print("{s}\n", .{result[0..pos]});
    }
};
