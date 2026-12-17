// FastNoiseLite-compatible smooth simplex field. Sum the radial kernels
// of two staggered cubic lattices instead of allocating a 3-D world array.
// The hash and gradient numbering must stay stable for existing world seeds.
fn gradient(seed: u32, x: i32, y: i32, z: i32, u: f32, v: f32, w: f32) f32 {
    const lattice = (@as(u32, @bitCast(x)) *% 501125321) ^
        (@as(u32, @bitCast(y)) *% 1136930381) ^ (@as(u32, @bitCast(z)) *% 1720413743);
    const hash = (seed ^ lattice) *% 0x27d4eb2d;
    const n = ((hash ^ (hash >> 15)) >> 2) & 63;
    const tail = [_]u32{ 8, 1, 9, 3 };
    const index = if (n < 60) n % 12 else tail[n - 60];
    const a = if (index < 4) v else u;
    const b = if (index < 8) w else v;
    return (if (index & 1 == 0) a else -a) + (if (index & 2 == 0) b else -b);
}

fn noise(seed: u32, x: f32, y: f32, z: f32) f32 {
    const rotation = (x + y + z) * (2.0 / 3.0);
    var total: f32 = 0;
    inline for (0..2) |layer| {
        const offset = @as(f32, @floatFromInt(layer)) * 0.5;
        const px = (rotation - x) + offset;
        const py = (rotation - y) + offset;
        const pz = (rotation - z) + offset;
        const ix: i32 = @intFromFloat(@floor(px));
        const iy: i32 = @intFromFloat(@floor(py));
        const iz: i32 = @intFromFloat(@floor(pz));
        inline for (0..8) |corner| {
            const a = ix + (corner & 1);
            const b = iy + ((corner >> 1) & 1);
            const c = iz + (corner >> 2);
            const u = px - @as(f32, @floatFromInt(a));
            const v = py - @as(f32, @floatFromInt(b));
            const w = pz - @as(f32, @floatFromInt(c));
            const t = 0.75 - u * u - v * v - w * w;
            if (t > 0) {
                const weight = t * t;
                total += weight * weight * gradient(seed +% (layer * 1293373), a, b, c, u, v, w);
            }
        }
    }
    return total * 9.046026385208288;
}

pub fn sample(seed: u32, x: f32, y: f32, z: f32) f32 {
    const k = seed ^ 0x4dd6d;
    const a = noise(k, x * 0.138, y * 0.138, z * 0.138);
    const b = noise(k +% 1, x * 0.276, y * 0.276, z * 0.276);
    return (2 * a + b) / 3;
}
