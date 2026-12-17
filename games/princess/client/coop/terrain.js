import { span, surface, terrain } from '../terrain.js'
import { woodland } from '../scenery.js'
import { excavate } from '../quarry/mesh.js'
import { BufferAttribute, BufferGeometry } from 'three/webgpu'

// Keep Rapier's world continuous across distant encounters without moving
// the host's rendering window or allocating another scene or Zig grid.
export function encounterTerrain(w, tiles, roads, seed, batches, structures) {
  const loaded = new Map(),
    physics = w.physics,
    grid = physics.compute
  const elevation = (x, z) => surface(grid, x, z)
  const world = { elevation, physics, progress: w.progress, grove: w.grove }
  function release(id) {
    const bodies = loaded.get(id)
    if (!bodies) return
    for (const body of bodies) physics.remove(body)
    loaded.delete(id)
  }
  function acquire(id, x, z) {
    if (loaded.has(id)) return
    const lines = roads.get(id),
      bodies = []
    loaded.set(id, bodies)
    const { ground: base, water } = terrain(grid, x, z, lines)
    const { ground, walls } = excavate(id, x, z, base, w.groundDB, elevation)
    if (ground.index.count) bodies.push(physics.tile(ground))
    if (walls) bodies.push(physics.tile(walls))
    if (ground !== base) ground.dispose()
    walls?.dispose()
    base.dispose()
    water?.dispose()
    for (const { mode, offset, n } of batches.get(id) ?? []) {
      if (!mode) continue
      const shape = new BufferGeometry()
      shape.setAttribute('position', new BufferAttribute(structures.read([offset, n * 12]), 3))
      bodies.push(physics.tile(shape))
      shape.dispose()
    }
    for (const b of woodland(world, x, z, lines, null, seed).trunks) bodies.push(physics.prop(...b))
  }
  function update(fighters, animals) {
    const wanted = new Set()
    for (const { target: p } of fighters) {
      if (!animals.some((f) => f.home.distanceToSquared(p) < 55 ** 2)) continue
      // Only fetch adjacent tiles if a cast can actually cross the seam.
      for (let col = Math.floor((p.x - 52) / span); col <= Math.floor((p.x + 52) / span); col++)
        for (let row = Math.floor((p.z - 52) / span); row <= Math.floor((p.z + 52) / span); row++) {
          const id = col + ',' + row
          if (tiles.get(id)?.plants || wanted.has(id)) continue
          wanted.add(id)
          acquire(id, col * span, row * span)
        }
    }
    for (const id of loaded.keys()) if (!wanted.has(id)) release(id)
  }
  function clear() {
    for (const id of loaded.keys()) release(id)
  }
  w.clean.push(clear)
  function around(x, z, r, check) {
    const acquired = []
    try {
      for (let i = Math.floor((x - r) / span); i <= Math.floor((x + r) / span); i++)
        for (let j = Math.floor((z - r) / span); j <= Math.floor((z + r) / span); j++) {
          const id = i + ',' + j
          if (tiles.get(id)?.plants || loaded.has(id)) continue
          acquired.push(id)
          acquire(id, i * span, j * span)
        }
      return check()
    } finally {
      for (const id of acquired) release(id)
    }
  }
  return { release, update, clear, around, elevation }
}
