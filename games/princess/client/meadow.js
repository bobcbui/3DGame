import * as T from 'three/webgpu'
import {
  attribute,
  mix,
  positionGeometry,
  positionLocal,
  sin,
  smoothstep,
  texture,
  time,
  uniform,
  uv,
  vec2,
  vec3,
} from 'three/tsl'
import { geometry } from './grove.js'
import { tileId, roadDistance } from './terrain.js'

const cell = 4
const ease = T.MathUtils.smoothstep

// Use the original curved path widths. The survey polylines also include
// the newer freight routes, for which there is no authored verge.
function paths(data) {
  const lines = data.read(data.meta.roads),
    bins = new Map()
  for (let i = 0; i < lines.length; i += 5) {
    const [x, z, u, v, width] = lines.subarray(i, i + 5)
    const dx = u - x,
      dz = v - z,
      len = dx * dx + dz * dz
    if (!len) continue
    const segment = { x, z, dx, dz, len },
      r = width * 0.5 + 0.8
    for (let a = Math.floor((Math.min(x, u) - r) / cell); a <= Math.floor((Math.max(x, u) + r) / cell); a++)
      for (
        let b = Math.floor((Math.min(z, v) - r) / cell);
        b <= Math.floor((Math.max(z, v) + r) / cell);
        b++
      ) {
        const key = a + ',' + b
        if (!bins.has(key)) bins.set(key, [])
        bins.get(key).push({ line: [segment], width: width * 0.5 })
      }
  }
  return bins
}

// Bin the static building footprints only when the scene adds new props.
// Player construction has a separate, replaceable list of footprints.
function footprints(boxes) {
  const bins = new Map()
  for (const [x, y, z, width, h, depth, yaw] of boxes) {
    const co = Math.cos(yaw),
      si = Math.sin(yaw)
    const sx = width * 0.5 + 0.06,
      sz = depth * 0.5 + 0.06
    const dx = Math.abs(co) * sx + Math.abs(si) * sz,
      dz = Math.abs(si) * sx + Math.abs(co) * sz
    const box = [x, z, sx, sz, co, si, y - h / 2, y + h / 2]
    for (let i = Math.floor((x - dx) / cell); i <= Math.floor((x + dx) / cell); i++)
      for (let j = Math.floor((z - dz) / cell); j <= Math.floor((z + dz) / cell); j++) {
        const key = i + ',' + j
        if (!bins.has(key)) bins.set(key, [])
        bins.get(key).push(box)
      }
  }
  return bins
}

