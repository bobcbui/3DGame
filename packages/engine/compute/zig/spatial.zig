// One immutable grid per active scene. Triangles and queries use metres, Y up.
const width = 256;
const Triangle = [9]f32;
const Link = struct { triangle: u32, next: u32 };
var heads: [width * width]u32 = undefined;
var links: [1800000]Link = undefined;
var triangles: [360000]Triangle = undefined;
var scratch: [4096]Triangle = undefined;
var used: u32 = 0;
var count: u32 = 0;

var scale: f32 = 0.25;
var origin_x: f32 = 0;
var origin_z: f32 = 0;
// A navigation rebuild appends dynamic triangles after the static scenery.
// Links are prepend-only. Restoring the heads and cursors makes the previous
// dynamic tail unreachable without copying the vertex or link arrays.
var fixed_heads: [width * width]u32 = undefined;
var fixed_count: u32 = 0;
var fixed_used: u32 = 0;
var has_fixed = false;

export fn checkpoint() void {
    fixed_heads = heads;
    fixed_count = count;
    fixed_used = used;
    has_fixed = true;
}

export fn rewindGrid(x: f32, z: f32) bool {
    if (!has_fixed or origin_x != x or origin_z != z) return false;
    heads = fixed_heads;
    count = fixed_count;
    used = fixed_used;
    return true;
}

export fn focus(x: f32, z: f32) void {
    reset(1.5);
    origin_x = x;
    origin_z = z;
}

export fn reset(cell_size: f32) void {
    has_fixed = false;
    origin_x = 0;
    origin_z = 0;
    scale = 1.0 / @max(0.5, cell_size);
    @memset(&heads, 0);
    used = 0;
    count = 0;
}

export fn vein(seed: u32, x: f32, y: f32, z: f32) f32 {
    return @import("veins.zig").sample(seed, x, y, z);
}

export fn buffer() usize {
    return @intFromPtr(&scratch);
}

export fn loadPoints(n: u32) bool {
    const data: [*]f32 = @ptrCast(&scratch);
    return @import("interest.zig").upload(data[0 .. scratch.len * 9], n);
}

export fn interest(x: f32, z: f32, radius: f32) u32 {
    const data: [*]f32 = @ptrCast(&scratch);
    return @import("interest.zig").select(data[0 .. scratch.len * 9], x, z, radius);
}

fn cell(x: f32) u32 {
    return @intFromFloat(@max(0, @min(255, x * scale + 128)));
}

// A 50 cm apron around each triangle allows a single cell lookup per sample.
export fn insert(n: u32) bool {
    if (n > scratch.len) return false;
    for (scratch[0..n]) |v| {
        if (count == triangles.len) return false;
        const x0 = cell(@min(v[0], v[3], v[6]) - 0.5 - origin_x);
        const x1 = cell(@max(v[0], v[3], v[6]) + 0.5 - origin_x);
        const z0 = cell(@min(v[2], v[5], v[8]) - 0.5 - origin_z);
        const z1 = cell(@max(v[2], v[5], v[8]) + 0.5 - origin_z);
        if (used + (x1 - x0 + 1) * (z1 - z0 + 1) >= links.len) return false;
        triangles[count] = v;
        for (z0..z1 + 1) |z| {
            for (x0..x1 + 1) |x| {
                const i = z * width + x;
                used += 1;
                links[used] = .{ .triangle = count, .next = heads[i] };
                heads[i] = used;
            }
        }
        count += 1;
    }
    return true;
}

fn edge(x: f32, z: f32, radius: f32, a: []const f32, b: []const f32) bool {
    const dx = b[0] - a[0];
    const dz = b[2] - a[2];
    const u = @max(0, @min(1, ((x - a[0]) * dx + (z - a[2]) * dz) / @max(0.0000001, dx * dx + dz * dz)));
    const rx = x - a[0] - u * dx;
    const rz = z - a[2] - u * dz;
    return rx * rx + rz * rz < radius * radius;
}

