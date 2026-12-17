// A short local route for steering around cover. Each search is bounded,
// allocation-free, and only runs after a blocked direct line of travel.
const side = 49;
const center = side / 2;
const origin = center * side + center;
const step: f32 = 0.55;

// sample never returns below the local floor except for a blocked cell.
pub fn route(comptime sample: anytype, x: f32, y: f32, z: f32, tx: f32, tz: f32, floor: f32, result: []f32) bool {
    const dx = tx - x;
    const dz = tz - z;
    const length = @sqrt(dx * dx + dz * dz);
    if (length < 0.001) return false;
    const count: u32 = @intFromFloat(@min(64, @ceil(length / 0.25)));
    // Each step starts at the previous support height. Using the spawn Y
    // throughout a search falsely turns a long, gentle slope into a wall.
    var support = y;
    var straight = true;
    for (1..count + 1) |j| {
        const k = f(j) / f(count);
        const ground = sample(x + dx * k, support, z + dz * k, 0.26, 1.12, floor);
        if (ground < floor or ground < support - 0.65) {
            straight = false;
            break;
        }
        support = ground;
    }
    if (straight) {
        result[0] = tx;
        result[1] = tz;
        return true;
    }
    var from: [side * side]u16 = @splat(0);
    var queue: [side * side]u16 = undefined;
    var heights: [side * side]f32 = undefined;
    heights[origin] = y;
    queue[0] = origin;
    from[origin] = origin;
    var head: usize = 0;
    var tail: usize = 1;
    var best: usize = origin;
    var score = dx * dx + dz * dz;
    while (head < tail) : (head += 1) {
        const i: usize = queue[head];
        const col = i % side;
        const row = i / side;
        const px = x + (f(col) - center) * step;
        const pz = z + (f(row) - center) * step;
        const dist = (px - tx) * (px - tx) + (pz - tz) * (pz - tz);
        if (dist < score) {
            score = dist;
            best = i;
            if (dist < 0.19) break;
        }
        if (col == 0 or row == 0 or col == side - 1 or row == side - 1) continue;
        for ([_]usize{ i + 1, i - 1, i + side, i - side }) |next| {
            if (from[next] != 0) continue;
            from[next] = @intCast(i);
            const nx = x + (f(next % side) - center) * step;
            const nz = z + (f(next / side) - center) * step;
            const ground = sample(nx, heights[i], nz, 0.29, 1.12, floor);
            if (ground < floor or ground < heights[i] - 0.65) continue;
            heights[next] = ground;
            queue[tail] = @intCast(next);
            tail += 1;
        }
    }
    if (best == origin) return false;
    while (from[best] != origin) best = from[best];
    result[0] = x + (f(best % side) - center) * step;
    result[1] = z + (f(best / side) - center) * step;
    return true;
}
fn f(n: usize) f32 {
    return @floatFromInt(n);
}