export function pasture(w, data) {
  let size = -1,
    buildings,
    home,
    lastHome
  const roads = paths(data)
  const deep = new T.Color(0x347d54),
    sunny = new T.Color(0x9dc550),
    tint = new T.Color()
  function patch(cx, cz, dense) {
    const x = cx * cell,
      z = cz * cell
    const grid = w.physics.compute.survey(x, z, 2, cell)
    const [a, water, region, kind, b, , , , c, , , , d] = grid
    const blades = [],
      flowers = []
    if (
      region === 8 ||
      region === 9 ||
      Math.min(a, b, c, d) > 222 ||
      (kind && Math.max(a, b, c, d) < water + 0.25)
    )
      return { blades, flowers }
    const edges = roads.get(cx + ',' + cz)
    const other = edges
      ? null
      : w.roadTiles.get(tileId(x, z))?.filter((l) => roadDistance([l], x + 2, z + 2) < 6)
    if (size !== w.buildings.length) {
      size = w.buildings.length
      buildings = footprints(w.buildings)
    }
    if (lastHome !== w.homeBoxes) {
      lastHome = w.homeBoxes
      home = footprints(w.homeBoxes ?? [])
    }
    const key = cx + ',' + cz
    const obstacles = (buildings.get(key) ?? []).concat(home?.get(key) ?? [])
    const clear = (px, y, pz) => {
      for (const [ox, oz, sx, sz, co, si, bottom, top] of obstacles) {
        if (bottom > y + 0.46 || top < y - 0.25) continue
        const u = px - ox,
          v = pz - oz
        if (Math.abs(u * co - v * si) < sx && Math.abs(u * si + v * co) < sz) return false
      }
      return true
    }
    const edited = w.groundDB.tiles.has(tileId(x, z))
    let seed = (Math.imul(cx, 761393) ^ Math.imul(cz, 2246822519) ^ (dense ? 7129 : 331)) >>> 0
    const rand = () => {
      seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
      return seed / 4294967296
    }
    const rows = dense ? 16 : 10
    for (let j = 0; j < rows * rows; j++) {
      const u = ((j % rows) + rand()) / rows,
        v = (Math.floor(j / rows) + rand()) / rows
      const rot = rand() * Math.PI * 2,
        variation = rand(),
        bloom = rand()
      const px = x + cell * u,
        pz = z + cell * v
      const first = u + v <= 1
      const y = first ? a + (b - a) * u + (c - a) * v : d + (c - d) * (1 - u) + (b - d) * (1 - v)
      const sx = (first ? b - a : d - c) / cell,
        sz = (first ? c - a : d - b) / cell
      if (y < -0.55 || (kind && y < water + 0.34) || sx * sx + sz * sz > 0.54 || !clear(px, y, pz)) continue
      if (edited && w.groundDB.edited(px, pz, 0.03)) continue
      let edge = Infinity
      if (edges)
        for (const path of edges) edge = Math.min(edge, roadDistance(path.line, px, pz) - path.width)
      else if (other) edge = roadDistance(other, px, pz) - 2.22
      const patch =
        0.5 + 0.26 * Math.sin(px * 1.35 + Math.cos(pz * 0.8)) + 0.23 * Math.cos(pz * 1.7 - px * 0.87)
      const cover = ease(edge + patch * 0.25, 0.02, 0.84) * (1 - ease(sx * sx + sz * sz, 0.17, 0.54))
      if (cover < 0.16) continue
      const light =
        0.49 +
        0.14 * Math.sin(px * 0.48 + pz * 0.24 + Math.sin(pz * 0.87)) +
        0.14 * Math.cos(pz * 0.39 - px * 0.19) +
        0.22 * (patch - 0.5) +
        0.22 * (variation - 0.5)
      tint.copy(deep).lerp(sunny, ease(light, 0.05, 0.96))
      const growth = (0.68 + 0.57 * patch) * (0.74 + 0.55 * variation) * cover
      const co = Math.cos(rot),
        si = Math.sin(rot)
      blades.push(px, y, pz, co, si, growth, tint.r, tint.g, tint.b, sx, sz)
      if (dense && bloom < 0.079 && patch + variation * 0.14 > 0.59 && cover > 0.74) {
        const hue = Math.sin(px * 0.58 + pz * 0.29) + Math.sin(pz * 0.54 - px * 0.17)
        tint.set(hue < -0.55 ? 0xa6a1ff : hue > 0.86 ? 0xff9387 : 0xfffbd5)
        flowers.push(px, y, pz, co, si, growth * 1.17, tint.r, tint.g, tint.b, sx, sz)
      }
    }
    return { blades, flowers }
  }
  return patch
}

