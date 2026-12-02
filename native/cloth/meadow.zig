const std = @import("std");
const b = @import("batch.zig");
const pi = std.math.pi;
const tau = std.math.tau;
const V3 = b.V3;
const V4 = b.V4;
pub fn real(x: usize) f64 {
    return @floatFromInt(x);
}
pub fn height(x: f64, z: f64) f64 {
    return @sin(x * 0.075) * @cos(z * 0.06) * 1.4 + @sin(z * 0.14 + x * 0.05) * 0.4;
}
pub fn color(a: [3]u8, c: [3]u8, mix: f64, shade: f64) V4 {
    var rgb: [3]f32 = undefined;
    inline for (0..3) |k| {
        const from = @as(f32, @floatFromInt(a[k])) / 255;
        const to = @as(f32, @floatFromInt(c[k])) / 255;
        rgb[k] = (from + (to - from) * @as(f32, @floatCast(mix))) * @as(f32, @floatCast(shade));
    }
    return .{ .x = rgb[0], .y = rgb[1], .z = rgb[2], .w = @floatCast(shade) };
}
pub fn normalSums(verts: []const V3, dest: []V3, indices: []const i32) void {
    @memset(dest, .{ .x = 0, .y = 0, .z = 0 });
    for (0..indices.len / 3) |face| {
        const i: usize = @intCast(indices[face * 3]);
        const j: usize = @intCast(indices[face * 3 + 1]);
        const k: usize = @intCast(indices[face * 3 + 2]);
        const a = b.vec(verts[i]);
        const n = b.unit(b.cross(b.vec(verts[k]) - a, b.vec(verts[j]) - a));
        for ([_]usize{ i, j, k }) |v| dest[v] = b.xyz(b.vec(dest[v]) + n);
    }
}

pub fn normals(verts: []const V3, dest: []V3, indices: []const i32) void {
    normalSums(verts, dest, indices);
    for (dest) |*n| n.* = b.xyz(b.unit(b.vec(n.*)));
}
export fn meadow_grid(args: [*]const b.Buffer, out: *b.Output) c_int {
    const mountain = args[0].integer() != 0;
    const cols: usize = if (mountain) 160 else 100;
    const rows: usize = if (mountain) 9 else 100;
    const count = (cols + 1) * (rows + 1);
    const verts = out.alloc(V3, 0, count) orelse return 0;
    const norms = out.alloc(V3, 1, count) orelse return 0;
    const colors = out.alloc(V4, 2, count) orelse return 0;
    const indices = out.alloc(i32, 3, cols * rows * 6) orelse return 0;
    for (0..rows + 1) |row| {
        for (0..cols + 1) |col| {
            const i = row * (cols + 1) + col;
            if (mountain) {
                const t = real(row) / 9;
                const angle = tau * real(col) / 160;
                const radius = 44 + 55 * t;
                const peak = 7 + @abs(@sin(angle * 3) * @cos(angle * 5)) * 13 + @sin(angle * 11) * 2;
                const y = std.math.pow(f64, @sin(pi * t), 1.2) * peak - 1.5;
                verts[i] = .{ .x = @floatCast(@sin(angle) * radius), .y = @floatCast(y), .z = @floatCast(@cos(angle) * radius) };
                colors[i] = color(.{ 90, 149, 134 }, .{ 138, 175, 178 }, @max(0, @min(1, y / 18)), 1);
            } else {
                const x = (real(col) - 50) * 1.4;
                const z = (real(row) - 50) * 1.4;
                verts[i] = .{ .x = @floatCast(x), .y = @floatCast(height(x, z)), .z = @floatCast(z) };
                colors[i] = groundColor(x, z);
            }
        }
    }
    gridIndices(indices, cols, rows, 0);
    normals(verts, norms, indices);
    return 1;
}

pub fn groundColor(x: f64, z: f64) V4 {
    const dist = (x + @sin(z * 0.08) * 4) / 2.3;
    return color(.{ 101, 152, 88 }, .{ 195, 182, 136 }, @exp(-dist * dist) * 0.72, 0.94 + @sin(x * 0.3 + z * 0.2) * 0.06);
}

pub fn gridIndices(indices: []i32, cols: usize, rows: usize, vertex_offset: usize) void {
    for (0..rows) |row| for (0..cols) |col| {
        const from = vertex_offset + row * (cols + 1) + col;
        const k = (row * cols + col) * 6;
        for ([_]usize{ 0, 1, cols + 1, 1, cols + 2, cols + 1 }, 0..) |off, n| indices[k + n] = @intCast(from + off);
    };
}

// Match Godot's randf mapping over the same PCG32 stream. Derive the stream
// increment from two engine states so the tile also works after reseeding.
fn unitRandom(rng: *std.Random.Pcg) f64 {
    var bytes: [4]u8 = undefined;
    rng.fill(&bytes);
    const exponent = std.mem.readInt(u32, &bytes, .little);
    if (exponent == 0) return 0;
    rng.fill(&bytes);
    const significand: f32 = @floatFromInt(std.mem.readInt(u32, &bytes, .little) | 0x80000001);
    const power: f32 = @bitCast((@as(u32, 95) - @clz(exponent)) << 23);
    return significand * power;
}

export fn grass_tile(args: [*]const b.Buffer, out: *b.Output) c_int {
    const col: f64 = @floatFromInt(args[0].integer());
    const row: f64 = @floatFromInt(args[1].integer());
    const state: u64 = @bitCast(args[2].integer());
    const next_state: u64 = @bitCast(args[3].integer());
    var generator = std.Random.Pcg{ .s = state, .i = next_state -% (state *% 6364136223846793005) };
    const rng = &generator;
    const buffer = out.alloc(f32, 0, 245 * 12) orelse return 0;
    var used: usize = 0;
    for (0..245) |_| {
        const x = (col + unitRandom(rng)) * 8;
        const z = (row + unitRandom(rng)) * 8;
        const patch = @sin(x * 0.63 + 0.9 * @sin(z * 0.34)) * @cos(z * 0.43);
        const cover = b.smooth(0.85, 2.35, @abs(x + @sin(z * 0.08) * 4) + 0.29 * patch);
        const px: f32 = @floatCast(x);
        const pz: f32 = @floatCast(z + 9);
        if (unitRandom(rng) > cover * (0.80 + patch * 0.18) or px * px + pz * pz < 12.9) continue;
        const sf = @as(f32, @floatCast(unitRandom(rng))) * (@as(f32, 1.34) - @as(f32, 0.72)) + 0.72;
        const s = @as(f64, sf) * (0.48 + (1.04 - 0.48) * cover) * (1 + patch * 0.14);
        const angle = @as(f32, @floatCast(unitRandom(rng))) * @as(f32, tau);
        const width: f32 = @floatCast(s * 1.15);
        const co = @cos(angle) * width;
        const si = @sin(angle) * width;
        buffer[used..][0..12].* = .{ co, 0, si, @floatCast(x), 0, @floatCast(s), 0, @floatCast(height(x, z) - 0.025), -si, 0, co, @floatCast(z) };
        used += 12;
    }
    b.Output.morph_trim(out, 0, used);
    const final_state = out.alloc(u8, 1, 8) orelse return 0;
    std.mem.writeInt(u64, final_state[0..8], rng.s, .little);
    return 1;
}
