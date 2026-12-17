// A* for occasional recalls across unloaded regions. Each input row is
// x, z, offset of first neighbour. The table ends with a final offset.
const capacity = 2048;
const far = 1e30;

fn distance(data: []const f32, i: usize, x: f32, z: f32) f32 {
    const dx = data[i * 3] - x;
    const dz = data[i * 3 + 1] - z;
    return @sqrt(dx * dx + dz * dz);
}

fn nearest(data: []const f32, n: usize, x: f32, z: f32) usize {
    var best: usize = 0;
    var gap: f32 = far;
    for (0..n) |i| {
        const d = distance(data, i, x, z);
        if (d < gap) {
            best = i;
            gap = d;
        }
    }
    return best;
}

pub fn path(data: []f32, n: usize, x: f32, z: f32, tx: f32, tz: f32) u32 {
    if (n == 0 or n > capacity) return 0;
    const start = nearest(data, n, x, z);
    const goal = nearest(data, n, tx, tz);
    if (start == goal) return 0;
    var cost: [capacity]f32 = @splat(far);
    var score: [capacity]f32 = @splat(far);
    var parent: [capacity]usize = undefined;
    var closed: [capacity]bool = @splat(false);
    cost[start] = 0;
    score[start] = 0;
    for (0..n) |_| {
        var at: usize = 0;
        var low: f32 = far;
        for (score[0..n], 0..) |value, i| {
            if (value < low) {
                low = value;
                at = i;
            }
        }
        if (low == far) return 0;
        if (at == goal) {
            var count: usize = 0;
            while (true) {
                data[count] = @floatFromInt(at);
                count += 1;
                if (at == start) break;
                at = parent[at];
            }
            @import("std").mem.reverse(f32, data[0..count]);
            return @intCast(count);
        }
        score[at] = far;
        closed[at] = true;
        const begin: usize = @intFromFloat(data[3 * at + 2]);
        const end: usize = @intFromFloat(data[if (at + 1 == n) 3 * n else 3 * at + 5]);
        if (begin > end or end > data.len) return 0;
        for (data[begin..end]) |adj| {
            if (!(adj >= 0 and adj < @as(f32, @floatFromInt(n)))) return 0;
            const next: usize = @intFromFloat(adj);
            if (closed[next]) continue;
            const alt = cost[at] + distance(data, next, data[3 * at], data[3 * at + 1]);
            if (alt >= cost[next]) continue;
            parent[next] = at;
            cost[next] = alt;
            score[next] = alt + distance(data, next, data[3 * goal], data[3 * goal + 1]);
        }
    }
    return 0;
}
