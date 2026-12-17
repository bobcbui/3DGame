// Shared deformation field for skin, eye layers and all their expression targets.
// Positions and controls are staged consecutively in the module's scratch buffer.
fn smooth(a: f32, b: f32, x: f32) f32 {
    const t = @min(1, @max(0, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
}
fn sq(x: f32) f32 {
    return x * x;
}
fn fourth(x: f32) f32 {
    return sq(sq(x));
}
pub fn transform(data: []f32, brow: bool) void {
    const c = data[0..20];
    const head = c[0];
    const eye_x = c[1];
    const eye_y = c[2];
    const mouth_y = c[3];
    var i: usize = 20;
    while (i + 2 < data.len) : (i += 3) {
        const x = data[i];
        const y = data[i + 1];
        const z = data[i + 2];
        const side: f32 = if (x < 0) -1 else 1;
        const front = smooth(0.025, 0.065, -z);
        const w = smooth(head - 0.035, head + 0.025, y);
        const ex = @abs(x) - eye_x;
        const ey = y - eye_y;
        const eye = @exp(-fourth(ex / 0.050) - fourth(ey / 0.038)) * front * smooth(0.001, 0.014, @abs(x));
        const size = (c[4] - 55) * 0.0065;
        var px = x + side * (ex * (size + (c[5] - 50) * 0.008) + (c[6] - 50) * 0.00020) * eye;
        var py = y + (ey * size + ex * (c[7] - 55) * 0.003 + (c[8] - 50) * 0.00015) * eye;
        var pz = z;
        if (brow) py += (c[9] - 50) * 0.00015;
        const jaw = 1 - smooth(mouth_y, eye_y - 0.018, y);
        px *= 1 + (c[10] - 42) * 0.004 * jaw * w;
        py -= (c[11] - 45) * 0.00022 * jaw * w;
        px *= 1 + (c[12] - 50) * 0.0045 * w;
        py += ey * (c[13] - 50) * 0.0045 * w;
        const cheek = @exp(-sq((@abs(x) - 0.061) / 0.032) - sq((y - mouth_y - 0.019) / 0.029)) * front;
        const full = (c[14] - 50) * 0.00030 * cheek;
        px += side * full;
        pz -= full * 0.55;
        const nose = @exp(-sq(x / 0.023) - sq((y - (mouth_y + eye_y) * 0.5) / 0.024)) * front;
        px += x * (c[15] - 50) * 0.009 * nose;
        pz -= (c[16] - 40) * 0.00010 * nose;
        py += (c[17] - 45) * 0.00012 * nose;
        const mouth = @exp(-fourth(x / 0.034) - fourth((y - mouth_y) / 0.020)) * front;
        px += x * (c[18] - 45) * 0.004 * mouth;
        py += (y - mouth_y) * (c[19] - 50) * 0.010 * mouth;
        data[i] = px + side * 0.0025 * jaw * front * smooth(0.018, 0.055, @abs(x));
        data[i + 1] = py;
        data[i + 2] = pz - 0.002 * jaw * front * (1 - smooth(0.015, 0.045, @abs(x)));
    }
}
