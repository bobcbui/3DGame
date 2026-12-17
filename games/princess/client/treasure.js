import * as T from 'three/webgpu'
import { circle } from '@niumaverse/gameplay/encounters.js'
// The lid pivots at the back rail. Gold trim, lock and feet share the chest scale.
export function chestModel(tier) {
  const root = new T.Group(),
    lid = new T.Group()
  root.add(lid)
  lid.position.set(0, 0.57, -0.34)
  const color = tier === 2 ? 0x3f4190 : tier === 1 ? 0x8a3028 : 0xa06436
  const wood = new T.MeshLambertMaterial({ color }),
    trim = new T.MeshLambertMaterial({ color: tier ? 0xffbc47 : 0xc29658 })
  const dark = new T.MeshLambertMaterial({ color: 0x422a32 })
  function part(parent, m, x, y, z, a, b, c) {
    const obj = new T.Mesh(new T.BoxGeometry(a, b, c), m)
    obj.position.set(x, y, z)
    parent.add(obj)
  }
  part(root, wood, 0, 0.305, 0, 1.14, 0.5, 0.68)
  part(root, dark, 0, 0.56, 0, 1.19, 0.04, 0.73)
  part(lid, wood, 0, 0.09, 0.34, 1.14, 0.16, 0.68)
  part(lid, wood, 0, 0.19, 0.34, 1.12, 0.1, 0.5)
  for (const side of [-1, 1]) {
    part(root, trim, side * 0.44, 0.29, 0, 0.095, 0.56, 0.73)
    part(lid, trim, side * 0.44, 0.1, 0.34, 0.095, 0.18, 0.71)
    part(lid, trim, side * 0.44, 0.207, 0.34, 0.095, 0.11, 0.52)
  }
  part(root, trim, 0, 0.11, 0, 1.19, 0.06, 0.72)
  part(lid, trim, 0, -0.02, 0.72, 0.22, 0.21, 0.055)
  part(lid, dark, 0, -0.02, 0.75, 0.074, 0.09, 0.02)
  root.scale.setScalar([0.7, 1.05, 1.43][tier])
  return root
}
export function sparkle(w, obj, tint) {
  const src = obj.position.clone()
  const pulse = circle(w, src.x, src.z, 1, tint)
  const stars = new T.InstancedMesh(
    new T.OctahedronGeometry(0.055),
    new T.MeshBasicMaterial({ color: tint }),
    24
  )
  w.scene.add(stars)
  const start = w.elapsed,
    m = new T.Matrix4()
  function tick(t) {
    const phase = (t - start) / 1.18
    if (phase >= 1) {
      w.ticks.splice(w.ticks.indexOf(tick), 1)
      for (const o of [pulse, stars]) {
        o.removeFromParent()
        o.dispose?.()
        o.material.dispose()
        o.geometry.dispose()
      }
      return
    }
    pulse.scale.setScalar(0.3 + phase * 2)
    const s = 1 - phase
    for (let i = 0; i < stars.count; i++) {
      const a = i * 2.4,
        r = (0.4 + (i % 5) * 0.3) * phase
      m.makeScale(s, s * 2.2, s).setPosition(
        src.x + r * Math.cos(a),
        src.y + 0.4 + phase * (4 + (i % 4) * 0.6) - phase * phase * 3,
        src.z + r * Math.sin(a)
      )
      stars.setMatrixAt(i, m)
    }
    stars.instanceMatrix.needsUpdate = true
  }
  stars.frustumCulled = false
  tick(start)
  w.ticks.push(tick)
}
