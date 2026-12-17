import R from '@dimforge/rapier3d-compat'

let ready: Promise<void> | undefined
export function initPhysics() {
  return (ready ??= R.init())
}

// One immutable query scene per game per worker. Movement bodies belong to clients.
export function staticWorld(boxes: number[][], walls?: Float32Array) {
  const world = new R.World({ x: 0, y: -16, z: 0 })
  for (const [x, y, z, w, h, d, yaw = 0] of boxes) {
    world.createCollider(
      R.ColliderDesc.cuboid(w / 2, h / 2, d / 2)
        .setTranslation(x, y, z)
        .setRotation({ x: 0, y: Math.sin(yaw / 2), z: 0, w: Math.cos(yaw / 2) })
    )
  }
  if (walls) {
    const indices = Uint32Array.from({ length: walls.length / 3 }, (_, i) => i)
    world.createCollider(R.ColliderDesc.trimesh(walls, indices, R.TriMeshFlags.MERGE_DUPLICATE_VERTICES))
  }
  world.step()
  const probe = new R.Ball(0.08)
  return {
    blocked(x: number, y: number, z: number) {
      return !!world.intersectionWithShape({ x, y: y + 0.8, z }, { x: 0, y: 0, z: 0, w: 1 }, probe)
    },
    dispose() {
      world.free()
    },
  }
}