function layer(data, kind, capacity, feet, shadow, day) {
  const far = kind === 'understory',
    flower = kind === 'daisy'
  const source = geometry(data, flower ? 'daisy' : 'blades')
  const geo = new T.InstancedBufferGeometry()
  geo.setAttribute('position', source.attributes.position)
  geo.setAttribute('uv', source.attributes.uv)
  if (far) {
    const ids = []
    for (let i = 0; i < 7; i++) ids.push(5 * i, 5 * i + 1, 5 * i + 4)
    geo.setIndex(ids)
  } else geo.setIndex(source.index)
  const stream = new T.InstancedInterleavedBuffer(new Float32Array(11 * capacity), 11).setUsage(
    T.DynamicDrawUsage
  )
  for (const [name, count, offset] of [
    ['rootAt', 3, 0],
    ['growth', 3, 3],
    ['dye', 3, 6],
    ['slope', 2, 9],
  ]) {
    geo.setAttribute(name, new T.InterleavedBufferAttribute(stream, count, offset))
  }
  const mat = new T.MeshBasicNodeMaterial({ side: T.DoubleSide })
  const root = attribute('rootAt', 'vec3'),
    g = attribute('growth', 'vec3'),
    slope = attribute('slope', 'vec2')
  const local = positionGeometry,
    tip = uv().y,
    offset = root.xz.sub(feet)
  const distance = offset.length()
  const press = smoothstep(0.14, 0.64, distance).oneMinus()
  const fade = smoothstep(far ? 19 : 7, far ? 32 : 11.9, distance).oneMinus()
  const gust = sin(root.x.mul(0.85).add(root.z.mul(0.51)).sub(time.mul(2.1)))
    .mul(0.7)
    .add(sin(root.z.mul(2.4).sub(time.mul(3.2))).mul(0.3))
  const height = local.y.mul(g.z)
  const horizontal = vec2(
    local.x.mul(g.x).sub(local.z.mul(g.y)),
    local.z.mul(g.x).add(local.x.mul(g.y))
  ).mul(far ? 1.36 : 1)
  const shift = horizontal
    .sub(slope.mul(height).mul(0.56))
    .add(
      vec2(0.89, 0.46)
        .mul(height)
        .mul(gust.mul(0.36).add(0.14))
        .add(offset.mul(press).mul(0.65))
        .mul(tip.mul(tip))
    )
  const rise = height
    .mul(press.mul(0.75).add(gust.mul(gust).mul(0.085)).oneMinus())
    .add(horizontal.dot(slope))
  mat.positionNode = root.add(vec3(shift.x, rise, shift.y).mul(fade))
  const albedo = attribute('dye', 'vec3')
  const paint = flower
    ? mix(
        mix(vec3(0.085, 0.29, 0.044), albedo, smoothstep(0.2, 0.8, uv().x)),
        vec3(1, 0.52, 0.025),
        smoothstep(1.15, 1.7, uv().x)
      )
    : albedo
        .mul(mix(vec3(0.24, 0.39, 0.51), vec3(1.38, 1.32, 1.03), tip))
        .add(vec3(0.066, 0.047, 0.006).mul(tip.mul(tip)))
  mat.colorNode = paint.mul(shadow).mul(mix(vec3(0.18, 0.26, 0.42), vec3(1.07, 1.09, 1), day))
  const mesh = new T.Mesh(geo, mat)
  mesh.frustumCulled = false
  mesh.name = 'Meadow ' + kind
  let length = 0
  return {
    mesh,
    add(values) {
      stream.array.set(values, length)
      length += values.length
    },
    upload() {
      geo.instanceCount = length / 11
      mesh.visible = length > 0
      stream.clearUpdateRanges()
      if (length) stream.addUpdateRange(0, length)
      stream.needsUpdate = true
      length = 0
    },
    dispose() {
      geo.dispose()
      mat.dispose()
    },
  }
}

