// Horizontal SDF section of the lake island. Negative values are on land.
// The keep, gateway and approach stay level regardless of the coast seed.
fn smooth(a: f32, b: f32, x: f32) f32 {
    const t = @min(1, @max(0, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
}
fn len(x: f32, z: f32) f32 {
    return @sqrt(x * x + z * z);
}
fn blend(a: f32, b: f32, k: f32) f32 {
    const h = @max(0, k - @abs(a - b)) / k;
    return @min(a, b) - h * h * k * 0.25;
}
fn box(x: f32, z: f32, w: f32, d: f32) f32 {
    const a = @abs(x) - w;
    const b = @abs(z) - d;
    return len(@max(a, 0), @max(b, 0)) + @min(@max(a, b), 0);
}
pub fn height(x: f32, z: f32, seed: u32) f32 {
    const s = @as(f32, @floatFromInt(seed % 65521)) * 0.001;
    const noise = @sin(x * 0.19 + s) * @cos(z * 0.113 - s);
    const fine = @sin(x * 0.53 - z * 0.29 + s);
    const island = len(x * 0.943, z) - 52.6;
    const cape = len(x - 42, z + 26) - 14.2;
    const shore = blend(island, cape, 7.4) + noise * 3.9 + fine * 0.48 + @sin(x * 0.39 + z * 0.28) * 0.65;
    const bank = smooth(-8, 4, shore);
    const sea = smooth(0, 8, shore);
    const foundation = box(x, z, 19, 18) - 2;
    const trail = box(x, z - 30, 3.5, 19);
    const hills = smooth(0, 10, blend(foundation, trail, 3));
    const rise = 0.19 + 0.28 * noise + 0.04 * fine + 1.25 * (1 - smooth(2, 12, len(x + 31, z + 9)));
    return hills * rise * (1 - bank) - bank * 1.43 - sea * 1.57;
}
pub fn generate(out: []f32, width: u32, step: f32, seed: u32) void {
    const half = @as(f32, @floatFromInt(width - 1)) * 0.5;
    for (0..width) |row| {
        const z = (@as(f32, @floatFromInt(row)) - half) * step;
        for (0..width) |col| {
            const x = (@as(f32, @floatFromInt(col)) - half) * step;
            out[row * width + col] = height(x, z, seed);
        }
    }
}
