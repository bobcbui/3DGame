import * as T from 'three/webgpu'
import layout from '../../../content/rules/layout.json' with { type: 'json' }
import { block, circle, place, fit } from '@niumaverse/gameplay/encounters.js'

const directions = [
  [-1, 0],
  [0, -1],
  [1, 0],
  [0, 1],
]
const salvage = [
  [-45, 10, '废钢', 3],
  [-46, -15, '废钢', 3],
  [46, -20, '废钢', 3],
  [12, -47, '燃油', 28],
  [24, 44, '燃油', 28],
  [45, -1, '脉冲芯片', 1],
  [-12, 46, '废墟急救包', 1],
]
const people = [
  [-41, 5],
  [8, -47],
  [13, 46],
]
export function district(w, city, crate, van, person) {
  w.markers = []
  w.first = true
  const { pool } = layout
  w.floor = pool.bed
  w.water = pool.water
  w.scene.add(city)
  // Use the authored walkable surfaces. The decorative GLB includes filled
  // arches and distant buildings over the playable entry lanes.
  const floor = (x, z, width, depth) => {
    block(w, x, -0.15, z, width, 0.3, depth, 0x747783)
    w.physics.box(x, pool.bed / 2, z, width, -pool.bed, depth)
  }
  floor(-33, 0, 46, 112)
  floor(33, 0, 46, 112)
  floor(0, -32, 20, 48)
  floor(0, 32, 20, 48)
  block(w, 0, pool.water - 0.03, 0, 20, 0.06, 16, 0x3389a5)
  const slope = (x, z, width, length, from, to, show = false) => {
    const g = new T.BoxGeometry(width, 0.18, Math.hypot(length, to - from))
    const m = new T.Mesh(g, new T.MeshLambertMaterial({ color: 0x708498 }))
    m.rotation.x = -Math.atan2(to - from, length)
    m.position.set(x, (from + to) / 2 - 0.09, z)
    m.updateMatrix()
    w.physics.geometry(g, m.matrix)
    if (show) w.scene.add(m)
    else {
      g.dispose()
      m.material.dispose()
    }
  }
  for (const sign of [-1, 1])
    slope(0, sign * 5, 6, 6, sign < 0 ? 0 : pool.bed, sign < 0 ? pool.bed : 0, true)
  // Ground-based routes use the side paths around the pool.
  w.physics.compute.box(0, 1, 0, 20, 2, 16)
  w.buildings = []
  for (const [x, z, a, b, h] of [...layout.walls, ...layout.cover, ...layout.supports]) {
    const bounds = [x, h / 2, z, a, h, b]
    w.physics.box(...bounds)
    w.buildings.push(bounds)
  }
  // Keep exterior facades solid without blocking the four portal landings.
  w.physics.compute.solid(city, (vertices) => {
    const outer = []
    for (let i = 0; i < vertices.length; i += 9) {
      const x = (vertices[i] + vertices[i + 3] + vertices[i + 6]) / 3,
        z = (vertices[i + 2] + vertices[i + 5] + vertices[i + 8]) / 3
      if (
        (Math.abs(x) > 34 || Math.abs(z) > 35) &&
        Math.min(vertices[i + 1], vertices[i + 4], vertices[i + 7]) < 3
      )
        for (let j = 0; j < 9; j++) outer.push(vertices[i + j])
    }
    if (outer.length) w.physics.insert(new Float32Array(outer))
  })
  for (const {
    rect: [x0, z0, x1, z1],
    y: [a, b],
    rails,
  } of layout.decks) {
    const h = (z) => a + ((b - a) * (z - z0)) / (z1 - z0)
    slope((x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, a, b)
    for (const [side, spans] of Object.entries(rails))
      for (const [l, r] of spans) {
        if (side === 'north' || side === 'south')
          w.physics.box(
            (l + r) / 2,
            (side === 'north' ? a : b) + 0.46,
            side === 'north' ? z0 : z1,
            r - l,
            0.92,
            0.11
          )
        else slope(side === 'west' ? x0 : x1, (l + r) / 2, 0.12, r - l, h(l) + 0.91, h(r) + 0.91)
      }
  }
  w.spawn(...layout.spawn)
  const gates = layout.gates.map(([x, z], i) => {
    const [dx, dz] = directions[i],
      a = dx ? 0.28 : 4.4,
      b = dz ? 0.28 : 4.4
    const gate = block(w, x, 0.44, z, a, 0.88, b, 0xcc7051)
    const switchGate = w.physics.barrier(x, 0.44, z, a, 0.88, b)
    // The east facade overlaps the old 13 m landing.
    const exit = { x: x + (dx === 1 ? 9 : 13) * dx, z: z + 13 * dz }
    const ring = circle(w, exit.x, exit.z, 2.2)
    ring.position.y = 0.05
    const name = ['西门', '北门', '东门', '南门'][i]
    w.markers.push({ x, z, name }, { ...exit, name: '返回' })
    return {
      x,
      z,
      dx,
      dz,
      exit,
      name,
      hp: 4,
      update(max) {
        const active = this.hp > 0
        gate.visible = active
        gate.material.color.set(this.hp > max / 2 ? 0x289b9f : 0xc75140)
        switchGate(active)
      },
    }
  })
  const locks = layout.locked_connections.map((spec, i) => {
    const [x, y, z, a, b] = [
      [-16, 6.4, -18, 0.24, 8],
      [20, 6.4, -14, 8, 0.24],
      [16, 12.8, 15.5, 0.24, 9],
    ][i]
    const object = block(w, x, y + 1, z, a, 2, b, 0x995940)
    const enable = w.physics.barrier(x, y + 1, z, a, 2, b)
    return {
      ...spec,
      x,
      y,
      z,
      object,
      open() {
        object.visible = false
        enable(false)
      },
    }
  })
  function site(x, z, name, model, y = 0) {
    const object = place(w, model, x, z, y)
    const ring = circle(w, x, z, 1.25, 0xffcb66)
    ring.position.y = y + 0.055
    const item = {
      x,
      z,
      name,
      y,
      object,
      show(v) {
        object.visible = ring.visible = v
      },
    }
    w.markers.push(item)
    return item
  }
  fit(crate, 1.05)
  const supplies = layout.supplies.map(([x, z, level]) => site(x, z, '补给', crate, layout.step * level))
  const caches = salvage.map(([x, z, label, amount]) => ({ ...site(x, z, label, crate), amount }))
  const survivors = people.map(([x, z]) => site(x, z, '幸存者', person))
  van.position.set(45, 0.04, -7)
  van.rotation.y = -Math.PI / 2
  w.scene.add(van)
  w.vehicles = [van]
  w.markers.push({ x: 54, z: -8, name: '撤离' })
  circle(w, 54, -8, 4.5)
  return { gates, locks, caches, survivors, supplies }
}
