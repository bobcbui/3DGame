const std = @import("std");
const b = @import("batch.zig");
const meadow = @import("meadow.zig");
const V2 = extern struct { x: f32, y: f32 };
const V3 = b.V3;
const V4 = b.V4;
const real = meadow.real;

const River = struct {
    center: f64 = 0,
    width: f64 = 0,
    basin: f64 = 0,
    crossing: f64 = 0,
};

const Island = struct {
    sea_y: f64,
    coast_radius: f64,
    lake_x: f64,
    lake_z: f64,
    lake_width: f64,
    lake_depth: f64,
    basin_z: f64,
    west: []const V2,
    east: []const V2,
    crossings: []const f64,

    fn river(island: Island, x: f64) River {
        const basin_left = island.west[island.west.len - 1].x;
        const basin_right = island.east[0].x;
        const basin = 4.24 * b.smooth(basin_left, -27, x) * (1 - b.smooth(-8, basin_right, x));
        const center = if (x >= basin_left and x <= basin_right)
            island.basin_z + 0.56 * @sin((x + 15) * 0.56)
        else
            riverCenter(x, if (x < basin_left) island.west else island.east);
        if (x < island.west[0].x or x > island.east[island.east.len - 1].x) return .{ .center = center };
        var crossing: f64 = std.math.inf(f64);
        for (island.crossings) |at| crossing = @min(crossing, @abs(x - at));
        return .{
            .center = center,
            .width = @max(2.85 + 0.24 * @sin(x * 0.23), basin),
            .basin = basin,
            .crossing = b.smooth(1.3, 3, crossing),
        };
    }

    fn coast(island: Island, x: f64, z: f64) f64 {
        const xx = x * x * x;
        const zz = z * z * z;
        const angle = std.math.atan2(z, x);
        const radius = island.coast_radius + @sin(angle * 3 + 0.16) * 2.90 +
            @cos(angle * 6 - 0.52) * 2.30 + @sin(angle * 11) * 0.68;
        return std.math.pow(f64, xx * xx + zz * zz, 1.0 / 6.0) - radius;
    }

    fn lakeDistance(island: Island, x: f64, z: f64) f64 {
        const lx = (x - island.lake_x) / island.lake_width;
        const lz = (z - island.lake_z) / island.lake_depth;
        const lake_sq = lx * lx + lz * lz;
        // The widest possible lake rim is smaller than this circle.
        if (lake_sq > 2.12) return std.math.inf(f64);
        const angle = std.math.atan2(lz, lx);
        return @sqrt(lake_sq) / (1 + @sin(angle * 3) * 0.077 + @cos(angle * 5) * 0.044);
    }

    fn height(island: Island, x: f64, z: f64, coast_distance: f64, waterway: River) f64 {
        const original = meadow.height(x, z);
        var y = original;
        if (waterway.width > 0) {
            const distance = @abs(z - waterway.center);
            const bank = waterway.width + 0.25;
            if (distance < bank + 1.9) {
                const depth = mix(1.53, 2.82, b.smooth(2.95, 4.24, waterway.basin));
                const channel = depth * b.smooth(bank, waterway.width * 0.23, distance);
                const rise = mix(b.smooth(bank - 0.6, bank + 0.70, distance), b.smooth(bank, bank + 1.9, distance), waterway.crossing);
                y = @min(y, mix(island.sea_y - channel, original, rise));
            }
        }
        const distance = island.lakeDistance(x, z);
        if (distance < 1.29) {
            const depth = 3.28 * b.smooth(0.86, 0.18, distance);
            y = @min(y, mix(island.sea_y - depth, original, b.smooth(0.86, 1.29, distance)));
        }
        if (coast_distance > -5) {
            y = @min(y, mix(original, island.sea_y - 4.65, b.smooth(-5, 8.5, coast_distance)));
        }
        return y;
    }
};

fn readIsland(shape: []const f64, west: []const V2, east: []const V2, crossings: []const f64) ?Island {
    if (shape.len < 7 or west.len < 2 or east.len < 2 or shape[4] <= 0 or shape[5] <= 0) return null;
    return .{
        .sea_y = shape[0],
        .coast_radius = shape[1],
        .lake_x = shape[2],
        .lake_z = shape[3],
        .lake_width = shape[4],
        .lake_depth = shape[5],
        .basin_z = shape[6],
        .west = west,
        .east = east,
        .crossings = crossings,
    };
}

