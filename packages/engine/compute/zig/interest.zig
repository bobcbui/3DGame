// Sorted x/z/source-index triples are uploaded once for the current map.
// Queries share the output buffer with other exports but never mutate the index.
var points: [8192][3]f32 = undefined;
var length: usize = 0;

pub fn upload(values: []const f32, count: u32) bool {
    if (count > points.len or count * 3 > values.len) return false;
    for (0..count) |i| {
        points[i] = values[i * 3 ..][0..3].*;
    }
    length = count;
    return true;
}

pub fn select(out: []f32, x: f32, z: f32, radius: f32) u32 {
    if (radius < 0) return 0;
    var low: usize = 0;
    var high = length;
    while (low < high) {
        const mid = (low + high) / 2;
        if (points[mid][0] < x - radius) low = mid + 1 else high = mid;
    }
    var used: u32 = 0;
    for (points[low..length]) |p| {
        if (p[0] > x + radius) break;
        const dx = p[0] - x;
        const dz = p[1] - z;
        if (dx * dx + dz * dz <= radius * radius) {
            out[used] = p[2];
            used += 1;
        }
    }
    return used;
}
