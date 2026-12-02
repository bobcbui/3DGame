const std = @import("std");
const b = @import("batch.zig");
const Point = extern struct { x: f32, y: f32 };
const max_edges = 128;

fn edge(value: f64, scale: f64, size: f64) usize {
    return @intFromFloat(@max(0, @min(size, @ceil(value * scale - 0.5))));
}

// Scan the same pixel centers as Ink._paint_polygon. Every polygon adds opaque
// white to one shared mask, so overlapping strokes retain the reference color.
export fn glyph_rgba(args: [*]const b.Buffer, out: *b.Output) c_int {
    const points = args[0].view(Point);
    const ends = args[1].view(i32);
    const size_arg = args[2].integer();
    const scale_arg = args[3].integer();
    if (size_arg < 1 or size_arg > 512 or scale_arg < 1 or scale_arg > 32 or points.len > 32768) return 0;
    const size: usize = @intCast(size_arg);
    const canvas: f64 = @floatFromInt(size);
    const scale: f64 = @floatFromInt(scale_arg);
    const rgba = out.alloc(u8, 0, size * size * 4) orelse return 0;
    for (0..size * size) |i| rgba[i * 4 ..][0..4].* = .{ 255, 255, 255, 0 };
    var start: usize = 0;
    for (ends) |end_arg| {
        if (end_arg < 0 or end_arg > points.len) return 0;
        const end: usize = @intCast(end_arg);
        if (end <= start or end - start > max_edges) return 0;
        const polygon = points[start..end];
        start = end;
        var top = polygon[0].y;
        var bottom = top;
        for (polygon) |p| {
            if (!std.math.isFinite(p.x) or !std.math.isFinite(p.y)) return 0;
            top = @min(top, p.y);
            bottom = @max(bottom, p.y);
        }
        for (edge(top, scale, canvas)..edge(bottom, scale, canvas)) |row| {
            const y = (@as(f64, @floatFromInt(row)) + 0.5) / scale;
            var previous = polygon[polygon.len - 1];
            var crossings: [max_edges]f64 = undefined;
            var count: usize = 0;
            for (polygon) |current| {
                if ((previous.y > y) != (current.y > y)) {
                    const ratio = (y - previous.y) / (@as(f64, current.y) - previous.y);
                    const x = previous.x + (@as(f64, current.x) - previous.x) * ratio;
                    var i = count;
                    while (i > 0 and crossings[i - 1] > x) : (i -= 1) crossings[i] = crossings[i - 1];
                    crossings[i] = x;
                    count += 1;
                }
                previous = current;
            }
            var i: usize = 0;
            while (i + 1 < count) : (i += 2) {
                const left = edge(crossings[i], scale, canvas);
                const right = edge(crossings[i + 1], scale, canvas);
                for (left..right) |x| rgba[(row * size + x) * 4 + 3] = 255;
            }
        }
    }
    return @intFromBool(start == points.len);
}
