import { sampleHeight } from '@niumaverse/engine/terrain/height.js'
import * as T from 'three/webgpu'
import {
  attribute,
  texture,
  color,
  positionLocal,
  time,
  sin,
  cos,
  smoothstep,
  normalView,
  mix,
} from 'three/tsl'

export const span = 128
const step = 4,
  n = span / step + 1
export const tileId = (x, z) => Math.floor(x / span) + ',' + Math.floor(z / span)
const palette = [
  '7fba62',
  '91b57d',
  'a0ac80',
  'b5b36b',
  'a6b87c',
  '91bd65',
  '8ca49e',
  '8bb666',
  'bcd7e6',
  'b59970',
].map((c) => new T.Color('#' + c))
const path = new T.Color(0xe4c48e),
  shore = new T.Color(0xe3d5a6),
  rock = new T.Color(0x9e9b93)
export function indexRoads(roads) {
  const bins = new Map()
  for (const trace of roads)
    for (let j = 1; j < trace.length; j++) {
      const [x, z] = trace[j - 1],
        [ex, ez] = trace[j],
        dx = ex - x,
        dz = ez - z
      const len = dx * dx + dz * dz
      if (len === 0) continue
      const count = Math.ceil(Math.sqrt(len) / span)
      const keys = new Set()
      for (let i = 0; i <= count; i++) {
        const px = Math.floor((x + (dx * i) / count) / span),
          pz = Math.floor((z + (dz * i) / count) / span)
        for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) keys.add(px + a + ',' + (pz + b))
      }
      const line = { x, z, dx, dz, len }
      for (const key of keys) {
        if (!bins.has(key)) bins.set(key, [])
        bins.get(key).push(line)
      }
    }
  return bins
}
export function roadDistance(lines, x, z) {
  let best = Infinity
  if (lines)
    for (const line of lines) {
      const a = x - line.x,
        b = z - line.z
      const s = Math.min(1, Math.max(0, (a * line.dx + b * line.dz) / line.len))
      const dx = a - s * line.dx,
        dz = b - s * line.dz
      best = Math.min(best, dx * dx + dz * dz)
    }
  return Math.sqrt(best)
}
export const surface = (grid, x, z) => sampleHeight(grid, x, z, step)
export async function paintedLand(file, scale) {
  const mat = new T.MeshLambertNodeMaterial()
  const map = await new T.TextureLoader().loadAsync('./data/textures/terrain/' + file + '.webp')
  map.colorSpace = T.SRGBColorSpace
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.anisotropy = 4
  const paint = texture(map, positionLocal.xz.mul(scale)).rgb
  const base = attribute('color', 'vec3')
  mat.colorNode = mix(base, paint, file === 'meadow_turf' ? 0.44 : 0.35).mul(paint.g.mul(0.26).add(0.91))
  mat.addEventListener('dispose', () => map.dispose())
  return mat
}
export function waterMaterial(tint) {
  const mat = new T.MeshBasicNodeMaterial({
    side: T.DoubleSide,
    transparent: true,
    opacity: 0.84,
    depthWrite: false,
  })
  const p = positionLocal
  const wave = sin(p.z.mul(3.4).add(time.mul(1.5)))
    .mul(cos(p.x.mul(1.4).add(time)))
    .add(sin(p.z.mul(9).add(p.x.mul(2)).sub(time.mul(2))).mul(0.22))
  mat.colorNode = mix(color(0x32b8bb), color(0x287eb8), normalView.z.abs().oneMinus()).add(
    smoothstep(0.92, 1.2, wave).mul(0.27)
  )
  if (tint) mat.colorNode = mat.colorNode.mul(tint)
  return mat
}
export function terrain(grid, x, z, lines) {
  const values = grid.survey(x, z, n, step)
  const ground = new T.PlaneGeometry(span, span, n - 1, n - 1)
  const positions = ground.attributes.position
  const rgb = new Float32Array(n * n * 3),
    wet = new Float32Array(n * n * 3),
    faces = []
  const shade = new T.Color()
  for (let i = 0; i < n * n; i++) {
    const row = Math.floor(i / n),
      col = i % n,
      px = x + col * step,
      pz = z + row * step
    const [h, level, region, kind] = values.subarray(4 * i, 4 * i + 4)
    positions.setXYZ(i, px, h, pz)
    const slope = Math.max(
      Math.abs(h - values[4 * (col ? i - 1 : i + 1)]),
      Math.abs(h - values[4 * (row ? i - n : i + n)])
    )
    shade.copy(palette[region] ?? palette[0])
    shade.lerp(rock, T.MathUtils.smoothstep(slope, 1.8, 5))
    if (kind) shade.lerp(shore, 1 - T.MathUtils.smoothstep(h - level, 0.3, 2.2))
    const dist = roadDistance(lines, px, pz)
    if (dist < 5) shade.lerp(path, 1 - T.MathUtils.smoothstep(dist, 1.7, 4.8))
    shade.multiplyScalar(
      0.98 + 0.075 * Math.sin(0.27 * px + 0.23 * pz) + 0.06 * Math.cos(0.067 * px - 0.094 * pz)
    )
    shade.toArray(rgb, i * 3)
    wet[i * 3] = px
    wet[i * 3 + 1] = level
    wet[i * 3 + 2] = pz
    if (!col || !row) continue
    const a = i - n - 1,
      b = i - 1,
      c = i,
      d = i - n
    if (values[a * 4 + 3] || values[b * 4 + 3] || values[c * 4 + 3] || kind) {
      const high = Math.max(wet[a * 3 + 1], wet[b * 3 + 1], wet[c * 3 + 1], wet[d * 3 + 1])
      if (high <= -255 || Math.min(values[a * 4], values[b * 4], values[c * 4], values[d * 4]) > high + 0.1)
        continue
      for (const j of [a, b, c, d]) if (wet[j * 3 + 1] <= -255) wet[j * 3 + 1] = high
      faces.push(a, b, d, b, c, d)
    }
  }
  ground.setAttribute('color', new T.BufferAttribute(rgb, 3))
  ground.computeVertexNormals()
  if (!faces.length) return { ground }
  const water = new T.BufferGeometry()
  water.setAttribute('position', new T.BufferAttribute(wet, 3))
  water.setIndex(faces)
  water.computeVertexNormals()
  return { ground, water }
}
