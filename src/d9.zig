const std = @import("std");
const shared = @import("shared.zig");

pub fn d9a(ctx: shared.Ctx) anyerror!u64 {}

const Trace = enum {
    none, // .
    ns, // |
    ew, // -
    es, // F
    ws, // 7
    ne, // L
    nw, // J
};
