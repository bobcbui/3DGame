// The atlas and higher-resolution plot surveys share one six-byte format:
// big-endian ground height, region, water height, water kind.
const width = 1537;
const pitch = 37.5;
const origin_x = -38303;
const origin_z = -21031;
var data: [14 * 1024 * 1024]u8 = undefined;
const Layer = struct {
    x: f32,
    z: f32,
    cols: u32,
    rows: u32,
    step: f32,
    offset: u32,

    fn inside(self: Layer, x: f32, z: f32, extent: f32) bool {
        return x + extent >= self.x and z + extent >= self.z and x <= self.x + f(self.cols - 1) * self.step and z <= self.z + f(self.rows - 1) * self.step;
    }
};
const base: Layer = .{ .x = origin_x, .z = origin_z, .cols = width, .rows = 1025, .step = pitch, .offset = 0 };
var patches: [256]Layer = undefined;
var count: usize = 0;
var size: usize = 0;
pub fn load(n: u32) usize {
    count = 0;
    if (n < width * 1025 * 6 or n > data.len) return 0;
    size = n;
    return @intFromPtr(&data);
}
pub fn register(x: f32, z: f32, cols: u32, rows: u32, step: f32, offset: u32) bool {
    if (count == patches.len or cols < 2 or rows < 2 or cols > 4096 or rows > 4096 or step <= 0 or offset > size or cols * rows * 6 > size - offset) return false;
    patches[count] = .{ .x = x, .z = z, .cols = cols, .rows = rows, .step = step, .offset = offset };
    count += 1;
    return true;
}

fn f(i: anytype) f32 {
    return @floatFromInt(i);
}
fn meters(i: u32) f32 {
    return f(@as(u32, data[i]) * 256 + data[i + 1]) * 0.025 - 128;
}
fn clamp(a: f32) f32 {
    return @min(1, @max(0, a));
}
const Sample = struct { ground: f32, water: f32, region: u8, kind: u8 };
fn read(layer: Layer, x: f32, z: f32) Sample {
    const u = @min(f(layer.cols - 1), @max(0, (x - layer.x) / layer.step));
    const v = @min(f(layer.rows - 1), @max(0, (z - layer.z) / layer.step));
    const col = @min(layer.cols - 2, @as(u32, @intFromFloat(u)));
    const row = @min(layer.rows - 2, @as(u32, @intFromFloat(v)));
    const i = layer.offset + 6 * (row * layer.cols + col);
    const a = u - f(col);
    const b = v - f(row);
    const stride = 6 * layer.cols;
    const near = i + @as(u32, if (a >= 0.5) 6 else 0) + (if (b >= 0.5) stride else 0);
    var h: f32 = 0;
    var level: f32 = 0;
    var w: f32 = 0;
    const weights = [4]f32{ (1 - a) * (1 - b), a * (1 - b), (1 - a) * b, a * b };
    for ([4]u32{ i, i + 6, i + stride, i + stride + 6 }, weights) |j, k| {
        h += meters(j) * k;
        if (data[j + 5] != 0) {
            level += meters(j + 3) * k;
            w += k;
        }
    }
    return .{ .ground = h, .region = data[near + 2] & 15, .kind = data[near + 5], .water = if (w > 0.001) level / w else -256 };
}
pub fn generate(out: []f32, x: f32, z: f32, n: u32, step: f32) bool {
    if (size == 0 or n == 0 or n > 96 or step <= 0) return false;
    var near: [256]usize = undefined;
    var k: usize = 0;
    for (patches[0..count], 0..) |layer, i| {
        if (!layer.inside(x, z, step * f(n - 1))) continue;
        near[k] = i;
        k += 1;
    }
    for (0..n) |r| {
        const pz = z + f(r) * step;
        for (0..n) |c| {
            const px = x + f(c) * step;
            var val = read(base, px, pz);
            for (near[0..k]) |idx| {
                const t = patches[idx];
                if (!t.inside(px, pz, 0)) continue;
                const edge = @min(px - t.x, pz - t.z, t.x + f(t.cols - 1) * t.step - px, t.z + f(t.rows - 1) * t.step - pz);
                const u = clamp(edge / (if (t.step >= 8) @as(f32, 96) else 32));
                const mix = u * u * (3 - 2 * u);
                const patch = read(t, px, pz);
                val.ground += (patch.ground - val.ground) * mix;
                if (mix >= 0.5) {
                    val.water = patch.water;
                    val.kind = patch.kind;
                }
            }
            // The old shore raster covered the port deck and its approach
            // after the map scale changed. Join the berth to the deep lake.
            if (px >= -6280 and px <= -6140 and pz >= 784 and pz <= 820) {
                const edge = @max(@abs(pz - 804) - 6, @max(-6274 - px, px + 6150));
                const depth = clamp(1 - edge / 8);
                if (depth > 0) {
                    val.ground = @min(val.ground, 2.25 - depth * 6.25);
                    val.water = 0.4;
                    val.kind = 2;
                }
                if (px >= -6276 and px <= -6252 and pz >= 790 and pz <= 798) {
                    val.ground = @min(val.ground, 2.22);
                }
            }
            const j = (r * n + c) * 4;
            out[j] = val.ground;
            out[j + 1] = val.water;
            out[j + 2] = f(val.region);
            out[j + 3] = f(val.kind);
        }
    }
    return true;
}
