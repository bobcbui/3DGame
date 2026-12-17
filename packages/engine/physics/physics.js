import R from '@dimforge/rapier3d-compat'

let initialized
const exclude = R.QueryFilterFlags.EXCLUDE_SENSORS
const identity = { x: 0, y: 0, z: 0, w: 1 }
const down = { x: 0, y: -1, z: 0 }

// Each game owns one Rapier world. The fixed geometry also supplies Zig's navigation grid.
export async function simulation(compute, settings = {}, eyeY = 1.48) {
  await (initialized ??= R.init())
  const nav = settings.navigation
  compute.reset(1)
  const world = new R.World({ x: 0, y: -16, z: 0 })
  const controller = world.createCharacterController(0.016)
  controller.enableAutostep(0.34, 0.16, false)
  controller.enableSnapToGround(0.26)
  controller.setMaxSlopeClimbAngle(Math.PI * 0.27)
  controller.setMinSlopeSlideAngle(Math.PI * 0.29)
  const halfHeight = Math.min(0.98, Math.max(0.73, (eyeY + 0.1) / 2))
  const shapes = {
    walk: [R.ColliderDesc.capsule(halfHeight - 0.24, 0.24), halfHeight],
    fuselage: [R.ColliderDesc.cuboid(0.61, 0.61, 4.5), 0.02],
    wings: [R.ColliderDesc.cuboid(5.175, 0.14, 0.71), 1.1],
    car: [R.ColliderDesc.cuboid(0.83, 0.55, 1.84), 0.56],
    boat: [R.ColliderDesc.cuboid(0.84, 0.39, 1.94), 0.47],
    npc: [R.ColliderDesc.capsule(0.35, 0.21), 0.56],
  }
  if (settings.crouch) shapes.crouch = [R.ColliderDesc.capsule(halfHeight - 0.41, 0.24), halfHeight - 0.17]
  if (settings.tank) shapes.tank = [R.ColliderDesc.cylinder(1.1, 2.35), 1.1]
  if (settings.kart) shapes.kart = [R.ColliderDesc.cuboid(1.06, 0.65, 1.72), 0.66]
  if (settings.horse) shapes.horse = [R.ColliderDesc.capsule(0.865, 0.46), 1.35]
  for (const s of Object.values(shapes)) s[0] = world.createCollider(s[0].setSensor(true))
  let dirty = true,
    plane
  function fixed(desc) {
    dirty = true
    return world.createCollider(desc)
  }
  function box(x, y, z, w, h, d, yaw = 0) {
    const collider = prop(x, y, z, w, h, d, yaw)
    if (nav) compute.box(x, y, z, w, h, d, yaw)
    return collider
  }
  // Switchable barriers are handled by Rapier only. The static navigation grid
  // stays traversable after a gate opens or breaks.
  function barrier(x, y, z, width, height, depth) {
    const wall = fixed(R.ColliderDesc.cuboid(width / 2, height / 2, depth / 2).setTranslation(x, y, z))
    return (enabled) => {
      if (wall.isEnabled() === enabled) return
      wall.setEnabled(enabled)
      dirty = true
    }
  }
  function insert(vertices, indexNavigation = true) {
    if (!vertices.length) return
    const indices = new Uint32Array(vertices.length / 3)
    for (let i = 0; i < indices.length; i++) indices[i] = i
    fixed(
      R.ColliderDesc.trimesh(
        vertices,
        indices,
        R.TriMeshFlags.FIX_INTERNAL_EDGES | R.TriMeshFlags.MERGE_DUPLICATE_VERTICES
      )
    )
    if (nav && indexNavigation) compute.insert(vertices)
  }
  // Streamed meshes already have indexed world-space vertices. Keep only
  // nearby tiles in the broad phase and release their colliders on eviction.
  function tile(geometry) {
    const vertices = geometry.attributes.position.array
    const indices = geometry.index
      ? Uint32Array.from(geometry.index.array)
      : Uint32Array.from({ length: vertices.length / 3 }, (_, i) => i)
    return fixed(
      R.ColliderDesc.trimesh(
        vertices,
        indices,
        R.TriMeshFlags.FIX_INTERNAL_EDGES | R.TriMeshFlags.MERGE_DUPLICATE_VERTICES
      )
    )
  }
  function remove(collider) {
    world.removeCollider(collider, false)
    dirty = true
  }
  function rotation(yaw, pitch = 0) {
    const a = Math.sin(yaw / 2),
      b = Math.cos(yaw / 2),
      c = Math.sin(pitch / 2),
      d = Math.cos(pitch / 2)
    return { x: b * c, y: a * d, z: -a * c, w: b * d }
  }
  function vacant(x, y, z, w, h, d, yaw = 0, ignore) {
    sync()
    return !world.intersectionWithShape(
      { x, y, z },
      rotation(yaw),
      new R.Cuboid(w / 2, h / 2, d / 2),
      exclude,
      undefined,
      undefined,
      undefined,
      ignore?.length ? (c) => !ignore.includes(c) : undefined
    )
  }
  function prop(x, y, z, w, h, d, yaw = 0, pitch = 0) {
    return fixed(
      R.ColliderDesc.cuboid(w / 2, h / 2, d / 2)
        .setTranslation(x, y, z)
        .setRotation(rotation(yaw, pitch))
    )
  }
  function sync() {
    if (dirty) {
      world.step()
      dirty = false
    }
  }
  function start(floor) {
    if (!plane) {
      plane = fixed(new R.ColliderDesc(new R.HalfSpace({ x: 0, y: 1, z: 0 })).setTranslation(0, floor, 0))
    } else if (plane.translation().y !== floor) {
      plane.setTranslation({ x: 0, y: floor, z: 0 })
      dirty = true
    }
    sync()
  }
  function ground(x, y, z, fallback) {
    sync()
    const ray = new R.Ray({ x, y: y + 0.35, z }, down)
    const hit = world.castRay(ray, 100, false, exclude)
    return hit ? ray.origin.y - hit.timeOfImpact : fallback
  }
  function move(position, delta, kind = 'walk', yaw = 0) {
    sync()
    const [collider, offset] = shapes[kind]
    collider.setTranslation({ x: position.x, y: position.y + offset, z: position.z })
    if (!['walk', 'crouch', 'npc', 'horse'].includes(kind))
      collider.setRotation({ x: 0, y: Math.sin(yaw * 0.5), z: 0, w: Math.cos(yaw * 0.5) })
    const flying = kind === 'fuselage' || kind === 'wings'
    if (flying) {
      controller.disableSnapToGround()
      controller.disableAutostep()
    }
    controller.computeColliderMovement(collider, delta, exclude)
    if (flying) {
      controller.enableSnapToGround(0.26)
      controller.enableAutostep(0.34, 0.16, false)
    }
    return { motion: controller.computedMovement(), grounded: controller.computedGrounded() }
  }

  // Parked vehicles share each game's collision world. While driving, the
  // controller sweeps the matching shape and the parked collider is disabled.
  const parked = new Map()
  function vehicle(obj) {
    if (parked.has(obj)) return
    const body = world.createRigidBody(
      R.RigidBodyDesc.kinematicPositionBased()
        .setTranslation(...obj.position.toArray())
        .setRotation(obj.quaternion)
    )
    const kind = obj.userData?.vehicle || 'car'
    const pieces = kind === 'plane' ? ['fuselage', 'wings'] : [kind]
    if (kind === 'truck')
      world.createCollider(R.ColliderDesc.cuboid(1.18, 1.52, 4.1).setTranslation(0, 1.53, 0), body)
    else
      for (const piece of pieces) {
        const [probe, y] = shapes[piece]
        world.createCollider(new R.ColliderDesc(probe.shape).setTranslation(0, y, 0), body)
      }
    parked.set(obj, body)
    dirty = true
    return body
  }
  function removeVehicle(obj) {
    const body = parked.get(obj)
    if (!body) return
    parked.delete(obj)
    world.removeRigidBody(body)
    dirty = true
  }
  function board(obj) {
    vehicle(obj)
    parked.get(obj).setEnabled(false)
    dirty = true
  }
  function placeVehicle(obj) {
    vehicle(obj)
    const body = parked.get(obj)
    body.setTranslation(obj.position, true)
    body.setRotation(obj.quaternion, true)
    body.setEnabled(true)
    dirty = true
  }
  function dismount(obj, floor) {
    sync()
    const { x, y, z } = obj.position,
      a = obj.rotation.y
    for (const [r, d] of obj.userData?.vehicle === 'plane'
      ? [
          [1.77, 2],
          [-1.77, 2],
          [5.8, 0],
          [-5.8, 0],
        ]
      : [
          [1.55, 0],
          [-1.55, 0],
          [0, 2.6],
          [0, -2.6],
        ]) {
      const tx = x + r * Math.cos(a) + d * Math.sin(a),
        tz = z - r * Math.sin(a) + d * Math.cos(a)
      const ty = ground(tx, y + 0.18, tz, floor)
      const center = { x: tx, y: ty + shapes.walk[1] + 0.045, z: tz }
      if (world.intersectionWithShape(center, identity, shapes.walk[0].shape, exclude)) continue
      placeVehicle(obj)
      return { x: tx, y: ty + 0.045, z: tz }
    }
    return null
  }
  function advance(dt) {
    if (dt <= 0) return
    world.timestep = dt
    world.step()
    dirty = false
  }
  function pick(origin, dir, range) {
    sync()
    const ray = new R.Ray(origin, dir)
    const hit = world.castRayAndGetNormal(ray, range, true, exclude)
    if (!hit) return
    return {
      collider: hit.collider,
      point: ray.pointAt(hit.timeOfImpact),
      normal: hit.normal,
      distance: hit.timeOfImpact,
    }
  }
  function clear(from, to) {
    sync()
    const dir = { x: to.x - from.x, y: to.y + 0.55 - from.y, z: to.z - from.z }
    return !world.castRay(new R.Ray(from, dir), 0.985, true, exclude)
  }
  const camera = new R.Ball(0.13)
  function distance(aim, dir, range) {
    sync()
    const hit = world.castShape(aim, identity, dir, camera, 0, range, true, exclude)
    return hit ? Math.max(0.08, hit.time_of_impact - 0.04) : range
  }
  return {
    box,
    tile,
    remove,
    prop,
    barrier,
    insert,
    solid: (obj) => compute.solid(obj, insert),
    geometry: (g, m) => compute.geometry(g, m, insert),
    start,
    ground,
    vacant,
    canStand(x, y, z, kind = 'walk') {
      sync()
      const [shape, height] = shapes[kind]
      return !world.intersectionWithShape({ x, y: y + height + 0.09, z }, identity, shape.shape, exclude)
    },
    move,
    distance,
    clear,
    pick,
    compute,
    vehicle,
    removeVehicle,
    board,
    placeVehicle,
    dismount,
    advance,
    size: () => world.colliders.len(),
    destroy: () => world.free(),
  }
}
