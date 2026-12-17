import * as T from 'three/webgpu'
import { directions, adjacent } from './cells.js'
import { blocks } from '../../shared/quarry/items.mjs'

const names = Object.keys(blocks)
const size = 64
// One atlas for both renderers. Each cell gets a shallow bevel, glass is
// stippled so opaque blocks can share its depth pass.
export function blockPaint() {
  const bytes = new Uint8ClampedArray(size * size * 4 * names.length)
  const ink = new T.Color()
  const hash = (x, y) => ((Math.imul(x, 4177) ^ Math.imul(y, 2789) ^ Math.imul(x * y, 1307)) & 255) / 255
  for (const [i, id] of names.entries())
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        const u = x / size,
          v = y / size
        const grit = hash(x >> 1, y >> 1)
        const patch = hash(x >> 3, y >> 3)
        const edge = Math.min(x, y, size - x - 1, size - y - 1)
        let shade = 0.88 + 0.09 * grit + 0.13 * patch,
          alpha = 255
        ink.setHex(blocks[id][1])
        if (id === 'stone' || id === 'coal' || id === 'iron_ore') {
          ink.setHex(0x8b95a2)
          if (Math.abs(Math.sin(19 * v + 3 * Math.sin(u * 5) + patch * 0.78)) < 0.25) shade *= 0.85
          if (id !== 'stone' && hash(Math.floor(x / 12), Math.floor(y / 12)) * 0.82 + grit * 0.27 > 0.63)
            ink.setHex(id === 'coal' ? 0x343745 : 0xf1a665)
        } else if (id === 'wood' || id === 'plank') {
          const a = id === 'wood' ? u : v,
            b = id === 'wood' ? v : u
          shade *= 0.95 + 0.12 * Math.sin(88 * a + Math.sin(8 * b + a * 21) * 1.8 + grit)
          if (id === 'plank' && y % 16 < 2) shade *= 0.59
        } else if (id === 'brick') {
          if (y % 21 < 2 || (x + 16 * Math.floor(y / 21)) % 32 < 2) ink.setHex(0xd1c4b2)
          else ink.setHex(0x8993a3)
        } else if (id === 'glass') {
          if (edge > 3 && grit > 0.27) alpha = 0
          if (Math.sin(12 * (u + v)) > 0.5) ink.setHex(0xcdfcff)
        } else if (id === 'torch') {
          if (edge < 6) ink.setHex(0x704634)
          else if (Math.abs(x - 32) + Math.abs(y - 32) < 17) ink.setHex(0xfff5b4)
        }
        if (edge < 2) shade *= 0.69
        const offset = 4 * ((i * size + y) * size + x)
        ink.multiplyScalar(shade).convertLinearToSRGB()
        bytes.set([ink.r * 255, ink.g * 255, ink.b * 255, alpha], offset)
      }
  const atlas = new T.DataTexture(new Uint8Array(bytes.buffer), size, size * names.length)
  atlas.colorSpace = T.SRGBColorSpace
  atlas.needsUpdate = true
  const glow = new Uint8Array(bytes.length)
  const start = names.indexOf('torch') * size * size * 4
  glow.set(bytes.subarray(start, start + size * size * 4), start)
  const emission = new T.DataTexture(glow, size, size * names.length)
  emission.colorSpace = T.SRGBColorSpace
  emission.needsUpdate = true
  const paint = new T.MeshLambertMaterial({
    map: atlas,
    alphaTest: 0.5,
    emissive: 0xffffff,
    emissiveIntensity: 0.4,
    emissiveMap: emission,
  })
  paint.addEventListener('dispose', () => {
    atlas.dispose()
    emission.dispose()
  })
  return paint
}

