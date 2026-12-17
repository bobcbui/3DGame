import * as T from 'three/webgpu'
import { dispose } from '@niumaverse/engine/assets/assets.js'

const tints = [0x458284, 0x7f9456, 0xa64e3e, 0x375783, 0x896448]
const wood = 0x674538,
  gold = 0xd1a25c,
  plaster = 0xeedab6
export const base = -360
export const rooms = ['卧室', '库房', '客房', '藏书室', '工料间']
export const furniture = [
  'royal_room_door',
  'lakeside_desk',
  'lakeside_settee',
  'lakeside_mirror',
  'outing_flowers',
  'outing_porcelain',
  'atlas_market_hanging_lantern',
]

// One furnished address at a time. The field owns the cached glTF materials.
export function interior(w, kind, assets) {
  const [door, desk, sofa, mirror, flowers, china, lantern] = assets
  const root = new T.Group(),
    props = new T.Group(),
    bodies = new Set(),
    pieces = []
  const tint = tints[kind]
  root.position.y = base
  root.add(props)
  function prop(model, x, y, z, yaw = 0, s = 1) {
    const o = model.clone()
    o.position.set(x, y, z)
    o.rotation.y = yaw
    o.scale.multiplyScalar(s)
    props.add(o)
    return o
  }
  function solid(x, y, z, b, h, d, yaw = 0) {
    const body = w.physics.prop(x, base + y, z, b, h, d, yaw)
    bodies.add(body)
    return body
  }
  function beam(x, y, z, b, h, d, color, block = false) {
    pieces.push([new T.Matrix4().makeScale(b, h, d).setPosition(x, y, z), new T.Color(color)])
    if (block) solid(x, y, z, b, h, d)
  }
  for (let i = 0; i < 24; i++)
    beam(
      (i - 11.5) * 0.42,
      -0.068,
      0,
      0.419,
      0.136,
      14.2,
      new T.Color(0xb58258).lerp(new T.Color(0x9f6950), (i * 0.39) % 1)
    )
  beam(0, 4.36, 0, 10.6, 0.3, 14.5, 0xc59768, true)
  for (const side of [-1, 1]) {
    beam(5.16 * side, 2.1, 0, 0.34, 4.35, 14.6, plaster, true)
    beam(0, 2.1, 7.16 * side, 10.4, 4.4, 0.34, plaster, true)
    for (const h of [0.18, 1, 3.85]) {
      beam(4.98 * side, h, 0, 0.16, 0.18, 14.15, wood)
      beam(0, h, 6.98 * side, 10, 0.18, 0.18, wood)
    }
    beam(side * 3.08, 2.08, -1.35, 3.88, 4.24, 0.31, plaster, true)
    for (const z of [-6.86, -1.35, 3.2, 6.86]) beam(side * 4.86, 2.1, z, 0.28, 4.2, 0.28, wood)
    for (const z of [-1.35, 6.85]) beam(side * 1.15, 1.48, z, 0.22, 3.1, 0.42, wood)
    for (const z of [-4.25, 0.88, 5.06]) {
      beam(4.95 * side, 2.32, z, 0.07, 1.96, 2.21, 0x9fe0fa)
      for (let i = -2; i <= 2; i++)
        beam(4.88 * side, 2.32, z + 0.54 * i, 0.12, 2.05, Math.abs(i) === 2 ? 0.12 : 0.048, wood)
      for (const h of [1.31, 2.39, 3.31]) beam(4.86 * side, h, z, 0.16, 0.095, 2.42, wood)
    }
    beam(1.44 * side, 0.022, 2.7, 0.045, 0.009, 5.4, gold)
    beam(0, 0.022, 2.7 + 2.63 * side, 2.93, 0.009, 0.048, gold)
  }
  for (const z of [-1.35, 6.85]) {
    beam(0, 3.59, z, 2.39, 1.35, 0.34, plaster, true)
    beam(0, 2.96, z, 2.72, 0.27, 0.45, wood)
    beam(0, 3.09, z, 2.78, 0.072, 0.49, gold)
  }
  beam(0, 0.008, 2.7, 3.16, 0.022, 5.64, tint)
  for (const z of [-4.45, 2.74]) {
    beam(0, 4.02, z, 10.12, 0.33, 0.28, wood)
    prop(lantern, 0, 3.35, z, 0, 0.74)
    const light = new T.PointLight(0xffdda9, 5, 7.8)
    light.position.set(0, 2.94, z)
    root.add(light)
  }
  prop(desk, -3.16, 0, 0.21)
  solid(-3.16, 0.42, 0.21, 2.1, 0.84, 1)
  prop(sofa, 3.98, 0, 4.58, -Math.PI / 2)
  solid(3.98, 0.46, 4.58, 1, 0.92, 2.13)
  prop(china, -3.7, 0.88, 0.21, 0, 0.78)
  prop(flowers, 3.66, 0, -0.54, 0, 0.91)
  if (kind === 0 || kind === 2) {
    for (const x of kind === 2 ? [-2.85, 2.85] : [-2.85]) {
      beam(x, 0.29, -5.17, 2.1, 0.53, 3.01, wood)
      beam(x, 0.62, -5.17, 1.96, 0.26, 2.95, tint)
      beam(x, 0.84, -6.14, 1.57, 0.24, 0.58, plaster)
      beam(x, 0.72, -6.74, 2.19, 1.4, 0.21, wood)
      solid(x, 0.38, -5.17, 2.08, 0.76, 3)
    }
    if (!kind) prop(mirror, 2.96, 0, -6.52)
  } else {
    for (const x of [-3.14, 0, 3.14]) {
      for (const side of [-1, 1]) beam(x + side * 1.34, 1.34, -6.66, 0.16, 2.68, 0.54, wood)
      for (let r = 0; r <= 4; r++) {
        const y = 0.16 + r * 0.61
        beam(x, y, -6.66, 2.78, 0.12, 0.61, wood)
        if (r < 4)
          for (let i = 0; i < 12; i++) {
            const h = 0.27 + 0.053 * ((i * 7 + r) % 4),
              bx = x + (i - 5.5) * 0.205
            beam(bx, y + 0.06 + h * 0.5, -6.66, 0.185, h, 0.37, tints[(i * 3 + kind + r) % 5])
            beam(bx, y + 0.16, -6.47, 0.17, 0.023, 0.02, gold)
          }
      }
      solid(x, 1.32, -6.6, 2.82, 2.64, 0.66)
    }
    prop(desk, 2.26, 0, -3.62)
    solid(2.26, 0.42, -3.62, 2.1, 0.84, 1)
  }
  const mesh = new T.InstancedMesh(new T.BoxGeometry(), new T.MeshLambertMaterial(), pieces.length)
  pieces.forEach(([matrix, color], i) => {
    mesh.setMatrixAt(i, matrix)
    mesh.setColorAt(i, color)
  })
  root.add(mesh)
  const front = prop(door, -1.04, 0, 6.73),
    inner = prop(door, -1.04, 0, -1.35)
  let panel = solid(0, 1.41, -1.35, 2.08, 2.82, 0.2),
    opened = false
  solid(2, 0.85, 1.45, 0.48, 1.7, 0.48)
  w.scene.add(root)
  return {
    get opened() {
      return opened
    },
    open() {
      opened = true
    },
    tick(dt, leaving) {
      if (leaving) front.rotation.y = Math.min(1.5, front.rotation.y + dt * 3.25)
      if (!opened || inner.rotation.y === Math.PI / 2) return
      inner.rotation.y = Math.min(Math.PI / 2, inner.rotation.y + 3.25 * dt)
      w.physics.remove(panel)
      bodies.delete(panel)
      const a = inner.rotation.y
      panel = solid(-1.04 + 1.04 * Math.cos(a), 1.41, -1.35 - 1.04 * Math.sin(a), 2.08, 2.82, 0.2, a)
    },
    destroy() {
      for (const body of bodies) w.physics.remove(body)
      props.removeFromParent()
      root.removeFromParent()
      dispose(root)
    },
  }
}