fn mix(a: f64, c: f64, t: f64) f64 {
    return a + (c - a) * t;
}

fn riverCenter(x: f64, bends: []const V2) f64 {
    for (bends[0 .. bends.len - 1], bends[1..]) |a, c| {
        if (x <= c.x) return mix(a.y, c.y, @max(0, @min(1, (x - a.x) / (@as(f64, c.x) - a.x))));
    }
    return bends[bends.len - 1].y;
}

fn vertex(x: f64, y: f64, z: f64) V3 {
    return .{ .x = @floatCast(x), .y = @floatCast(y), .z = @floatCast(z) };
}

// Match Journey.carve_height and retain its triangle diagonal for collision.
export fn island_grid(args: [*]const b.Buffer, out: *b.Output) c_int {
    const half_arg = args[0].integer();
    const shape = args[1].view(f64);
    const west = args[2].view(V2);
    const east = args[3].view(V2);
    const crossings = args[4].view(f64);
    if (half_arg < 1 or half_arg > 256 or shape.len != 9 or shape[7] <= 0) return 0;
    const island = readIsland(shape, west, east, crossings) orelse return 0;
    const half: usize = @intCast(half_arg);
    const span = half * 2;
    const stride = span + 1;
    const step = shape[7];
    const horizon = shape[8];
    const water = horizon > 0;
    const edge = real(half) * step;
    if (water and horizon <= edge) return 0;
    const grid_count = stride * stride;
    const count = grid_count + @as(usize, if (water) 16 else 0);
    const index_count = span * span * 6 + @as(usize, if (water) 24 else 0);
    const points = out.alloc(V3, 0, count) orelse return 0;
    const normals = out.alloc(V3, 1, count) orelse return 0;
    const colors = out.alloc(V4, 2, count) orelse return 0;
    const indices = out.alloc(i32, 3, index_count) orelse return 0;
    for (0..stride) |column| {
        const x = (real(column) - real(half)) * step;
        const waterway = island.river(x);
        for (0..stride) |row| {
            const z = (real(row) - real(half)) * step;
            const coast_distance = island.coast(x, z);
            const bed = island.height(x, z, coast_distance, waterway);
            const i = row * stride + column;
            if (water) {
                points[i] = vertex(x, island.sea_y, z);
                colors[i] = .{
                    .x = @floatCast(@max(0, @min(1, (island.sea_y - bed) / 2.7))),
                    .y = @floatCast(b.smooth(-3, 5, coast_distance)),
                    .z = 0,
                    .w = 1,
                };
            } else {
                points[i] = vertex(x, bed, z);
                colors[i] = meadow.groundColor(x, z);
            }
        }
    }
    const grid_indices = span * span * 6;
    meadow.gridIndices(indices[0..grid_indices], span, span, 0);
    if (water) {
        const bands = [_][4]f64{
            .{ -horizon, -horizon, horizon, -edge },
            .{ -horizon, edge, horizon, horizon },
            .{ -horizon, -edge, -edge, edge },
            .{ edge, -edge, horizon, edge },
        };
        for (bands, 0..) |rect, i| {
            const p = grid_count + i * 4;
            points[p..][0..4].* = .{
                vertex(rect[0], island.sea_y, rect[1]), vertex(rect[2], island.sea_y, rect[1]),
                vertex(rect[0], island.sea_y, rect[3]), vertex(rect[2], island.sea_y, rect[3]),
            };
            @memset(colors[p..][0..4], .{ .x = 1, .y = 1, .z = 0, .w = 1 });
            meadow.gridIndices(indices[grid_indices + i * 6 ..][0..6], 1, 1, p);
        }
        @memset(normals, .{ .x = 0, .y = 1, .z = 0 });
    } else {
        meadow.normals(points, normals, indices);
        if (args[5].integer() != 0) {
            const faces = out.alloc(V3, 4, indices.len) orelse return 0;
            for (faces, indices) |*face, index| face.* = points[@intCast(index)];
        }
    }
    return 1;
}

