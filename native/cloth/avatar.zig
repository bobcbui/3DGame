const std = @import("std");
const b = @import("batch.zig");
const V3 = b.V3;
const V4 = b.V4;
const V = @Vector(3, f32);
fn sq(x: f64) f64 {
    return x * x;
}
fn fourth(x: f64) f64 {
    return sq(sq(x));
}
// Settings are resolved once per build, including the rig-specific face landmarks.
export fn morph_vertices(args: [*]const b.Buffer, out: *b.Output) c_int {
    const source = args[0].view(V3);
    const s = args[1].view(f64);
    const flags = args[2].integer();
    const facial_surface = flags & 4 != 0;
    if (s.len < 22 or s.len > 24) return 0;
    // Older callers supply only the combined depth in s[12].
    const nose_base = if (s.len >= 23) s[22] else s[12];
    const span = if (s.len == 24 and facial_surface) s[23] else 0;
    const dest = out.alloc(V3, 0, source.len) orelse return 0;
    for (source, dest) |original, *v| {
        var p = original;
        if (flags & 1 != 0) {
            p.x = @floatCast(p.x * s[0]);
            const anchor = s[3] + 0.07;
            if (p.y < anchor) p.y = @floatCast(anchor + (@as(f64, p.y) - anchor) * s[1]);
        }
        // Keep the contour continuous below the head bone's blend envelope.
        if ((facial_surface or p.y >= s[2] - 0.03) and @abs(p.x) <= 0.25) {
            const face = b.smooth(s[2] - 0.03, s[2] + 0.05, p.y);
            const ex = @as(f64, @abs(p.x)) - s[4];
            const ey = @as(f64, p.y) - s[3];
            // Match the smooth transition between mirrored eye offsets in MorphAvatar.
            const eye = @exp(-fourth(ex / 0.048) - fourth(ey / 0.036)) * b.smooth(0.001, 0.013, @abs(p.x));
            const side: f64 = if (p.x < 0) -1 else if (p.x > 0) 1 else 0;
            // Keep the inner corner clear of the nasal bridge. The same
            // profile runs on all lid poses, the lash cards and the iris.
            const width = span * b.smooth(0.014, 0.034, @abs(p.x));
            p.x = @floatCast(p.x + side * (ex * (s[6] + width) + s[7]) * eye);
            p.y = @floatCast(p.y + (ey * s[6] + s[8] + ex * s[9]) * eye);
            if (flags & 2 != 0) p.y = @floatCast(p.y + s[10]);
            const nose_y = s[5] + (s[3] - s[5]) * 0.55;
            const nose = @exp(-sq(@as(f64, p.x) / 0.020) - sq((@as(f64, p.y) - nose_y) / 0.024));
            const nose_mask = b.smooth(0.001, 0.019, @as(f64, original.y) - s[5]);
            p.y = @floatCast(p.y + s[11] * nose_mask * nose);
            p.z = @floatCast(p.z - (nose_base + (s[12] - nose_base) * nose_mask) * nose);
            const lip_mask = 1.0 - b.smooth(0.003, 0.021, @as(f64, original.y) - s[5]);
            const mouth = @exp(-fourth(@as(f64, p.x) / 0.034) - fourth((@as(f64, p.y) - s[5]) / 0.020)) * lip_mask;
            p.x = @floatCast(p.x * (1 + s[13] * mouth));
            p.y = @floatCast(p.y + @abs(p.x) * s[14] * mouth);
            if (facial_surface and original.z < -0.032) {
                const front = b.smooth(0.032, 0.072, -original.z);
                const cheek = @exp(-sq((@as(f64, @abs(original.x)) - 0.061) / 0.032) - sq((@as(f64, original.y) - s[5] - 0.019) / 0.029));
                const fullness = s[19] * cheek * front;
                p.x = @floatCast(p.x + side * fullness);
                p.z = @floatCast(p.z - 0.63 * fullness);
                const base_y = s[5] + (s[3] - s[5]) * 0.40;
                const wings = @exp(-sq(@as(f64, original.x) / 0.026) - sq((@as(f64, original.y) - base_y) / 0.014));
                p.x = @floatCast(p.x + original.x * s[20] * wings * nose_mask * front);
                const lip = s[21] * mouth * front;
                p.y = @floatCast(p.y + (@as(f64, original.y) - s[5]) * lip);
                p.z = @floatCast(p.z - 0.006 * lip);
            }
            const lower = 1 - b.smooth(s[5], s[3] - 0.02, p.y);
            p.x = @floatCast(p.x * (1 + s[15] * lower));
            p.y = @floatCast(p.y - s[16] * lower);
            p.x = @floatCast(p.x * (1 + s[17] * face));
            p.y = @floatCast(p.y + (@as(f64, p.y) - s[3]) * s[18] * face);
        }
        v.* = p;
    }
    return 1;
}