// Returns highest support below step limit, or a sentinel for a wall.
export fn sample(x: f32, y: f32, z: f32, radius: f32, height: f32, floor: f32) f32 {
    var link = heads[cell(z - origin_z) * width + cell(x - origin_x)];
    var ground = floor;
    while (link != 0) {
        const t = &triangles[links[link].triangle];
        link = links[link].next;
        const lo = @min(t[1], t[4], t[7]);
        const hi = @max(t[1], t[4], t[7]);
        if (lo > y + height or hi < ground or
            x < @min(t[0], t[3], t[6]) - radius or x > @max(t[0], t[3], t[6]) + radius or
            z < @min(t[2], t[5], t[8]) - radius or z > @max(t[2], t[5], t[8]) + radius) continue;
        const ax = t[3] - t[0];
        const az = t[5] - t[2];
        const bx = t[6] - t[0];
        const bz = t[8] - t[2];
        const d = ax * bz - az * bx;
        if (@abs(d) > 0.000001) {
            const u = ((x - t[0]) * bz - (z - t[2]) * bx) / d;
            const v = ((z - t[2]) * ax - (x - t[0]) * az) / d;
            if (u >= -0.00001 and v >= -0.00001 and u + v <= 1.00001) {
                const hit = t[1] + u * (t[4] - t[1]) + v * (t[7] - t[1]);
                if (hit <= y + 0.36) ground = @max(ground, hit) else if (radius > 0 and hit < y + height) return -10000;
            }
        }
        if (hi <= y + 0.36 or radius == 0 or @abs(d) > 0.0001) continue;
        if (edge(x, z, radius, t[0..3], t[3..6]) or edge(x, z, radius, t[3..6], t[6..9]) or
            edge(x, z, radius, t[6..9], t[0..3])) return -10000;
    }
    return ground;
}

export fn portrait(length: u32, brow: bool) void {
    if (length < 20 or length > scratch.len * 9) return;
    const values: [*]f32 = @ptrCast(&scratch);
    @import("portrait.zig").transform(values[0..length], brow);
}

export fn size() u32 {
    return count;
}

// Long-distance route over the authored estate road graph. Local movement
// still uses the terrain grid and Rapier's character controller.
export fn roadPath(n: u32, x: f32, z: f32, tx: f32, tz: f32) u32 {
    const data: [*]f32 = @ptrCast(&scratch);
    return @import("roads.zig").path(data[0 .. scratch.len * 9], n, x, z, tx, tz);
}

export fn waypoint(x: f32, y: f32, z: f32, tx: f32, tz: f32, floor: f32) bool {
    return @import("navigation.zig").route(sample, x, y, z, tx, tz, floor, &scratch[0]);
}

export fn terrain(width_cells: u32, step: f32, seed: u32) bool {
    if (width_cells < 2 or width_cells > 192 or step <= 0) return false;
    const values: [*]f32 = @ptrCast(&scratch);
    @import("terrain.zig").generate(values[0 .. scratch.len * 9], width_cells, step, seed);
    return true;
}
export fn elevation(x: f32, z: f32, seed: u32) f32 {
    return @import("terrain.zig").height(x, z, seed);
}
const atlas = @import("atlas.zig");
export fn loadAtlas(n: u32) usize {
    return atlas.load(n);
}
export fn surveyPatch(x: f32, z: f32, cols: u32, rows: u32, step: f32, offset: u32) bool {
    return atlas.register(x, z, cols, rows, step, offset);
}
export fn survey(x: f32, z: f32, n: u32, step: f32) bool {
    const values: [*]f32 = @ptrCast(&scratch);
    return atlas.generate(values[0 .. scratch.len * 9], x, z, n, step);
}

// Project a three-segment box cage onto the zero set of a rounded-box
// distance field. Positions and their analytical normals use two SoA spans.
export fn roundedBox(count_vertices: u32, width_m: f32, height_m: f32, depth_m: f32, radius: f32) bool {
    if (count_vertices == 0 or count_vertices > scratch.len * 9 / 6 or radius <= 0 or radius * 2 >= @min(width_m, height_m, depth_m)) return false;
    const half = [3]f32{ width_m * 0.5, height_m * 0.5, depth_m * 0.5 };
    const values: [*]f32 = @ptrCast(&scratch);
    for (0..count_vertices) |v| {
        const offset = 3 * v;
        var core: [3]f32 = undefined;
        var outside: [3]f32 = undefined;
        var sum: f32 = 0;
        for (0..3) |k| {
            const x = values[offset + k];
            const sign: f32 = if (x < 0) -1 else 1;
            core[k] = sign * (half[k] - radius);
            const delta = if (@abs(x) > half[k] * 0.8) sign * radius else 0;
            outside[k] = delta;
            sum += delta * delta;
        }
        if (sum == 0) return false;
        const inv = 1 / @sqrt(sum);
        for (0..3) |k| {
            const normal = outside[k] * inv;
            values[offset + k] = core[k] + normal * radius;
            values[3 * count_vertices + offset + k] = normal;
        }
    }
    return true;
}