export fn island_grass(args: [*]const b.Buffer, out: *b.Output) c_int {
    const buffer = args[0].view(f32);
    if (buffer.len % 12 != 0 or buffer.len > 245 * 12) return 0;
    const zones = args[1].integer();
    const island = readIsland(args[2].view(f64), args[3].view(V2), args[4].view(V2), &.{}) orelse return 0;
    const bridges = args[5].view(V4);
    const clearings = args[6].view(V4);
    const kept = out.alloc(f32, 0, buffer.len) orelse return 0;
    var count: usize = 0;
    instances: for (0..buffer.len / 12) |i| {
        const body = buffer[i * 12 ..][0..12];
        const x = body[3];
        const z = body[11];
        if ((zones & 2) != 0 and island.lakeDistance(x, z) < 1.29) continue;
        if ((zones & 4) != 0 and island.coast(x, z) > -3.9) continue;
        if ((zones & 1) != 0) {
            const river = island.river(x);
            if (@abs(z - river.center) < river.width + 0.5) continue;
            for (bridges) |bridge| {
                if (@abs(x - bridge.x) <= bridge.w and z >= bridge.y and z <= bridge.z) continue :instances;
            }
        }
        for (clearings) |clearing| {
            const dx = x - clearing.x;
            const dz = z - clearing.y;
            if (dx * dx + dz * dz < clearing.z) continue :instances;
        }
        kept[count..][0..12].* = body.*;
        count += 12;
    }
    b.Output.morph_trim(out, 0, count);
    return 1;
}

export fn offshore_mesh(args: [*]const b.Buffer, out: *b.Output) c_int {
    const islands = args[0].view(V4);
    const level = args[1].view(f64);
    if (islands.len == 0 or islands.len > 128 or level.len != 1) return 0;
    const rings = 9;
    const sectors = 48;
    const sector_verts = sectors + 1;
    const per_island = (rings + 1) * sector_verts;
    const faces_per_island = rings * sectors * 6;
    const points = out.alloc(V3, 0, islands.len * per_island) orelse return 0;
    const normals = out.alloc(V3, 1, points.len) orelse return 0;
    const colors = out.alloc(V4, 2, points.len) orelse return 0;
    const indices = out.alloc(i32, 3, islands.len * faces_per_island) orelse return 0;
    for (islands, 0..) |isle, index| {
        const base = index * per_island;
        for (0..sectors + 1) |sector| {
            const angle = std.math.tau * real(sector) / sectors;
            const stretch = 1 + 0.13 * @sin(angle * 3 + isle.x) + 0.09 * @cos(angle * 5 - isle.y);
            for (0..rings + 1) |ring| {
                const t = real(ring) / rings;
                const radius: f32 = @floatCast(isle.z * stretch * t);
                const dx = @as(f32, @floatCast(@cos(angle))) * radius;
                const dz = @as(f32, @floatCast(@sin(angle))) * radius;
                const ridge = 0.74 + @as(f64, dx) / isle.z * 0.29 + @sin(angle * 3 + isle.y) * 0.29 * t +
                    0.18 * @cos(@as(f64, dx) * 0.32 + @as(f64, dz) * 0.09 + isle.x);
                const y = std.math.pow(f64, 1 - t * t, 1.64) * isle.w * ridge - 0.68;
                const i = base + ring * sector_verts + sector;
                points[i] = vertex(isle.x + dx, level[0] + y, isle.y + dz);
                const forest = meadow.color(.{ 57, 119, 117 }, .{ 87, 127, 119 }, b.smooth(0, 18, y), 1);
                const moss = b.smooth(-0.1, 2.3, y);
                colors[i] = .{
                    .x = @floatCast(mix(141.0 / 255.0, forest.x, moss)),
                    .y = @floatCast(mix(155.0 / 255.0, forest.y, moss)),
                    .z = @floatCast(mix(131.0 / 255.0, forest.z, moss)),
                    .w = 1,
                };
            }
        }
        meadow.gridIndices(indices[index * faces_per_island ..][0..faces_per_island], sectors, rings, base);
    }
    meadow.normalSums(points, normals, indices);
    for (0..islands.len) |i| {
        const base = i * per_island;
        var peak: @Vector(3, f32) = @splat(0);
        for (normals[base..][0..sector_verts]) |n| peak += b.vec(n);
        @memset(normals[base..][0..sector_verts], b.xyz(peak));
        for (1..rings + 1) |ring| {
            const left = base + ring * sector_verts;
            const right = left + sectors;
            const seam = b.xyz(b.vec(normals[left]) + b.vec(normals[right]));
            normals[left] = seam;
            normals[right] = seam;
        }
    }
    for (normals) |*normal| normal.* = b.xyz(b.unit(b.vec(normal.*)));
    return 1;
}