// Keep the original triangle split and interpolate its colours and normals.
// Unaffected 4 m squares retain their six original indices.
function carve(base, cuts, x, z, db) {
  const attrs = ['position', 'color', 'normal']
  const result = attrs.map((k) => Array.from(base.attributes[k].array))
  const indices = []
  const source = base.index.array
  for (let q = 0; q < 1024; q++) {
    if (!cuts.has(q)) {
      for (let i = q * 6; i < q * 6 + 6; i++) indices.push(source[i])
      continue
    }
    const row = q >> 5,
      col = q & 31,
      v = row * 33 + col
    for (let r = 0; r < 4; r++)
      for (let c = 0; c < 4; c++) {
        if (db.exposed(x + col * 4 + c, z + row * 4 + r)) continue
        const start = result[0].length / 3
        for (const [du, dv] of [
          [0, 0],
          [1, 0],
          [0, 1],
          [1, 1],
        ]) {
          let a = (c + du) * 0.25,
            b = (r + dv) * 0.25
          const flip = a + b > 1
          if (flip) {
            a = 1 - a
            b = 1 - b
          }
          const i = (flip ? v + 34 : v) * 3,
            j = (flip ? v + 33 : v + 1) * 3,
            k = (flip ? v + 1 : v + 33) * 3
          for (const data of result)
            for (let h = 0; h < 3; h++)
              data.push((1 - a - b) * data[i + h] + a * data[j + h] + b * data[k + h])
        }
        indices.push(start, start + 2, start + 1, start + 2, start + 3, start + 1)
      }
  }
  const g = new T.BufferGeometry()
  for (const [i, k] of attrs.entries()) g.setAttribute(k, new T.Float32BufferAttribute(result[i], 3))
  g.setIndex(indices)
  return g
}

export function excavate(id, x, z, base, db, height, existing) {
  const chunk = db.tiles.get(id)
  if (!chunk) return { ground: base }
  const cuts = new Set(),
    pos = [],
    uv = [],
    ix = [],
    lights = []
  const surface = (x, z) => height(x, z)
  function face(cell, side, air, material, rim, foot) {
    const normal = new T.Vector3(...side).multiplyScalar(air ? -1 : 1)
    const up = side[1] ? new T.Vector3(0, 0, -1) : new T.Vector3(0, 1, 0)
    const right = up.clone().cross(normal)
    const center = new T.Vector3(...cell).addScalar(0.5).addScaledVector(normal, air ? -0.5 : 0.5)
    const start = pos.length / 3,
      layer = names.indexOf(material)
    for (const [a, b] of [
      [0, 0],
      [1, 0],
      [1, 1],
      [0, 1],
    ]) {
      const corner = center
        .clone()
        .addScaledVector(right, a - 0.5)
        .addScaledVector(up, b - 0.5)
      if (rim && b) corner.y = Math.max(cell[1], surface(corner.x, corner.z))
      if (foot && !b) corner.y = Math.min(corner.y, surface(corner.x, corner.z) - 0.03)
      pos.push(...corner.toArray())
      uv.push((0.5 + a * (size - 1)) / size, (layer + (0.5 + b * (size - 1)) / size) / names.length)
    }
    ix.push(start, start + 1, start + 2, start, start + 2, start + 3)
  }
  for (const [key, cell] of chunk) {
    const [a, b, c] = cell,
      top = db.top(a, c)
    if (b === top) cuts.add(((c - z) >> 2) * 32 + ((a - x) >> 2))
    const edits = db.earth().cells,
      block = edits[key]
    if (block === 'torch') lights.push(new T.Vector3(a + 0.5, b + 0.5, c + 0.5))
    for (const side of directions) {
      const other = adjacent(cell, side),
        authored = Object.hasOwn(edits, other)
      const next = db.at(other)
      if (!block) {
        if (authored) continue
        const rim = b === top && !side[1] && !db.exposed(other[0], other[2])
        if (!next && !rim) continue
        face(cell, side, true, next || 'soil', rim, false)
      } else {
        if (next && (authored || side[1] || b < top)) continue
        face(cell, side, false, block, false, !side[1] && b === top + 1 && !db.exposed(a, c))
      }
    }
  }
  let walls
  if (ix.length) {
    walls = new T.BufferGeometry()
    walls.setIndex(ix)
    walls.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
    walls.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    walls.computeVertexNormals()
  }
  return { ground: existing ?? (cuts.size ? carve(base, cuts, x, z, db) : base), walls, lights }
}