export function meadow(w, data, tiles, grass, trail) {
  const patch = pasture(w, data),
    feet = uniform(new T.Vector2()),
    origin = uniform(new T.Vector2())
  const pixels = new Uint8Array(256 * 256)
  const map = new T.DataTexture(pixels, 256, 256, T.RedFormat)
  map.magFilter = map.minFilter = T.LinearFilter
  const shade = texture(map, positionLocal.xz.sub(origin).div(80)).r
  const shadow = mix(vec3(1), vec3(0.24, 0.34, 0.46), shade)
  for (const surface of [grass, trail]) if (surface) surface.colorNode = surface.colorNode.mul(shadow)
  const group = new T.Group()
  const day = w.sunCycle?.day ?? uniform(1)
  const far = layer(data, 'understory', 28900, feet, shadow, day)
  const close = layer(data, 'blades', 12544, feet, shadow, day)
  const blooms = layer(data, 'daisy', 12544, feet, shadow, day)
  const layers = [far, close, blooms]
  group.add(...layers.map((l) => l.mesh))
  w.scene.add(group)

  // A small local shade map is shared by soil, paths, grass and petal tips.
  function canopy(x, z) {
    pixels.fill(0)
    origin.value.set(x - 40, z - 40)
    const sun = w.sun.position.clone().normalize()
    function stamp(px, pz, r, strength) {
      const u = (px - x + 40) * 3.2,
        v = (pz - z + 40) * 3.2,
        s = r * 3.2
      for (let j = Math.max(1, Math.floor(v - s)); j <= Math.min(254, v + s); j++)
        for (let i = Math.max(1, Math.floor(u - s)); i <= Math.min(254, u + s); i++) {
          const d = ((i - u) ** 2 + (j - v) ** 2) / (s * s)
          if (d > 1) continue
          const worldX = i + x * 3.2,
            worldZ = j + z * 3.2
          const fringe =
            Math.sin(worldX * 1.7 + worldZ * 0.7) * 0.075 + Math.cos(worldZ * 1.3 - worldX * 0.65) * 0.055
          const ink = strength * (1 - ease(d + fringe, 0.52, 1)) * (0.95 + fringe * 0.83)
          const border = ease(Math.min(i, j, 255 - i, 255 - j), 0, 16)
          pixels[j * 256 + i] = Math.max(pixels[j * 256 + i], Math.min(255, ink * border))
        }
    }
    for (const tile of tiles.values())
      for (const t of tile.stems ?? []) {
        if (Math.abs(t.x - x) > 58 || Math.abs(t.z - z) > 58 || t.young) continue
        const scale = t.scale
        stamp(t.x, t.z, 1.34 * scale, 214)
        const length = (3.45 * scale) / Math.max(0.62, sun.y)
        for (let i = 0; i < 6; i++) {
          const a = t.angle + i * 2.4
          stamp(
            t.x - sun.x * length + Math.cos(a) * scale,
            t.z - sun.z * length + Math.sin(a) * scale,
            scale * (2.04 + 0.33 * Math.sin(a * 3)),
            day.value * 246
          )
        }
      }
    map.needsUpdate = true
  }
  let cache = new Map(),
    anchor = '',
    light = -1
  function follow() {
    const { x, z } = w.player.position
    group.visible = !w.vault && !w.visits?.inside
    if (!group.visible) return
    feet.value.set(x, z)
    const a = Math.floor(x / cell),
      b = Math.floor(z / cell),
      id = a + ',' + b
    if (anchor !== id || w.elapsed > light) {
      // Keep the shadow texels anchored to world coordinates across cell boundaries.
      canopy(Math.round(a * cell * 3.2) / 3.2, Math.round(b * cell * 3.2) / 3.2)
      light = w.elapsed + 2
    }
    if (anchor === id) return
    anchor = id
    const next = new Map()
    for (let i = -8; i <= 8; i++)
      for (let j = -8; j <= 8; j++) {
        const u = a + i,
          v = b + j
        const d = Math.max(0, Math.abs(i) - 1) ** 2 + Math.max(0, Math.abs(j) - 1) ** 2
        if (d >= 64) continue
        for (const dense of [false, true]) {
          if (dense && d >= 9) continue
          const key = u + ',' + v + '/' + dense
          const p = cache.get(key) ?? patch(u, v, dense)
          next.set(key, p)
          ;(dense ? close : far).add(p.blades)
          if (dense) blooms.add(p.flowers)
        }
      }
    cache = next
    for (const l of layers) l.upload()
  }
  w.ticks.push(follow)
  w.clean.push(() => {
    group.removeFromParent()
    for (const l of layers) l.dispose()
    map.dispose()
    cache.clear()
  })
  return () => {
    anchor = ''
    cache.clear()
  }
}
