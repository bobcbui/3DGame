import * as T from 'three/webgpu'
import { castleY } from '../../shared/home/catalog.mjs'

export const fishHeight = 0.7
export const tankPoint = [-132.8, 198.9]
export const banks = [
  { x: 0, z: 88, height: 3.1, yaw: Math.PI },
  { x: -251, z: -1590, height: 10.1 },
]
export async function water(w, load) {
  const [sun, trout, tank, rod, stem, bobber] = await Promise.all(
    ['sunfish', 'river_trout', 'aquarium', 'rod_grip', 'rod_tip', 'float'].map((id) =>
      load('outing_' + id).then((m) => m.clone())
    )
  )
  const point = (x, z) => new T.Vector3(x, w.physics.compute.survey(x, z)[1], z)
  const schools = [point(-6.5, 94), point(6.5, 96), point(-254, -1595), point(-247, -1584)]
  const models = [sun, trout]
  const ripple = new T.TorusGeometry(0.966, 0.034, 4, 32)
  const paint = new T.MeshBasicMaterial({
    color: 0xc2f5e6,
    transparent: true,
    opacity: 0.62,
    depthWrite: false,
  })
  const groups = schools.map((p, i) => {
    const group = new T.Group()
    group.position.copy(p)
    const ring = new T.Mesh(ripple, paint)
    ring.rotation.x = -Math.PI / 2
    ring.position.y = 0.055
    const fish = [0, 1, 2].map((j) => {
      const obj = models[i >> 1].clone()
      obj.scale.setScalar(0.34 + 0.06 * j)
      return obj
    })
    group.add(ring, ...fish)
    w.scene.add(group)
    return { group, ring, fish }
  })
  const [x, z] = tankPoint
  tank.position.set(x, castleY, z)
  w.scene.add(tank)
  w.physics.prop(x, castleY + 0.58, z, 1.83, 1.16, 0.76)
  let resident
  function display(row) {
    resident?.removeFromParent()
    resident = undefined
    if (!row) return
    resident = models[row.species].clone()
    resident.scale.setScalar(T.MathUtils.clamp(row.length / 98, 0.23, 0.65))
    resident.position.y = fishHeight
    tank.add(resident)
  }
  display(w.progress.fishing?.shown)
  w.ticks.push((t) => {
    groups.forEach(({ group, ring, fish }, i) => {
      group.visible = !w.vault && w.near(group.position.x, group.position.z, 115)
      if (!group.visible) return
      ring.scale.setScalar(0.57 + ((t * 0.36 + i * 0.29) % 1) * 0.79)
      fish.forEach((obj, j) => {
        const a = t * 0.57 + (j * 2 * Math.PI) / 3 + i
        obj.position.set(
          Math.cos(a) * (0.55 + j * 0.13),
          0.015 + Math.sin(a * 1.6) * 0.045,
          Math.sin(a) * 0.53
        )
        obj.rotation.y = Math.atan2(-Math.sin(a) * 0.74, Math.cos(a) * 0.53)
      })
    })
    if (resident && w.near(x, z, 14)) {
      const a = t * 0.6
      resident.position.set(Math.sin(a) * 0.46, fishHeight + 0.04 * Math.cos(t), Math.cos(a) * 0.16)
      resident.rotation.y = Math.atan2(Math.cos(a) * 0.46, -Math.sin(a) * 0.16)
    }
  })

  const tip = stem.clone(),
    handle = new T.Group()
  handle.add(rod)
  rod.position.set(0.24, -0.44, -0.56)
  rod.rotation.set(-1.02, 0.12, -0.14)
  rod.add(stem)
  stem.position.y = 0.54
  stem.add(tip)
  tip.position.y = 0.59
  tip.scale.set(0.73, 1, 0.73)
  const points = new T.BufferAttribute(new Float32Array(9), 3).setUsage(T.DynamicDrawUsage)
  const line = new T.Line(
    new T.BufferGeometry().setAttribute('position', points),
    new T.LineBasicMaterial({ color: 0xecdfb8 })
  )
  line.frustumCulled = false
  const rig = new T.Group()
  rig.add(handle, bobber, line)
  rig.visible = false
  w.scene.add(rig)
  const end = bobber.position,
    start = new T.Vector3(),
    mid = new T.Vector3(),
    focus = new T.Vector3(),
    landing = new T.Vector3()
  let rail = 0
  w.cameraUpdates.push((camera) => {
    if (!rig.visible) return
    if (rail) {
      camera.position.z = rail
      camera.position.y += 0.14
    }
    // Track the retrieve, not the float's small wave oscillation.
    if (w.angling.state.stage === 'reeling') camera.lookAt(focus)
    handle.position.copy(camera.position)
    handle.quaternion.copy(camera.quaternion)
    tip.localToWorld(start.set(0, 0.6, 0))
    mid.lerpVectors(start, end, 0.48)
    mid.y -= 0.22 * (1 - w.angling.state.tension)
    points.setXYZ(0, start.x, start.y, start.z)
    points.setXYZ(1, mid.x, mid.y, mid.z)
    points.setXYZ(2, end.x, end.y, end.z)
    points.needsUpdate = true
  })
  function aim(i) {
    const p = w.player.position,
      target = schools[i]
    // Lean over the parapet without moving the player's Rapier capsule.
    // Rail centre is 2.65 m from the bridge axis. Clear the posts as well as the top bar.
    rail = i >= 2 ? -1590 + Math.sign(target.z + 1590) * 3.06 : 0
    const dx = target.x - p.x,
      dz = target.z - (rail || p.z)
    w.yaw = Math.atan2(-dx, -dz)
    w.pitch = Math.atan2(p.y + (w.avatar.eyeY ?? 1.48) - target.y, Math.hypot(dx, dz))
    if (i < 2) landing.set(Math.sign(target.x) * 2.7, target.y, 91)
    else landing.set(T.MathUtils.clamp(p.x, -256, -246), target.y, -1590 + Math.sign(dz) * 3.75)
    rig.visible = true
  }
  function animate(i, { stage, tension, remaining }) {
    stem.rotation.x = -0.16 - tension * 0.57
    tip.rotation.x = -0.12 - tension * 0.73
    focus.lerpVectors(schools[i], landing, 1 - remaining)
    end.copy(focus)
    end.x += Math.sin(w.elapsed * 2) * 0.15
    end.y += stage === 'bite' ? -0.14 : 0.018 + 0.032 * Math.cos(w.elapsed * 4)
    end.z += 0.05 * Math.sin(w.elapsed)
  }
  return { aim, display, animate, hide: () => (rig.visible = false) }
}
