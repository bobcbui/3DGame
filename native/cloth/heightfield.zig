const std = @import("std");
const b = @import("batch.zig");

/// Cut one indexed, Y-up tile from a row-major elevation survey. Shared border
/// normals look one sample past the tile, including on the final partial tile.
export fn heightfield_tile(args: [*]const b.Buffer, out: *b.Output) c_int {
    const h = args[0].view(f32);
    const rect = args[1].view(i32);
    const space = args[2].view(f32);
    if (rect.len != 6 or space.len != 4 or !(space[2] > 0)) return 0;
    for (rect) |v| if (v < 0) return 0;
    const width: usize = @intCast(rect[0]);
    const height: usize = @intCast(rect[1]);
    const x0: usize = @intCast(rect[2]);
    const z0: usize = @intCast(rect[3]);
    const nx: usize = @intCast(rect[4]);
    const nz: usize = @intCast(rect[5]);
    if (width < 2 or height < 2 or width * height != h.len or nx == 0 or nz == 0 or
        nx > 255 or nz > 255 or x0 + nx >= width or z0 + nz >= height) return 0;
    const stride = nx + 1;
    const verts = out.alloc(b.V3, 0, stride * (nz + 1)) orelse return 0;
    const norms = out.alloc(b.V3, 1, verts.len) orelse return 0;
    const indices = out.alloc(i32, 2, nx * nz * 6) orelse return 0;
    var used: usize = 0;
    for (0..nz + 1) |row| for (0..stride) |col| {
        const x = x0 + col;
        const z = z0 + row;
        const s = z * width + x;
        const i = row * stride + col;
        const west = x -| 1;
        const east = @min(x + 1, width - 1);
        const north = z -| 1;
        const south = @min(z + 1, height - 1);
        verts[i] = .{ .x = space[0] + @as(f32, @floatFromInt(x)) * space[2], .y = h[s], .z = space[1] + @as(f32, @floatFromInt(z)) * space[2] };
        norms[i] = b.xyz(b.unit(.{ (h[z * width + west] - h[z * width + east]) / (@as(f32, @floatFromInt(east - west)) * space[2]), 1, (h[north * width + x] - h[south * width + x]) / (@as(f32, @floatFromInt(south - north)) * space[2]) }));
        if (row == nz or col == nx) continue;
        if (@max(h[s], h[s + 1], h[s + width], h[s + width + 1]) <= space[3]) continue;
        for ([_]usize{ i, i + 1, i + stride, i + 1, i + stride + 1, i + stride }) |index| {
            indices[used] = @intCast(index);
            used += 1;
        }
    };
    b.Output.morph_trim(out, 2, used);
    return 1;
}
