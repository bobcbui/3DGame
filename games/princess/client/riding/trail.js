import * as T from 'three/webgpu'
import course from '../../../../content/rules/course.json' with { type: 'json' }

export const gap = (p, q) => Math.hypot(p.x - q.x, p.z - q.z)
function segment(x, z, [ax, az], [bx, bz], radius) {
  const dx = bx - ax,
    dz = bz - az
  const t = T.MathUtils.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
  return (x - ax - dx * t) ** 2 + (z - az - dz * t) ** 2 <= radius * radius
}
export function footOnly(x, z) {
  for (const [a, b, c, d] of course.zones) if (x >= a && x < c && z >= b && z < d) return true
  const [a, b, c] = course.approach
  return segment(x, z, a, b, 5) || segment(x, z, b, c, 5) || segment(x, z, ...course.steps, 1)
}
export function flooded(w, x, y, z) {
  const [, water, , kind] = w.physics.compute.survey(x, z)
  return kind && y < water - 0.34
}
export function clue(p) {
  let nearest = null,
    best = 10
  for (const [r, path] of course.trails.entries()) {
    for (const [i, point] of path.entries()) {
      const d = Math.hypot(point[0] - p.x, point[1] - p.z)
      if (d < best) {
        nearest = { point, title: course.clues[r][i] }
        best = d
      }
    }
  }
  return nearest
}

// Trail stamps share the original meshes. Keep one draw per material per trail.
export function tracks(w, paw, hoof, shard) {
  function stamp(model, poses) {
    model.updateMatrixWorld(true)
    model.traverse((node) => {
      if (!node.isMesh) return
      const batch = new T.InstancedMesh(node.geometry, node.material, poses.length)
      poses.forEach((pose, i) =>
        batch.setMatrixAt(i, new T.Matrix4().multiplyMatrices(pose, node.matrixWorld))
      )
      w.scene.add(batch)
    })
  }
  function mark(x, z, scale, yaw, lift) {
    return new T.Matrix4()
      .makeRotationY(yaw)
      .scale(new T.Vector3().setScalar(scale))
      .setPosition(x, w.elevation(x, z) + lift, z)
  }
  for (const [r, path] of course.trails.entries()) {
    const poses = []
    for (let i = 1; i < path.length; i++) {
      const [x, z] = path[i - 1],
        dx = path[i][0] - x,
        dz = path[i][1] - z
      const len = Math.hypot(dx, dz),
        n = Math.max(2, Math.round(len / 1.45))
      for (let j = 0; j < n; j++) {
        const side = (j % 2 ? 0.13 : -0.13) / len
        poses.push(
          mark(
            x + (dx * j) / n + dz * side,
            z + (dz * j) / n - dx * side,
            r < 2 ? 1.52 : 0.33,
            Math.atan2(-dx, -dz),
            0.09
          )
        )
      }
    }
    stamp(r === 0 ? hoof : r === 1 ? paw : shard, poses)
  }
  const markers = []
  for (const [x, z] of course.practice) {
    stamp(
      paw,
      Array.from({ length: 4 }, (_, j) => mark(x + 0.36 * j, z + (j % 2) * 0.13, 1.5, 0.4, 0.07))
    )
    const ring = new T.Mesh(
      new T.RingGeometry(1.23, 1.34, 40),
      new T.MeshBasicMaterial({ color: 0x93fff1, side: T.DoubleSide })
    )
    ring.position.set(x, w.elevation(x, z) + 0.11, z)
    ring.rotation.x = -Math.PI / 2
    ring.visible = false
    markers.push(ring)
    w.scene.add(ring)
  }
  return markers
}

// Retain the rider's actual turns when possible. Offscreen travel uses the
// exported road graph because only nearby terrain has Rapier colliders.
export function recall(w, horse, roads, book, onArrival) {
  const p = w.player.position,
    h = horse.position
  const delta = new T.Vector3(),
    at = new T.Vector3()
  let calling = false,
    trail = [],
    route = [],
    closest = Infinity,
    stuck = 0,
    age = 0,
    next = 0
  function reset() {
    calling = false
    trail = [h.clone()]
    route = []
    age = stuck = next = 0
  }
  reset()
  function plan() {
    if (trail.length && gap(h, trail[0]) < 18 && gap(p, trail.at(-1)) < 12) route = trail.slice()
    else route = gap(h, p) > 26 && roads?.length ? w.physics.compute.roadPath(roads, h, p) : []
    route.push(p.clone())
    next = 0
    age = 0
    closest = Infinity
  }
  function call() {
    calling = true
    stuck = 0
    plan()
  }
  function step(dt) {
    if (!calling) {
      const d = gap(trail.at(-1), p)
      if (d > 30) trail = [p.clone()]
      else if (d > 2) {
        if (trail.length >= 3200) trail.shift()
        trail.push(p.clone())
      }
      return 0
    }
    const distance = gap(h, p)
    if (
      distance < 1.75 &&
      Math.abs(h.y - p.y) < 1.2 &&
      w.physics.clear(delta.copy(p).setY(p.y + 0.88), h)
    ) {
      reset()
      onArrival()
      return 0
    }
    age += dt
    if (gap(route.at(-1), p) > 4 && age > 1.2) plan()
    while (route.length > 1 && gap(h, route[0]) < 1.15) {
      route.shift()
      closest = Infinity
      next = 0
    }
    const dest = route[0]
    // Turning in place against an impassable bank is movement, but isn't progress.
    const remaining = gap(h, dest)
    if (remaining + 0.15 < closest) {
      closest = remaining
      stuck = 0
    } else if ((stuck += dt) > 3) {
      reset()
      book.message('栗子停在障碍物前，移到空旷处可再次吹哨')
      return 0
    }
    const near = distance < 96
    const speed = Math.min(9, 3 + distance * 0.35)
    if (near && gap(h, dest) > 2 && (!next || w.elapsed >= next)) {
      next = w.elapsed + 0.24
      const waypoint = w.physics.compute.waypoint(h, dest, w.floor) ?? dest
      at.set(waypoint.x, 0, waypoint.z)
    }
    const goal = near && gap(h, dest) > 2 && gap(at, h) > 0.1 ? at : dest
    const yaw = Math.atan2(goal.x - h.x, goal.z - h.z)
    const stride = Math.min(gap(goal, h), speed * dt)
    for (const turn of [0, 0.55, -0.55, 1.08, -1.08, 1.52, -1.52]) {
      const facing = yaw + turn
      delta.set(Math.sin(facing) * stride, 0, Math.cos(facing) * stride)
      const motion = near ? w.physics.move(h, delta, 'horse').motion : delta
      if (Math.hypot(motion.x, motion.z) < stride * 0.48) continue
      const x = h.x + motion.x,
        z = h.z + motion.z
      if (footOnly(x, z)) continue
      const ground = w.elevation(x, z)
      const y = near ? w.physics.ground(x, h.y + 0.3, z, ground) : ground
      if (Math.abs(y - h.y) > 1.25 || flooded(w, x, y, z)) continue
      const diff = facing - horse.rotation.y
      horse.rotation.y += Math.atan2(Math.sin(diff), Math.cos(diff)) * (1 - Math.exp(-8 * dt))
      h.set(x, y, z)
      if (stride > 0.0001) return speed
    }
    return 0
  }
  return {
    reset,
    call,
    step,
    get calling() {
      return calling
    },
  }
}