export fn taper_locks(args: [*]const b.Buffer, out: *b.Output) c_int {
    const source = args[0].view(V3);
    const uv = args[1].view(extern struct { x: f32, y: f32 });
    if (source.len != uv.len) return 0;
    const dest = out.alloc(V3, 0, source.len) orelse return 0;
    @memcpy(dest, source);
    var tip: V = @splat(0);
    var upper: V = @splat(0);
    var nt: f32 = 0;
    var nu: f32 = 0;
    for (source, uv) |p, t| {
        if (@as(f64, t.y) >= 0.98) {
            tip += b.vec(p);
            nt += 1;
        } else if (@as(f64, t.y) >= 0.68 and @as(f64, t.y) <= 0.89) {
            upper += b.vec(p);
            nu += 1;
        }
    }
    if (nt == 0 or nu == 0) return 1;
    tip /= @as(V, @splat(nt));
    const dir = b.unit(tip - upper / @as(V, @splat(nu)));
    var radius: f32 = 0;
    for (source, uv) |p, t| {
        if (@as(f64, t.y) >= 0.98) {
            const diff = b.vec(p) - tip;
            const lat = diff - b.scaled(dir, b.dot(diff, dir));
            radius = @max(radius, @sqrt(b.dot(lat, lat)));
        }
    }
    if (radius < 0.001) return 1;
    for (source, uv, dest) |p, t, *v| {
        const weight = b.smooth(0.84, 1, t.y);
        if (weight == 0) continue;
        const diff = b.vec(p) - tip;
        const lat = diff - b.scaled(dir, b.dot(diff, dir));
        const edge = @min(1, @as(f64, @sqrt(b.dot(lat, lat))) / radius);
        const curve = @min(@as(f64, radius), 0.009) * (0.14 - 0.70 * edge * edge);
        v.* = b.xyz(b.vec(p) + b.scaled(b.scaled(dir, @floatCast(curve)) - b.scaled(lat, 0.21), @floatCast(weight)));
    }
    return 1;
}

// Keep the first appearance of each cell and then the original face order within it.
export fn cloth_groups(args: [*]const b.Buffer, out: *b.Output) c_int {
    const cells = args[0].view(i32);
    if (cells.len % 5 != 0 or cells.len / 5 > std.math.maxInt(i32)) return 0;
    const count = cells.len / 5;
    const owners = out.alloc(i32, 0, count) orelse return 0;
    const order = out.alloc(i32, 1, count) orelse return 0;
    const allocator = std.heap.page_allocator;
    var groups = std.AutoArrayHashMapUnmanaged([4]i32, usize).empty;
    defer groups.deinit(allocator);
    const ids = allocator.alloc(usize, count) catch return 0;
    defer allocator.free(ids);
    var cuffs: [2]usize = .{ 0, 0 };
    for (0..count) |i| {
        const cell = cells[5 * i ..][0..5];
        const group = groups.getOrPut(allocator, cell[0..4].*) catch return 0;
        if (!group.found_existing) group.value_ptr.* = 0;
        group.value_ptr.* += 1;
        ids[i] = group.index;
        owners[i] = cell[3];
        if (cell[4] != 0) cuffs[@intFromBool(cell[3] > 0)] += 1;
    }
    const left = out.alloc(i32, 2, cuffs[0]) orelse return 0;
    const right = out.alloc(i32, 3, cuffs[1]) orelse return 0;
    const cuff_lists = [2][]i32{ left, right };
    cuffs = .{ 0, 0 };
    var offset: usize = 0;
    for (groups.values()) |*cursor| {
        const length = cursor.*;
        cursor.* = offset;
        offset += length;
    }
    for (ids, 0..) |id, face| {
        const cursor = &groups.values()[id];
        order[cursor.*] = @intCast(face);
        cursor.* += 1;
        if (cells[5 * face + 4] != 0) {
            const side: usize = @intFromBool(owners[face] > 0);
            cuff_lists[side][cuffs[side]] = @intCast(face);
            cuffs[side] += 1;
        }
    }
    return 1;
}

