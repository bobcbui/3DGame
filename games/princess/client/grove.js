import * as T from 'three/webgpu'
import {
  attribute,
  mix,
  positionLocal,
  positionGeometry,
  sin,
  smoothstep,
  texture,
  time,
  uv,
  vec3,
  vec2,
} from 'three/tsl'
import { tileId } from './terrain.js'

export function geometry(data, key) {
  const def = data.meta.meshes[key]
  const mesh = new T.BufferGeometry()
  for (const id of ['position', 'normal', 'uv'])
    if (def[id]) mesh.setAttribute(id, new T.BufferAttribute(data.read(def[id]), id === 'uv' ? 2 : 3))
  if (def.index) mesh.setIndex(new T.BufferAttribute(data.read(def.index, Uint32Array), 1))
  return mesh
}

// The original sprigs carry two sets of UVs, broad sprays and willow ribbons.
// Rasterise their leaf outlines once so both backends can use the same cutout.
function leafMask() {
  const size = 128,
    data = new Uint8Array(size * size * 2 * 4)
  const leaves = [
    [0.5, 0.02, 0.56, 1, 0.1],
    [0.48, 0.25, 0.98, 0.64, 0.11],
    [0.56, 0.28, 0.17, 0.83, 0.115],
    [0.52, 0.03, 0.01, 0.41, 0.12],
    [0.49, 0.02, 0.95, 0.24, 0.1],
  ]
  const willow = [
    [0.5, 0.01, 0.04, 0.81, 0.094],
    [0.5, 0.19, 0.97, 0.99, 0.105],
  ]
  for (let i = 0; i < size * size * 2; i++) {
    const x = ((i % size) + 0.5) / size,
      y = (Math.floor(i / (size * 2)) + 0.5) / size
    const ribbon = i % (2 * size) >= size
    const inside = (ribbon ? willow : leaves).some(([a, b, c, d, width]) => {
      const dx = c - a,
        dy = d - b
      const t = ((x - a) * dx + (y - b) * dy) / (dx * dx + dy * dy)
      return t > 0 && t < 1 && Math.hypot(x - a - dx * t, y - b - dy * t) < width * 4 * t * (1 - t)
    })
    if (inside || (ribbon && Math.abs(x - 0.5) < 0.032)) data.fill(255, i * 4, i * 4 + 4)
  }
  const mask = new T.DataTexture(data, size * 2, size)
  mask.magFilter = T.LinearFilter
  mask.minFilter = T.LinearMipmapLinearFilter
  mask.generateMipmaps = true
  mask.needsUpdate = true
  return mask
}
function pigment(g, palette, kind, layer) {
  const pos = g.attributes.position,
    normal = g.attributes.normal
  const pine = kind === 'pine',
    shrub = kind === 'bush',
    sprigs = layer === 'sprigs',
    bark = layer.startsWith('trunk')
  const [shade, cool, warm, lit, gold] = palette.map((v) => new T.Color('#' + v))
  const colors = new Float32Array(pos.count * 3)
  const tint = new T.Color(),
    sun = new T.Color(),
    mid = new T.Color()
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i),
      z = pos.getZ(i),
      y = shrub ? pos.getY(i) / 0.36 + 3.38 : pos.getY(i)
    const patch = Math.sin(x * 3.2 + z * 1.6 + y * 2.4) * 0.17 + Math.sin(z * 6.3 - y * 3.7) * 0.1
    const bright =
      T.MathUtils.smoothstep(y, pine ? 1.6 : 2.2, pine ? 6.7 : 5.24) * 0.66 +
      normal.getY(i) * 0.15 +
      patch * 0.45 +
      0.05 +
      (sprigs ? 0.18 * g.attributes.uv.getY(i) : 0)
    const hue = T.MathUtils.clamp(0.5 + patch * 1.6 + 0.21 * Math.sin(x * 0.8 + z * 0.4), 0, 1)
    mid.copy(cool).lerp(warm, hue)
    sun.copy(lit).lerp(gold, hue)
    if (bark) tint.set(0x50363a).lerp(mid.set(0x9a7050), 0.45 + 0.24 * Math.sin(22 * x + 18 * z) + patch)
    else
      tint
        .copy(shade)
        .lerp(mid, T.MathUtils.smoothstep(bright, -0.15, 0.43))
        .lerp(sun, T.MathUtils.smoothstep(bright, 0.32, 1.03))
    tint.toArray(colors, i * 3)
  }
  g.setAttribute('color', new T.BufferAttribute(colors, 3))
}
export function grove(data) {
  const mask = leafMask(),
    materials = new Map(),
    geometries = []
  function paint(layer) {
    const bark = layer.startsWith('trunk'),
      sprigs = layer === 'sprigs'
    const key = bark ? 'Bark' : sprigs ? 'LeafSprigs' : 'Crown'
    if (materials.has(key)) return materials.get(key)
    const mat = new T.MeshLambertNodeMaterial({ side: T.DoubleSide, name: key })
    const p = positionGeometry
    const tint = attribute('color', 'vec3')
    if (bark) {
      const grain = sin(
        p.x
          .mul(66)
          .add(p.z.mul(45))
          .add(sin(p.y.mul(7)))
      )
        .mul(0.125)
        .add(0.91)
      mat.colorNode = tint.mul(grain)
    } else {
      const wave = sin(positionLocal.x.mul(1.35).add(positionLocal.z.mul(0.77)).add(time.mul(1.32)))
      const tip = sprigs ? uv().y.mul(0.05) : 0
      mat.positionNode = positionLocal.add(
        vec3(0.79, 0, 0.61)
          .mul(wave)
          .mul(sprigs ? tip.add(0.036) : 0.036)
      )
      const mottling = sin(p.x.mul(12).add(p.y.mul(9))).mul(sin(p.z.mul(16).add(p.x.mul(4))))
      mat.colorNode = tint.mul(mottling.mul(0.115).add(1.06))
      mat.emissiveNode = tint.mul(0.12)
      if (sprigs) {
        const ribbon = smoothstep(1, 2, uv().x)
        const st = vec2(uv().x.sub(ribbon).mul(0.5), mix(uv().y, uv().y.mul(6).fract(), ribbon))
        mat.opacityNode = texture(mask, st).r
        mat.alphaTest = 0.41
      }
    }
    materials.set(key, mat)
    return mat
  }
  const species = ['oak', 'pine', 'willow', 'bush']
  const models = species.map((kind) => {
    const model = new T.Group()
    for (const layer of ['trunk', 'crown', 'sprigs']) {
      if (!data.meta.meshes[kind + '_' + layer]) continue
      const g = geometry(data, kind + '_' + layer)
      pigment(g, data.meta.palettes[kind], kind, layer)
      geometries.push(g)
      const node = new T.Mesh(g, paint(layer))
      if (layer !== 'sprigs') {
        const far = geometry(data, kind + '_' + layer + '_far')
        pigment(far, data.meta.palettes[kind], kind, layer)
        geometries.push(far)
        g.userData.distant = far
      }
      model.add(node)
    }
    return model
  })
  const placements = new Map()
  for (const [kind, span] of Object.entries(data.meta.rows)) {
    const a = data.read(span)
    for (let i = 0; i < a.length; i += 12) {
      const x = a[i],
        z = a[i + 2],
        id = tileId(x, z)
      if (!placements.has(id)) placements.set(id, [])
      placements.get(id).push({
        x,
        z,
        kind,
        id: 4 + species.indexOf(kind),
        scale: Math.hypot(...a.subarray(i + 3, i + 6)),
        height: data.meta.heights[kind] * a[i + 7],
        angle: Math.atan2(-a[i + 5], a[i + 3]),
        basis: a.subarray(i + 3, i + 12),
      })
    }
  }
  return {
    models,
    placements,
    dispose() {
      for (const g of geometries) g.dispose()
      for (const mat of materials.values()) mat.dispose()
      mask.dispose()
    },
  }
}
