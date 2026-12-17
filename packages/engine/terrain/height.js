// Match the diagonal used by PlaneGeometry and the Rapier triangle mesh.
export function sampleHeight(grid, x, z, step) {
  const a = Math.floor(x / step) * step,
    b = Math.floor(z / step) * step
  const u = (x - a) / step,
    v = (z - b) / step
  const data = grid.survey(a, b, 2, step)
  return u + v <= 1
    ? data[0] * (1 - u - v) + data[4] * u + data[8] * v
    : data[12] * (u + v - 1) + data[4] * (1 - v) + data[8] * (1 - u)
}
