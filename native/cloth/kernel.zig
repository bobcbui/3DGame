// Packed Godot buffers stay owned by the caller for the duration of one call.
// A posed mesh contains vertices, followed by (min, max) for each triangle.
const Vec = @Vector(3, f32);
const XYZ = extern struct {
    x: f32,
    y: f32,
    z: f32,
    fn vec(p: XYZ) Vec {
        return .{ p.x, p.y, p.z };
    }
    fn from(v: Vec) XYZ {
        return .{ .x = v[0], .y = v[1], .z = v[2] };
    }
};
const Influence = extern struct { x: f32, y: f32, z: f32, weight: f32 };
const Buffer = @import("batch.zig").Buffer;
comptime {
    _ = @import("avatar.zig");
    _ = @import("heightfield.zig");
    _ = @import("meadow.zig");
    _ = @import("island.zig");
    _ = @import("glyph.zig");
    _ = @import("portrait.zig");
    _ = @import("sdf.zig");
    _ = @import("gaussian.zig");
}
fn scale(v: Vec, s: f32) Vec {
    return v * @as(Vec, @splat(s));
}
fn dot(a: Vec, b: Vec) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
fn cross(a: Vec, b: Vec) Vec {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
fn valid(i: i32, length: usize) bool {
    return i >= 0 and @as(usize, @intCast(i)) < length;
}

// Offsets into the influence list are shared by consecutive vertices. Each
// joint transform is four XYZs: basis columns and translation in pelvis space.
export fn cloth_pose(input: [*]const Buffer, output: [*]XYZ) usize {
    const starts = input[0].view(i32);
    const joints = input[1].view(i32);
    const influences = input[2].view(Influence);
    const palette = input[3].view(XYZ);
    const indices = input[4].view(i32);
    if (starts.len == 0 or joints.len != influences.len or indices.len % 3 != 0) return 0;
    const vertex_count = starts.len - 1;
    for (0..vertex_count) |i| {
        const begin = starts[i];
        const end = starts[i + 1];
        if (begin < 0 or end < begin or @as(usize, @intCast(end)) > joints.len) return 0;
        var p: Vec = @splat(0);
        for (@intCast(begin)..@intCast(end)) |n| {
            if (!valid(joints[n], palette.len / 4)) return 0;
            const j = @as(usize, @intCast(joints[n])) * 4;
            const v = influences[n];
            const transformed = scale(palette[j].vec(), v.x) + scale(palette[j + 1].vec(), v.y) +
                scale(palette[j + 2].vec(), v.z) + palette[j + 3].vec();
            p += scale(transformed, v.weight);
        }
        output[i] = XYZ.from(p);
    }
    for (0..indices.len / 3) |f| {
        const ids = indices[3 * f ..][0..3];
        for (ids) |i| if (!valid(i, vertex_count)) return 0;
        const a = output[@intCast(ids[0])].vec();
        const b = output[@intCast(ids[1])].vec();
        const c = output[@intCast(ids[2])].vec();
        output[vertex_count + 2 * f] = XYZ.from(@min(a, @min(b, c)));
        output[vertex_count + 2 * f + 1] = XYZ.from(@max(a, @max(b, c)));
    }
    return vertex_count + 2 * (indices.len / 3);
}

const ProbeBounds = struct {
    low: Vec,
    high: Vec,

    fn init(probes: []const XYZ) ProbeBounds {
        var low = probes[0].vec();
        var high = low;
        for (probes[1..]) |p| {
            low = @min(low, p.vec());
            high = @max(high, p.vec());
        }
        return .{ .low = low - Vec{ 0.05, 0.05, 0.06 }, .high = high + Vec{ 0.05, 0.12, 0.06 } };
    }

    fn overlaps(bounds: ProbeBounds, a: XYZ, b: XYZ, side: i64) bool {
        const low = bounds.low;
        const high = bounds.high;
        return !(b.y < low[1] or a.y > high[1] or b.z < low[2] or a.z > high[2] or
            (side > 0 and b.x < low[0]) or (side < 0 and a.x > high[0]));
    }
};

export fn cloth_nearby(input: [*]const Buffer, output: [*]i32) usize {
    const mesh = input[0].view(XYZ);
    const owners = input[1].view(i32);
    const order = input[2].view(i32);
    const probes = input[3].view(XYZ);
    const side = input[4].view(i64)[0];
    if (probes.len == 0 or mesh.len < 2 * owners.len) return 0;
    const boxes = mesh[mesh.len - 2 * owners.len ..];
    const bounds = ProbeBounds.init(probes);
    var count: usize = 0;
    for (order) |face| {
        if (!valid(face, owners.len)) return 0;
        const f: usize = @intCast(face);
        if (owners[f] == side) continue;
        const a = boxes[2 * f];
        const b = boxes[2 * f + 1];
        if (!bounds.overlaps(a, b, side)) continue;
        output[count] = face;
        count += 1;
    }
    return count;
}

const Triangle = struct {
    a: Vec,
    b: Vec,
    c: Vec,
    ab: Vec,
    ac: Vec,
    area: Vec,
    normal: Vec,
    area2: f32,
    fn get(mesh: []const XYZ, ids: []const i32, vertex_count: usize) ?Triangle {
        for (ids) |i| if (!valid(i, vertex_count)) return null;
        const a = mesh[@intCast(ids[0])].vec();
        const b = mesh[@intCast(ids[1])].vec();
        const c = mesh[@intCast(ids[2])].vec();
        const ab = b - a;
        const ac = c - a;
        const area = cross(ab, ac);
        const area2 = dot(area, area);
        if (area2 < 1e-12) return null;
        return .{ .a = a, .b = b, .c = c, .ab = ab, .ac = ac, .area = area, .normal = area / @as(Vec, @splat(@sqrt(area2))), .area2 = area2 };
    }
    fn inside(t: Triangle, p: Vec) bool {
        const ap = p - t.a;
        const u = dot(cross(ap, t.ac), t.area);
        const v = dot(cross(t.ab, ap), t.area);
        return u >= 0 and v >= 0 and @as(f64, u) + v <= t.area2;
    }
    fn closest(t: Triangle, p: Vec, distance: f32) Vec {
        const projected = p - scale(t.normal, distance);
        if (t.inside(projected)) return projected;
        var best = onSegment(p, t.a, t.b);
        for ([_]Vec{ onSegment(p, t.b, t.c), onSegment(p, t.c, t.a) }) |point| {
            if (dot(p - point, p - point) < dot(p - best, p - best)) best = point;
        }
        return best;
    }
};
fn onSegment(p: Vec, a: Vec, b: Vec) Vec {
    const ab = b - a;
    const len2 = dot(ab, ab);
    if (len2 <= 0) return a;
    return a + scale(ab, @min(1, @max(0, dot(p - a, ab) / len2)));
}

export fn cloth_contact(input: [*]const Buffer, result: [*]f64) usize {
    return contact(input, result, false);
}

// Query the ordered triangles directly when the caller won't reuse the candidate list.
export fn cloth_contact_nearby(input: [*]const Buffer, result: [*]f64) usize {
    return contact(input, result, true);
}

fn contact(input: [*]const Buffer, result: [*]f64, comptime filter_nearby: bool) usize {
    const mesh = input[0].view(XYZ);
    const indices = input[1].view(i32);
    const owners = input[2].view(i32);
    const probes = input[3].view(XYZ);
    const radii = input[4].view(f32);
    const owner_side = input[5].view(i64)[0];
    const side: f64 = @floatFromInt(owner_side);
    const faces = input[6].view(i32);
    const gains = input[7].view(f32);
    @memset(result[0..6], 0);
    result[2] = -1;
    if (probes.len == 0 or indices.len != owners.len * 3 or mesh.len < owners.len * 2 or radii.len != probes.len or
        (gains.len != 0 and gains.len != probes.len)) return 6;
    const vertex_count = mesh.len - owners.len * 2;
    const bounds = if (filter_nearby) ProbeBounds.init(probes) else {};
    for (faces) |face| {
        if (!valid(face, owners.len)) continue;
        const f: usize = @intCast(face);
        const lo = mesh[vertex_count + 2 * f];
        const hi = mesh[vertex_count + 2 * f + 1];
        if (filter_nearby and (owners[f] == owner_side or !bounds.overlaps(lo, hi, owner_side))) continue;
        var triangle: ?Triangle = null;
        for (probes, radii, 0..) |probe, radius, i| {
            const r: f64 = radius;
            if (probe.y + r < lo.y or probe.y - r > hi.y or probe.z + r < lo.z or probe.z - r > hi.z) continue;
            if (triangle == null) {
                var t = Triangle.get(mesh, indices[3 * f ..][0..3], vertex_count) orelse break;
                if (t.normal[0] * side < 0) t.normal = -t.normal;
                triangle = t;
            }
            const t = triangle.?;
            const p = probe.vec();
            var depth: f64 = 0;
            var at = p;
            if (owners[f] == 0 and @abs(t.normal[0]) > 0.04) {
                const x: f64 = t.a[0] - (@as(f64, t.normal[1]) * (@as(f64, p[1]) - t.a[1]) + @as(f64, t.normal[2]) * (@as(f64, p[2]) - t.a[2])) / t.normal[0];
                const inside = side * (x - p[0]);
                at[0] = @floatCast(x);
                if (inside > 0 and t.inside(at)) depth = inside + r;
            }
            if (depth == 0) {
                if (probe.x + r < lo.x or probe.x - r > hi.x) continue;
                const dist = dot(t.normal, p - t.a);
                if (@abs(dist) >= r) continue;
                at = t.closest(p, dist);
                const d = p - at;
                if (dot(d, d) >= r * r) continue;
                depth = @sqrt(@max(0, r * r - @as(f64, d[1]) * d[1] - @as(f64, d[2]) * d[2])) - side * d[0];
            }
            if (gains.len != 0) depth *= gains[i];
            if (depth > result[0]) {
                // The GDScript reduction stores each winning depth in a Vector2.
                result[0] = @as(f32, @floatCast(depth));
                result[1] = @max(0, t.normal[1]);
                result[2] = @floatFromInt(face);
                inline for (0..3) |k| result[3 + k] = at[k];
            }
        }
    }
    return 6;
}

export fn cloth_cuff(input: [*]const Buffer, result: *XYZ) void {
    const mesh = input[0].view(XYZ);
    const indices = input[1].view(i32);
    const faces = input[2].view(i32);
    const probes = input[3].view(XYZ);
    const radii = input[4].view(f32);
    result.* = XYZ.from(@splat(0));
    const face_count = indices.len / 3;
    if (probes.len < 2 or probes.len != radii.len or mesh.len < 2 * face_count) return;
    const vertex_count = mesh.len - 2 * face_count;
    var deepest: f64 = 0;
    for (faces) |face| {
        if (!valid(face, face_count)) continue;
        const f: usize = @intCast(face);
        const lo = mesh[vertex_count + 2 * f].vec();
        const hi = mesh[vertex_count + 2 * f + 1].vec();
        var triangle: ?Triangle = null;
        for (probes[1..], radii[1..]) |probe, r| {
            const p = probe.vec();
            const delta = p - @min(hi, @max(lo, p));
            if (dot(delta, delta) >= @as(f64, r) * r) continue;
            if (triangle == null) triangle = Triangle.get(mesh, indices[3 * f ..][0..3], vertex_count) orelse break;
            const t = triangle.?;
            const away = t.closest(p, dot(t.normal, p - t.a)) - p;
            const distance = @sqrt(dot(away, away));
            const depth = @as(f64, r) - distance;
            if (depth > deepest) {
                deepest = depth;
                const direction = if (distance > 0.00001) away / @as(Vec, @splat(distance)) else t.normal;
                result.* = XYZ.from(scale(direction, @floatCast(depth)));
            }
        }
    }
}
