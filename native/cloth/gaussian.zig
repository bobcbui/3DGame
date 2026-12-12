// MultiMesh records are three affine rows plus RGBA. Keep equal-depth
// splats in file order with four stable radix passes over the f32 depths.
const std = @import("std");
const b = @import("batch.zig");
const Entry = struct { key: u32, index: u32 };
const stride = 16;

export fn gaussian_sort(args: [*]const b.Buffer, out: *b.Output) c_int {
    const records = args[0].view(f32);
    const axis = args[1].view(f32);
    if (axis.len != 3 or records.len == 0 or records.len % stride != 0) return 0;
    const count = records.len / stride;
    if (count > 65536) return 0;
    const allocator = std.heap.page_allocator;
    const storage = allocator.alloc(Entry, 2 * count) catch return 0;
    defer allocator.free(storage);
    var items = storage[0..count];
    var temp = storage[count..];
    for (items, 0..) |*entry, i| {
        const p = records[i * stride ..][0..stride];
        const depth = p[3] * axis[0] + p[7] * axis[1] + p[11] * axis[2];
        if (!std.math.isFinite(depth)) return 0;
        const bits: u32 = @bitCast(depth);
        const key = if (bits >> 31 == 0) bits ^ 0x80000000 else ~bits;
        entry.* = .{ .key = key, .index = @intCast(i) };
    }
    inline for (.{ 0, 8, 16, 24 }) |shift| {
        var offsets: [256]usize = @splat(0);
        for (items) |entry| offsets[(entry.key >> shift) & 255] += 1;
        var start: usize = 0;
        for (&offsets) |*offset| {
            const n = offset.*;
            offset.* = start;
            start += n;
        }
        for (items) |entry| {
            const slot = &offsets[(entry.key >> shift) & 255];
            temp[slot.*] = entry;
            slot.* += 1;
        }
        std.mem.swap([]Entry, &items, &temp);
    }
    const buffer = out.alloc(f32, 0, records.len) orelse return 0;
    for (items, 0..) |entry, i| {
        @memcpy(buffer[i * stride ..][0..stride], records[entry.index * stride ..][0..stride]);
    }
    return 1;
}
