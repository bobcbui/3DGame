pub const Buffer = extern struct {
    data: ?*const anyopaque,
    len: usize,
    pub fn view(b: Buffer, comptime T: type) []const T {
        if (b.len == 0) return &.{};
        const ptr: [*]const T = @ptrCast(@alignCast(b.data.?));
        return ptr[0..b.len];
    }
    pub fn integer(b: Buffer) i64 {
        return b.view(i64)[0];
    }
};
pub const V3 = extern struct { x: f32, y: f32, z: f32 };
pub const V4 = extern struct { x: f32, y: f32, z: f32, w: f32 };
pub const Output = opaque {
    extern fn morph_buffer(out: *Output, slot: c_int, len: usize) ?*anyopaque;
    pub extern fn morph_trim(out: *Output, slot: c_int, len: usize) void;
    pub fn alloc(out: *Output, comptime T: type, slot: c_int, len: usize) ?[]T {
        const raw = morph_buffer(out, slot, len);
        if (len == 0) return &.{};
        const ptr: [*]T = @ptrCast(@alignCast(raw orelse return null));
        return ptr[0..len];
    }
};
pub fn smooth(a: f64, b: f64, v: f64) f64 {
    const t = @max(0, @min(1, (v - a) / (b - a)));
    return t * t * (3 - 2 * t);
}
pub fn vec(p: V3) @Vector(3, f32) {
    return .{ p.x, p.y, p.z };
}
pub fn xyz(v: @Vector(3, f32)) V3 {
    return .{ .x = v[0], .y = v[1], .z = v[2] };
}
pub fn scaled(v: @Vector(3, f32), s: f32) @Vector(3, f32) {
    return v * @as(@Vector(3, f32), @splat(s));
}
pub fn dot(a: @Vector(3, f32), b: @Vector(3, f32)) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
pub fn cross(a: @Vector(3, f32), b: @Vector(3, f32)) @Vector(3, f32) {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
pub fn unit(v: @Vector(3, f32)) @Vector(3, f32) {
    const len = @sqrt(dot(v, v));
    return if (len == 0) @splat(0) else v / @as(@Vector(3, f32), @splat(len));
}