// Globally offset indices let separate garment surfaces share one pose buffer.
export fn bind_cloth(args: [*]const b.Buffer, out: *b.Output) c_int {
    const verts = args[0].view(V3);
    const indices = args[1].view(i32);
    const binds = args[2].view(i32);
    const weights = args[3].view(f32);
    const meta = args[4].view(i32);
    const palette = args[5].view(V3);
    const base = args[6].integer();
    const first = args[7].integer();
    const corners = if (indices.len == 0) verts.len else indices.len;
    if (verts.len == 0 or binds.len != weights.len or binds.len % verts.len != 0 or meta.len % 3 != 0 or palette.len != meta.len / 3 * 4 or corners % 3 != 0 or base < 0 or first < 0 or base + @as(i64, @intCast(verts.len)) > 0x7fffffff or first + @as(i64, @intCast(binds.len)) > 0x7fffffff) return 0;
    const starts = out.alloc(i32, 0, verts.len) orelse return 0;
    const joints = out.alloc(i32, 1, binds.len) orelse return 0;
    const offsets = out.alloc(V4, 2, binds.len) orelse return 0;
    const faces = out.alloc(i32, 3, corners) orelse return 0;
    const info = out.alloc(i32, 4, corners / 3 * 5) orelse return 0;
    const bind_count = meta.len / 3;
    const active = out.alloc(i32, 5, bind_count) orelse return 0;
    const seen = std.heap.page_allocator.alloc(bool, bind_count) catch return 0;
    defer std.heap.page_allocator.free(seen);
    @memset(seen, false);
    var active_count: usize = 0;
    const stride = binds.len / verts.len;
    var used: usize = 0;
    for (verts, 0..) |p, i| {
        starts[i] = @intCast(first + @as(i64, @intCast(used)));
        for (0..stride) |k| {
            const slot = i * stride + k;
            const bind = binds[slot];
            if (bind < 0 or @as(usize, @intCast(bind)) >= meta.len / 3) return 0;
            const j: usize = @intCast(bind);
            const weight = weights[slot];
            if (weight <= 0 or meta[3 * j] < 0) continue;
            if (!seen[j]) {
                seen[j] = true;
                active[active_count] = meta[3 * j];
                active_count += 1;
            }
            const pos = b.scaled(b.vec(palette[4 * j]), p.x) + b.scaled(b.vec(palette[4 * j + 1]), p.y) + b.scaled(b.vec(palette[4 * j + 2]), p.z) + b.vec(palette[4 * j + 3]);
            joints[used] = meta[3 * j];
            offsets[used] = .{ .x = pos[0], .y = pos[1], .z = pos[2], .w = weight };
            used += 1;
        }
    }
    b.Output.morph_trim(out, 1, used);
    b.Output.morph_trim(out, 2, used);
    b.Output.morph_trim(out, 5, active_count);
    for (0..corners / 3) |f| {
        var center: V = @splat(0);
        var sleeve: f64 = 0;
        var cuff: f64 = 0;
        for (0..3) |k| {
            const corner = f * 3 + k;
            const v = if (indices.len == 0) @as(i32, @intCast(corner)) else indices[corner];
            if (v < 0 or @as(usize, @intCast(v)) >= verts.len) return 0;
            const vi: usize = @intCast(v);
            faces[corner] = @intCast(base + v);
            center += b.vec(verts[vi]);
            var sw: f32 = 0;
            var cw: f32 = 0;
            for (0..stride) |n| {
                const slot = vi * stride + n;
                const j: usize = @intCast(binds[slot]);
                const weight = weights[slot];
                if (weight <= 0 or meta[3 * j] < 0) continue;
                sw += weight * @as(f32, @floatFromInt(meta[3 * j + 1]));
                cw += weight * @as(f32, @floatFromInt(meta[3 * j + 2]));
            }
            sleeve += sw;
            cuff += cw;
        }
        const cell = @floor(center / @as(V, @splat(0.42)));
        const ix = f * 5;
        inline for (0..3) |k| info[ix + k] = @intFromFloat(cell[k]);
        info[ix + 3] = if (sleeve / 3.0 > 0.35) 1 else if (sleeve / 3.0 < -0.35) -1 else 0;
        info[ix + 4] = @intFromBool(cuff > 0.55 and info[ix + 3] != 0);
    }
    return 1;
}
