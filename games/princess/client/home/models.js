import * as T from 'three/webgpu'
import { props, parts, isEdge, castleY, level } from '../../shared/home/catalog.mjs'
import { ground } from './plan.js'

export async function kit(w, load) {
  const library = new Map()
  const models = [
    'house_parts',
    'lakeside_inner_court',
    'lakeside_round_oak',
    ...Object.values(props).map((a) => a[1]),
  ]
  await Promise.all(models.map(async (id) => library.set(id, await load(id))))
  const pieces = library.get('house_parts')
  for (const name of [...Object.keys(parts), 'wheat', 'hen']) {
    const obj = pieces.getObjectByName(name)
    if (!obj) throw Error('缺少家园模型 ' + name)
    library.set(name, obj)
  }
  const accents = new Map()
  const pane = new T.Mesh(
    new T.BoxGeometry(1.24, 1.36, 0.012),
    new T.MeshLambertMaterial({ color: 0x72afbf, transparent: true, opacity: 0.55 })
  )
  pane.position.y = 1.69
  const lamp = new T.Mesh(
    new T.CylinderGeometry(0.095, 0.074, 0.26, 6),
    new T.MeshBasicMaterial({ color: 0xffde8c })
  )
  lamp.position.set(0.89, 2.12, 0.25)
  const ghost = new T.MeshBasicMaterial({
    color: 0x6affde,
    transparent: true,
    opacity: 0.5,
    depthWrite: false,
    side: T.DoubleSide,
  })
  w.clean.push(() => {
    for (const m of [pane, lamp]) {
      m.material.dispose()
      m.geometry.dispose()
    }
    ghost.dispose()
    for (const value of accents.values()) value.dispose()
  })
  function build(row, preview = false) {
    const { id } = row,
      prop = props[id]
    const root = new T.Group()
    const object = library.get(prop ? prop[1] : id).clone()
    root.name = 'Home/' + id
    root.add(object)
    if (id === 'window') root.add(pane.clone())
    if (id === 'entrance') root.add(lamp.clone())
    if (id === 'estate_sword') {
      object.position.y = 1.4
      object.rotation.z = 0.36
    }
    if (id === 'estate_crystal_carbine') {
      object.position.y = 1.14
      object.rotation.z = 0.22
    }
    if (id === 'garden' && row.ready) {
      const wheat = library.get('wheat').clone()
      wheat.position.y = 0.12
      root.add(wheat)
    }
    if (id === 'coop' && row.hen) {
      const hen = library.get('hen').clone()
      hen.position.set(0.3, 0.13, 0.4)
      root.add(hen)
    }
    root.traverse((o) => {
      if (!o.isMesh) return
      if (preview) o.material = ghost
      else if (row.pattern) {
        const key = o.material.uuid + '/' + row.pattern
        if (!accents.has(key)) {
          const mat = o.material.clone()
          mat.color.multiply(new T.Color(row.pattern === 1 ? 0x75deff : 0xffce65))
          accents.set(key, mat)
        }
        o.material = accents.get(key)
      }
    })
    return root
  }
  const fixed = new T.Group()
  fixed.name = 'CastleResidence'
  w.scene.add(fixed)
  const court = library.get('lakeside_inner_court').clone()
  court.position.set(-128, castleY, 194)
  court.rotation.y = Math.PI
  fixed.add(court)
  w.fixedSurface(court)
  for (const [x, z] of [
    [-4.35, -25.5],
    [4.35, -36.3],
  ]) {
    const oak = library.get('lakeside_round_oak').clone()
    oak.scale.multiplyScalar(0.44)
    oak.position.set(-128 - x, castleY + 0.56, 194 - z)
    fixed.add(oak)
  }
  for (const [id, u, v, upper, a] of [
    ['lakeside_settee', -4, 1, false, 0.4],
    ['lakeside_desk', -11.4, -4.7, false, 0],
    ['lakeside_settee', 14.5, -4.2, false, -Math.PI / 2],
    ['lakeside_settee', -10.8, -2.4, true, 0.72],
    ['lakeside_settee', 10.8, -2.4, true, -0.72],
    ['lakeside_desk', -9.1, -1.2, true, 0.34],
  ]) {
    const m = library.get(id).clone(),
      desk = id === 'lakeside_desk'
    m.position.set(-128 - u, castleY + (upper ? level : 0), 194 - v)
    m.rotation.y = Math.PI + a
    fixed.add(m)
    w.physics.prop(
      m.position.x,
      m.position.y + 0.43,
      m.position.z,
      desk ? 1.34 : 1.86,
      0.86,
      desk ? 0.68 : 0.75,
      m.rotation.y
    )
  }
  const bedding = []
  for (const [x, y, z, b, h, d, color] of [
    [0, 0.21, -3.8, 1.88, 0.42, 2.14, 0x956449],
    [0, 0.53, -3.8, 1.82, 0.22, 2.04, 0xcad9ce],
    [0, 0.52, -4.89, 1.9, 1.04, 0.12, 0x956449],
    ...[-0.43, 0.43].map((x) => [x, 0.7, -4.5, 0.74, 0.14, 0.44, 0xeee5cb]),
  ]) {
    const block = new T.Mesh(
      w.physics.compute.roundedBox(b, h, d, 0.045),
      new T.MeshLambertMaterial({ color })
    )
    block.position.set(-140 - x, castleY + y, 194 - z)
    fixed.add(block)
    bedding.push(block)
  }
  w.physics.prop(-140, castleY + 0.32, 197.8, 1.88, 0.64, 2.14)
  const placed = new Map()
  function install(row) {
    const root = build(row)
    const { x, z, yaw, id } = row,
      y = row.y ?? ground(w, x, z, row.upper) + (row.stand === 'trophy' ? 1 : 0.04)
    const bodies = [],
      boxes = []
    function solid(dx, h, dz, b, height, d, pitch = 0) {
      const a = Math.sin(yaw),
        c = Math.cos(yaw)
      const box = [x + c * dx + a * dz, y + h, z - a * dx + c * dz, b, height, d, yaw]
      bodies.push(w.physics.prop(...box, pitch))
      if (!pitch) boxes.push(box)
    }
    if (id === 'rosewatch_pavilion') {
      for (const dx of [-1.6, 1.6]) for (const dz of [-1.6, 1.6]) solid(dx, 0.95, dz, 0.35, 1.9, 0.35)
    } else if (props[id]) {
      const [, , r, h] = props[id]
      solid(0, h / 2, 0, r * 1.22, h, r * 1.22)
    } else if (id === 'floor') solid(0, -0.33, 0, 3, 0.66, 3)
    else if (id === 'roof') solid(0, 2.9, 0, 3, 0.2, 3)
    else if (id === 'entrance') {
      for (const dx of [-1.055, 1.055]) solid(dx, 1.2, 0, 0.89, 2.4, 0.2)
      solid(0, 2.6, 0, 3, 0.4, 0.2)
      solid(0, -0.36, 0.51, 1.36, 0.12, 1.34, Math.atan(0.62))
    } else if (isEdge(id)) solid(0, 1.4, 0, 3, 2.8, 0.18)
    else {
      solid(0, -0.27, 0, 2.85, 0.78, 2.85)
      if (id === 'coop') solid(0, 0.45, -0.87, 1.6, 0.9, 0.9)
    }
    root.position.set(x, y, z)
    root.rotation.y = yaw
    w.scene.add(root)
    placed.set(row, {
      root,
      bodies,
      boxes,
      wheat: root.getObjectByName('wheat'),
      hen: root.getObjectByName('hen'),
    })
  }
  function sync(rows) {
    const wanted = new Set(rows)
    for (const [r, m] of placed)
      if (!wanted.has(r)) {
        m.root.removeFromParent()
        for (const c of m.bodies) w.physics.remove(c)
        placed.delete(r)
      }
    for (const row of rows) if (!placed.has(row)) install(row)
    w.homeBoxes = Array.from(placed.values()).flatMap((m) => m.boxes)
    w.reindex?.()
  }
  w.ticks.push((t) => {
    if (w.vault) return
    const p = w.player.position
    fixed.visible = p.distanceToSquared(court.position) < 300 * 300
    for (const [r, m] of placed) {
      m.root.visible = p.distanceToSquared(m.root.position) < 165 * 165
      if (!m.root.visible) continue
      if (m.wheat) m.wheat.scale.y = T.MathUtils.clamp(1 - (r.ready - Date.now()) / 60000, 0.16, 1)
      if (m.hen) {
        m.hen.position.x = Math.sin(t) * 0.64
        m.hen.rotation.y = Math.cos(t) * 1.5
        m.hen.rotation.x = Math.max(0, Math.sin(t * 3)) * 0.45
      }
    }
  })
  w.clean.push(() => {
    fixed.removeFromParent()
    for (const o of bedding) {
      o.geometry.dispose()
      o.material.dispose()
    }
    for (const m of placed.values()) m.root.removeFromParent()
  })
  return { placed, build, sync, ghost }
}
