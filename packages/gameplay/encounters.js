import * as T from 'three/webgpu'

export function place(w, model, x, z, height = 0, scale = 1) {
  const obj = model.clone()
  obj.position.set(x, height, z)
  obj.scale.multiplyScalar(scale)
  w.scene.add(obj)
  return obj
}
export function block(w, x, y, z, a, b, c, color) {
  const mesh = new T.Mesh(new T.BoxGeometry(a, b, c), new T.MeshLambertMaterial({ color }))
  mesh.position.set(x, y, z)
  w.scene.add(mesh)
  return mesh
}
export function circle(w, x, z, r, color = 0x50faff) {
  const marker = new T.Mesh(
    new T.RingGeometry(r - 0.12, r, 64),
    new T.MeshBasicMaterial({ color, side: T.DoubleSide })
  )
  marker.rotation.x = -Math.PI / 2
  marker.position.set(x, (w.elevation?.(x, z) ?? w.physics.ground(x, 0.8, z, w.floor)) + 0.12, z)
  w.scene.add(marker)
  return marker
}
export function fit(model, height) {
  const box = new T.Box3().setFromObject(model)
  model.scale.multiplyScalar(height / (box.max.y - box.min.y))
  return model
}
export function enemy(w, model, x, z, health = 3, y = 0) {
  const obj = place(w, model, x, z, y)
  const foe = { obj, health, home: obj.position.clone(), hit: 0 }
  w.enemies.push(foe)
  return foe
}
export function chase(w, foe, dt, speed, reach) {
  const p = foe.obj.position,
    d = p.distanceTo(w.player.position)
  if (!foe.obj.visible || d > reach) return
  foe.obj.lookAt(w.player.position.x, p.y, w.player.position.z)
  if (d > 1.7) {
    if (!foe.nextRoute || w.elapsed >= foe.nextRoute) {
      foe.nextRoute = w.elapsed + 0.21
      foe.goal = w.physics.compute.waypoint(p, w.player.position, w.floor)
    }
    if (!foe.goal) return
    const dir = new T.Vector3(foe.goal.x - p.x, 0, foe.goal.z - p.z)
    dir.setLength(Math.min(dir.length(), speed * dt))
    const { motion } = w.physics.move(p, dir, 'npc')
    p.x += motion.x
    p.z += motion.z
  } else w.health = Math.max(0, w.health - 5 * dt)
}
