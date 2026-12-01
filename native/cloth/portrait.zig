const std = @import("std");
const b = @import("batch.zig");
const Writer = std.Io.Writer;
const flate = std.compress.flate;
fn chunk(w: *Writer, kind: *const [4]u8, bytes: []const u8) Writer.Error!void {
    try w.writeInt(u32, @intCast(bytes.len), .big);
    try w.writeAll(kind);
    try w.writeAll(bytes);
    var crc = std.hash.Crc32.init();
    crc.update(kind);
    crc.update(bytes);
    try w.writeInt(u32, crc.final(), .big);
}
// Sample each row to select a horizontal (Sub) or vertical (Up) predictor.
export fn portrait_png(args: [*]const b.Buffer, out: *b.Output) c_int {
    const pixels = args[0].view(u8);
    const width = args[1].integer();
    const height = args[2].integer();
    if (width < 1 or height < 1 or width > 32768 or height > 32768 or width * height * 4 != pixels.len) return 0;
    const stride: usize = @intCast(width * 4);
    const rows: usize = @intCast(height);
    const capacity = pixels.len + rows + (pixels.len + rows) / 8 + 256;
    if (capacity > std.math.maxInt(i32)) return 0; // This encoder emits a single IDAT.
    const dest = out.alloc(u8, 0, capacity) orelse return 0;
    var writer = Writer.fixed(dest);
    writer.writeAll("\x89PNG\r\n\x1a\n") catch return 0;
    var ihdr: [13]u8 = @splat(0);
    std.mem.writeInt(u32, ihdr[0..4], @intCast(width), .big);
    std.mem.writeInt(u32, ihdr[4..8], @intCast(height), .big);
    ihdr[8] = 8;
    ihdr[9] = 6;
    chunk(&writer, "IHDR", &ihdr) catch return 0;
    chunk(&writer, "sRGB", &.{0}) catch return 0;
    const mark = writer.end;
    writer.writeAll(&.{ 0, 0, 0, 0, 'I', 'D', 'A', 'T' }) catch return 0;
    const start = writer.end;
    const allocator = std.heap.page_allocator;
    const work = allocator.alloc(u8, flate.max_window_len + stride + 1) catch return 0;
    defer allocator.free(work);
    const compressor = allocator.create(flate.Compress) catch return 0;
    defer allocator.destroy(compressor);
    compressor.* = flate.Compress.init(&writer, work[0..flate.max_window_len], .zlib, .level_3) catch return 0;
    const row = work[flate.max_window_len..];
    for (0..rows) |y| {
        const src = pixels[y * stride ..][0..stride];
        const prev = pixels[(y -| 1) * stride ..][0..stride];
        var left_cost: usize = 0;
        var up_cost: usize = 0;
        var x: usize = 4;
        while (x < stride) : (x += 17) {
            left_cost += @abs(@as(i16, src[x]) - src[x - 4]);
            up_cost += @abs(@as(i16, src[x]) - prev[x]);
        }
        if (y != 0 and up_cost < left_cost) {
            row[0] = 2;
            for (src, prev, 0..) |v, up, i| row[i + 1] = v -% up;
        } else {
            row[0] = 1;
            @memcpy(row[1..5], src[0..4]);
            for (4..stride) |i| row[i + 1] = src[i] -% src[i - 4];
        }
        compressor.writer.writeAll(row) catch return 0;
    }
    compressor.finish() catch return 0;
    const end = writer.end;
    std.mem.writeInt(u32, dest[mark..][0..4], @intCast(end - start), .big);
    writer.writeInt(u32, std.hash.Crc32.hash(dest[mark + 4 .. end]), .big) catch return 0;
    chunk(&writer, "IEND", "") catch return 0;
    b.Output.morph_trim(out, 0, writer.end);
    return 1;
}
