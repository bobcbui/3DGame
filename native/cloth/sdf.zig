// Bounded SDF sampling and marching tetrahedra for scenery and character parts.
// Inputs contain distance-field recipes, never triangle or imported model data.
const std = @import("std");
const b = @import("batch.zig");
const V = @Vector(3, f32);
const P2 = extern struct { x: f32, y: f32 };
const corners = [8][3]usize{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 }, .{ 0, 1, 0 }, .{ 0, 0, 1 }, .{ 1, 0, 1 }, .{ 1, 1, 1 }, .{ 0, 1, 1 } };
const tets = [6][4]usize{ .{ 0, 5, 1, 6 }, .{ 0, 1, 2, 6 }, .{ 0, 2, 3, 6 }, .{ 0, 3, 7, 6 }, .{ 0, 7, 4, 6 }, .{ 0, 4, 5, 6 } };
fn clamp(x: f32, a: f32, c: f32) f32 {
    return @max(a, @min(c, x));
}
fn mix(a: f32, c: f32, t: f32) f32 {
    return a + (c - a) * t;
}
fn len(v: V) f32 {
    return @sqrt(b.dot(v, v));
}
fn read(p: []const f32) V {
    return .{ p[0], p[1], p[2] };
}
fn transformed(p: []const f32, point: V) V {
    return .{ b.dot(read(p), point) + p[3], b.dot(read(p[4..]), point) + p[7], b.dot(read(p[8..]), point) + p[11] };
}
fn ellipsoid(q: V, r: V) f32 {
    const k0 = len(q / r);
    const k1 = len(q / (r * r));
    return if (k0 < 0.0001) -@reduce(.Min, r) else k0 * (k0 - 1) / @max(k1, 0.0001);
}
const Sweep = struct { d: f32, uv: P2 };
fn sweep(p: []const f32, q: V) Sweep {
    const count: usize = @intFromFloat(p[0]);
    var best: Sweep = .{ .d = 1e6, .uv = .{ .x = 0, .y = 0 } };
    for (0..count - 1) |i| {
        const a = p[1 + i * 11 ..][0..11];
        const c = p[1 + (i + 1) * 11 ..][0..11];
        const ab = read(c) - read(a);
        const t = clamp(b.dot(q - read(a), ab) / @max(b.dot(ab, ab), 1e-10), 0, 1);
        const center = read(a) + b.scaled(ab, t);
        const width = b.unit(read(a[3..]) + b.scaled(read(c[3..]) - read(a[3..]), t));
        const depth = b.unit(read(a[6..]) + b.scaled(read(c[6..]) - read(a[6..]), t));
        const tangent = b.unit(ab);
        const rx = @max(mix(a[9], c[9], t), 0.0001);
        const rz = @max(mix(a[10], c[10], t), 0.0001);
        const delta = q - center;
        const x = b.dot(delta, width);
        const y = b.dot(delta, depth);
        const z = b.dot(delta, tangent);
        const d = ellipsoid(.{ x, y, z }, .{ rx, rz, @min(rx, rz) });
        if (d < best.d) best = .{
            .d = d,
            .uv = .{ .x = clamp(x / rx, -1, 1), .y = (@as(f32, @floatFromInt(i)) + t) / @as(f32, @floatFromInt(count - 1)) },
        };
    }
    return best;
}
const Field = struct {
    nodes: []const i32,
    params: []const f32,
    fn valid(f: Field, node: usize, depth: usize) bool {
        if (depth > 32 or node >= f.nodes.len / 3) return false;
        const n = f.nodes[node * 3 ..][0..3];
        if (n[0] < 0 or n[0] > 14 or n[1] < 0 or n[2] <= node or n[2] > f.nodes.len / 3) return false;
        const offset: usize = @intCast(n[1]);
        if (offset + 12 >= f.params.len) return false;
        const p = f.params[offset + 12 ..];
        var need: usize = switch (n[0]) {
            0 => 1,
            1 => 3,
            2 => 8,
            3 => 4,
            4 => 2,
            5 => 4,
            6 => 2,
            11 => 1,
            12 => 2,
            13 => 4,
            14 => 3,
            else => 1,
        };
        if (p.len < need) return false;
        if (n[0] == 14) {
            for (p[0..2]) |dim| if (dim < 2 or dim > 131072 or @floor(dim) != dim) return false;
            const width: usize = @intFromFloat(p[0]);
            const rows: usize = @intFromFloat(p[1]);
            if (p[2] < 0.00001 or width * rows > p.len - 3) return false;
        }
        if (n[0] == 13 and (p[0] <= 0 or p[1] <= 0 or p[2] <= 0 or p[3] <= 0 or p[3] > 1.5)) return false;
        if (n[0] == 6 or n[0] == 11) {
            const limit: f32 = if (n[0] == 6) 128 else 256;
            if (p[0] < 2 or p[0] > limit or @floor(p[0]) != p[0]) return false;
            const count: usize = @intFromFloat(p[0]);
            need = if (n[0] == 6) 2 + count * 4 else 1 + count * 11;
            if (p.len < need) return false;
            if (n[0] == 6) {
                for (0..count) |i| {
                    const s = p[2 + i * 4 ..];
                    if (s[1] <= 0 or s[2] <= 0 or (i > 0 and s[0] <= p[2 + (i - 1) * 4])) return false;
                }
            } else {
                for (0..count) |i| {
                    if (p[1 + i * 11 + 9] <= 0 or p[1 + i * 11 + 10] <= 0) return false;
                }
            }
        }
        if (n[0] >= 7 and n[0] <= 10) {
            var child = node + 1;
            if (child >= @as(usize, @intCast(n[2]))) return false;
            while (child < @as(usize, @intCast(n[2]))) {
                if (!f.valid(child, depth + 1)) return false;
                child = @intCast(f.nodes[child * 3 + 2]);
            }
            return child == n[2];
        }
        return n[2] == node + 1;
    }
    fn distance(f: Field, node: usize, point: V) f32 {
        const n = f.nodes[node * 3 ..][0..3];
        const p = f.params[@intCast(n[1])..];
        const q = transformed(p, point);
        const s = p[12..];
        switch (n[0]) {
            0 => return len(q) - s[0], // sphere
            1 => return ellipsoid(q, read(s)),
            2 => { // tapered capsule
                const a = read(s);
                const ab = read(s[3..]) - a;
                const t = clamp(b.dot(q - a, ab) / @max(b.dot(ab, ab), 0.000001), 0, 1);
                return len(q - a - b.scaled(ab, t)) - mix(s[6], s[7], t);
            },
            3 => { // rounded box
                const d = @abs(q) - b.scaled(read(s), 0.5) + @as(V, @splat(s[3]));
                return len(@max(d, @as(V, @splat(0)))) + @min(@reduce(.Max, d), 0) - s[3];
            },
            4 => return @sqrt(std.math.pow(f32, @sqrt(q[0] * q[0] + q[2] * q[2]) - s[0], 2) + q[1] * q[1]) - s[1],
            5 => return b.dot(q, read(s)) - s[3],
            6 => { // smooth authored loft sections
                const count: usize = @intFromFloat(s[0]);
                const sections = s[2..];
                var section: [4]f32 = sections[0..4].*;
                if (q[1] >= sections[(count - 1) * 4]) section = sections[(count - 1) * 4 ..][0..4].* else if (q[1] > sections[0]) {
                    for (0..count - 1) |i| {
                        const a = sections[i * 4 ..][0..4];
                        const c = sections[(i + 1) * 4 ..][0..4];
                        if (q[1] > c[0]) continue;
                        const prev = sections[(i -| 1) * 4 ..][0..4];
                        const next = sections[@min(count - 1, i + 2) * 4 ..][0..4];
                        const span = c[0] - a[0];
                        const t = (q[1] - a[0]) / span;
                        const t2 = t * t;
                        const t3 = t2 * t;
                        for (1..4) |j| {
                            const slope = (c[j] - a[j]) / span;
                            var m0 = (c[j] - prev[j]) / (c[0] - prev[0]);
                            var m1 = (next[j] - a[j]) / (next[0] - a[0]);
                            if (@abs(slope) < 0.000001) {
                                m0 = 0;
                                m1 = 0;
                            } else {
                                const sign: f32 = if (slope < 0) -1 else 1;
                                m0 = sign * clamp(m0 * sign, 0, 3 * @abs(slope));
                                m1 = sign * clamp(m1 * sign, 0, 3 * @abs(slope));
                                if (i > 0 and (a[j] - prev[j]) * slope <= 0) m0 = 0;
                                if (i + 2 < count and (next[j] - c[j]) * slope <= 0) m1 = 0;
                            }
                            section[j] = (2 * t3 - 3 * t2 + 1) * a[j] + (t3 - 2 * t2 + t) * m0 * span + (-2 * t3 + 3 * t2) * c[j] + (t3 - t2) * m1 * span;
                        }
                        break;
                    }
                }
                const rx = @max(section[1], 0.001);
                const rz = @max(section[2], 0.001);
                const radial = @sqrt(std.math.pow(f32, q[0] / rx, 2) + std.math.pow(f32, (q[2] - section[3]) / rz, 2)) - 1;
                const cap = @max(sections[0] - q[1], q[1] - sections[(count - 1) * 4]);
                var fold: f32 = 0;
                if (s[1] != 0) fold = s[1] * @sin(q[1] * 65 + @abs(q[0]) * 35) * @exp(-std.math.pow(f32, (q[1] - 1.05) / 0.08, 2)) * @as(f32, @floatCast(b.smooth(0.02, 0.12, @abs(q[0]))));
                return @max(radial * @min(rx, rz) - fold, cap);
            },
            7, 8, 9, 10 => { // union, smooth union, subtraction, intersection
                var child = node + 1;
                var result = f.distance(child, q);
                child = @intCast(f.nodes[child * 3 + 2]);
                while (child < @as(usize, @intCast(n[2]))) {
                    const d = f.distance(child, q);
                    result = switch (n[0]) {
                        7 => @min(result, d),
                        8 => blk: {
                            const k = @max(s[0], 0.000001);
                            const h = clamp(0.5 + 0.5 * (d - result) / k, 0, 1);
                            break :blk mix(d, result, h) - k * h * (1 - h);
                        },
                        9 => @max(result, -d),
                        else => @max(result, d),
                    };
                    child = @intCast(f.nodes[child * 3 + 2]);
                }
                return result;
            },
            11 => return sweep(s, q).d,
            12 => {
                const d0 = @sqrt(q[0] * q[0] + q[2] * q[2]) - s[0];
                const d1 = @abs(q[1]) - s[1];
                return @min(@max(d0, d1), 0) + @sqrt(std.math.pow(f32, @max(d0, 0), 2) + std.math.pow(f32, @max(d1, 0), 2));
            },
            13 => {
                const section = @max(0, 1 - std.math.pow(f32, q[0] / @max(s[0], 0.0005), 2));
                const upper = s[1] * std.math.pow(f32, section, 0.72);
                const lower = -s[1] * s[3] * std.math.pow(f32, section, 0.60);
                const half_height = @max((upper - lower) * 0.5, 0.0005);
                const center = (upper + lower) * 0.5;
                const radial = @sqrt(std.math.pow(f32, (q[1] - center) / half_height, 2) + std.math.pow(f32, q[2] / @max(s[2], 0.0005), 2)) - 1;
                return @max(radial * @min(half_height, s[2]), @abs(q[0]) - s[0]);
            },
            14 => { // Same diagonal as the collision triangles in terrain_field.gd.
                const width: usize = @intFromFloat(s[0]);
                const rows: usize = @intFromFloat(s[1]);
                const x = clamp(q[0] / s[2], 0, s[0] - 1);
                const z = clamp(q[2] / s[2], 0, s[1] - 1);
                const col = @min(@as(usize, @intFromFloat(x)), width - 2);
                const row = @min(@as(usize, @intFromFloat(z)), rows - 2);
                const u = x - @as(f32, @floatFromInt(col));
                const v = z - @as(f32, @floatFromInt(row));
                const h = s[3 + row * width + col ..];
                const ground = if (u + v <= 1)
                    h[0] * (1 - u - v) + h[1] * u + h[width] * v
                else
                    h[width + 1] * (u + v - 1) + h[1] * (1 - v) + h[width] * (1 - u);
                return q[1] - ground;
            },
            else => return 1e6,
        }
    }
};
const Grid = struct {
    nx: usize,
    ny: usize,
    nz: usize,
    origin: V,
    step: V,
    values: []f32,
    fn idx(g: Grid, x: usize, y: usize, z: usize) usize {
        return (z * g.ny + y) * g.nx + x;
    }
    fn pos(g: Grid, x: usize, y: usize, z: usize) V {
        return g.origin + g.step * V{ @floatFromInt(x), @floatFromInt(y), @floatFromInt(z) };
    }
    fn normal(g: Grid, x: usize, y: usize, z: usize) V {
        const xm = x -| 1;
        const xp = @min(x + 1, g.nx - 1);
        const ym = y -| 1;
        const yp = @min(y + 1, g.ny - 1);
        const zm = z -| 1;
        const zp = @min(z + 1, g.nz - 1);
        return b.unit(.{ (g.values[g.idx(xp, y, z)] - g.values[g.idx(xm, y, z)]) / (@as(f32, @floatFromInt(xp - xm)) * g.step[0]), (g.values[g.idx(x, yp, z)] - g.values[g.idx(x, ym, z)]) / (@as(f32, @floatFromInt(yp - ym)) * g.step[1]), (g.values[g.idx(x, y, zp)] - g.values[g.idx(x, y, zm)]) / (@as(f32, @floatFromInt(zp - zm)) * g.step[2]) });
    }
};
const Edge = struct { p: V, n: V, uv: P2 };
fn edge(a: usize, c: usize, ps: [8]V, ns: [8]V, vs: [8]f32, coords: [8]P2) Edge {
    const t = clamp(vs[a] / (vs[a] - vs[c]), 0, 1);
    return .{
        .p = ps[a] + b.scaled(ps[c] - ps[a], t),
        .n = b.unit(ns[a] + b.scaled(ns[c] - ns[a], t)),
        .uv = .{ .x = mix(coords[a].x, coords[c].x, t), .y = mix(coords[a].y, coords[c].y, t) },
    };
}
const Tri = struct { edges: [3]Edge };
fn cell(ps: [8]V, ns: [8]V, vs: [8]f32, coords: [8]P2, tris: *[12]Tri) usize {
    var used: usize = 0;
    for (tets) |tet| {
        var inside: [4]usize = undefined;
        var outside: [4]usize = undefined;
        var ni: usize = 0;
        var no: usize = 0;
        for (tet) |i| {
            if (vs[i] < 0) {
                inside[ni] = i;
                ni += 1;
            } else {
                outside[no] = i;
                no += 1;
            }
        }
        if (ni == 0 or no == 0) continue;
        if (ni == 1 or no == 1) {
            const one = if (ni == 1) inside[0] else outside[0];
            const other = if (ni == 1) outside else inside;
            tris[used] = .{ .edges = .{ edge(one, other[0], ps, ns, vs, coords), edge(one, other[1], ps, ns, vs, coords), edge(one, other[2], ps, ns, vs, coords) } };
            used += 1;
        } else {
            const ac = edge(inside[0], outside[0], ps, ns, vs, coords);
            const ad = edge(inside[0], outside[1], ps, ns, vs, coords);
            const bc = edge(inside[1], outside[0], ps, ns, vs, coords);
            const bd = edge(inside[1], outside[1], ps, ns, vs, coords);
            tris[used] = .{ .edges = .{ ac, ad, bd } };
            tris[used + 1] = .{ .edges = .{ ac, bd, bc } };
            used += 2;
        }
    }
    return used;
}
export fn sdf_surface(args: [*]const b.Buffer, out: *b.Output) c_int {
    const nodes = args[0].view(i32);
    const params = args[1].view(f32);
    const space = args[2].view(f32);
    if (nodes.len < 3 or nodes.len % 3 != 0 or nodes.len > 3072 or space.len != 7 or params.len > 131072) return 0;
    for (space) |p| if (!std.math.isFinite(p)) return 0;
    for (params) |p| if (!std.math.isFinite(p)) return 0;
    if (space[6] < 0.0005 or space[3] <= 0 or space[4] <= 0 or space[5] <= 0) return 0;
    const field: Field = .{ .nodes = nodes, .params = params };
    if (nodes[2] != nodes.len / 3 or !field.valid(0, 0)) return 0;
    const nx: usize = @intFromFloat(@max(2, @ceil(space[3] / space[6]) + 1));
    const ny: usize = @intFromFloat(@max(2, @ceil(space[4] / space[6]) + 1));
    const nz: usize = @intFromFloat(@max(2, @ceil(space[5] / space[6]) + 1));
    if (nx > 512 or ny > 512 or nz > 512 or nx * ny * nz > 8_000_000) return 0;
    const allocator = std.heap.page_allocator;
    const values = allocator.alloc(f32, nx * ny * nz) catch return 0;
    defer allocator.free(values);
    const sweep_node: ?usize = if (nodes[0] == 11) 0 else if (nodes[0] == 10 and nodes.len >= 6 and nodes[3] == 11) 1 else null;
    const coords = allocator.alloc(P2, if (sweep_node != null) values.len else 0) catch return 0;
    defer allocator.free(coords);
    const g: Grid = .{ .nx = nx, .ny = ny, .nz = nz, .origin = read(space), .step = read(space[3..]) / V{ @floatFromInt(nx - 1), @floatFromInt(ny - 1), @floatFromInt(nz - 1) }, .values = values };
    for (0..nz) |z| for (0..ny) |y| for (0..nx) |x| {
        const index = g.idx(x, y, z);
        if (sweep_node) |sn| {
            const root = params[@intCast(nodes[1])..];
            const q = transformed(root, g.pos(x, y, z));
            const p = params[@intCast(nodes[sn * 3 + 1])..];
            const sample = sweep(p[12..], if (sn == 0) q else transformed(p, q));
            var d = sample.d;
            if (sn != 0) {
                var child: usize = @intCast(nodes[sn * 3 + 2]);
                while (child < nodes.len / 3) {
                    d = @max(d, field.distance(child, q));
                    child = @intCast(nodes[child * 3 + 2]);
                }
            }
            values[index] = d;
            coords[index] = sample.uv;
        } else values[index] = field.distance(0, g.pos(x, y, z));
    };
    // Count before allocating Godot-owned outputs. No arbitrary over-allocation.
    var count: usize = 0;
    for (0..nz - 1) |z| for (0..ny - 1) |y| for (0..nx - 1) |x| {
        for (tets) |tet| {
            var inside: usize = 0;
            for (tet) |c| {
                const o = corners[c];
                inside += @intFromBool(values[g.idx(x + o[0], y + o[1], z + o[2])] < 0);
            }
            count += if (inside == 1 or inside == 3) @as(usize, 3) else if (inside == 2) @as(usize, 6) else 0;
        }
    };
    if (count > 6_000_000) return 0;
    const verts = out.alloc(b.V3, 0, count) orelse return 0;
    const norms = out.alloc(b.V3, 1, count) orelse return 0;
    const uvs = out.alloc(P2, 2, count) orelse return 0;
    var used: usize = 0;
    for (0..nz - 1) |z| for (0..ny - 1) |y| for (0..nx - 1) |x| {
        var vs: [8]f32 = undefined;
        var ps: [8]V = undefined;
        var ns: [8]V = undefined;
        var cs: [8]P2 = @splat(.{ .x = 0, .y = 0 });
        var low: f32 = 1e6;
        var high: f32 = -1e6;
        for (corners, 0..) |o, i| {
            vs[i] = values[g.idx(x + o[0], y + o[1], z + o[2])];
            low = @min(low, vs[i]);
            high = @max(high, vs[i]);
        }
        if (low >= 0 or high < 0) continue;
        for (corners, 0..) |o, i| {
            ps[i] = g.pos(x + o[0], y + o[1], z + o[2]);
            ns[i] = g.normal(x + o[0], y + o[1], z + o[2]);
            if (coords.len != 0) cs[i] = coords[g.idx(x + o[0], y + o[1], z + o[2])];
        }
        var tris: [12]Tri = undefined;
        const n = cell(ps, ns, vs, cs, &tris);
        for (tris[0..n]) |source| {
            var tri = source;
            const face = b.cross(tri.edges[1].p - tri.edges[0].p, tri.edges[2].p - tri.edges[0].p);
            if (b.dot(face, face) < 1e-16) continue;
            if (b.dot(face, tri.edges[0].n + tri.edges[1].n + tri.edges[2].n) > 0) std.mem.swap(Edge, &tri.edges[1], &tri.edges[2]);
            for (tri.edges) |e| {
                verts[used] = b.xyz(e.p);
                norms[used] = b.xyz(e.n);
                uvs[used] = e.uv;
                used += 1;
            }
        }
    };
    b.Output.morph_trim(out, 0, used);
    b.Output.morph_trim(out, 1, used);
    b.Output.morph_trim(out, 2, used);
    return 1;
}
