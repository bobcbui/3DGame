import { meadow } from './meadow.js'
import { grove } from './grove.js'
import { encounterTerrain } from './coop/terrain.js'
import { circuit } from './garage/circuit.js'
import { approach } from '../shared/garage/records.mjs'
import { cells } from './quarry/cells.js'
import { blockPaint, excavate } from './quarry/mesh.js'
import { timber } from './timber.js'
import { quayRoad, shortcut, valleyRoad } from '../shared/courier/orders.mjs'
import * as T from 'three/webgpu'
import { archive } from '@niumaverse/engine/assets/assets.js'
import { paintedLand, terrain, waterMaterial, surface, indexRoads, tileId, span } from './terrain.js'
import { scenery, woodland, clearSight } from './scenery.js'

export const castle = [-142, 168]
export const castleYaw = -Math.PI + Math.atan2(14, 20.5)
export async function landscape(w) {
  const [survey, atlas, layout, structures, grass, trail, plants] = await Promise.all([
    archive('terrain/survey.gzdata'),
    fetch('./data/tables/atlas.json').then((r) => r.json()),
    fetch('./data/tables/scenery.json').then((r) => r.json()),
    archive('terrain/structures.gzdata'),
    paintedLand('meadow_turf', 0.061),
    paintedLand('trail_earth', 0.315),
    archive('terrain/grove.gzdata'),
  ])
  const grid = w.physics.compute
  grid.loadSurvey(survey.payload(), survey.meta.tiles)
  return startLandscape(w, survey.meta, atlas, layout, undefined, structures, grass, trail, plants)
}

export async function startLandscape(w, meta, atlas, layout, load, structures, grass, trail, plants) {
  const grid = w.physics.compute
  w.floor = -130
  w.scene.fog = new T.Fog(0xbbdef3, 95, 385)
  w.elevation = (x, z) => (w.vault ? w.floor : surface(grid, x, z))
  w.atlas = { ...atlas, camps: meta.camps, tracks: meta.tracks, villages: meta.villages }
  const roads = indexRoads([...meta.roads, quayRoad, shortcut, approach, circuit])
  w.valleyRoad = valleyRoad(meta.roads, meta.camps[1])
  w.roadTiles = roads
  // focus() clears Zig's local grid. Keep the original world vertices of
  // permanent walkable meshes so re-indexing a mine cannot erase the castle.
  const permanent = []
  let indexChanged = true
  w.fixedSurface = (obj) => {
    const batches = []
    grid.solid(obj, (vertices) => {
      w.physics.insert(vertices, false)
      batches.push(vertices)
    })
    indexChanged = true
    permanent.push({ bounds: new T.Box3().setFromObject(obj), batches })
    w.reindex()
  }
  if (plants) {
    w.grove = grove(plants)
    w.clean.push(w.grove.dispose)
  }
  const decor = await scenery(w, meta, layout, load)
  const land = new T.MeshLambertMaterial({ vertexColors: true }),
    sea = waterMaterial(w.sunCycle?.water)
  const tiles = new Map()
  const paint = blockPaint()
  const labels = new WeakMap()
  const lamps = []
  const groundDB = (w.groundDB = cells(w, w.progress.seed ?? meta.seed, rebuild))
  const resetGrass = plants ? meadow(w, plants, tiles, grass, trail) : null
  function solid(tile) {
    if (!tile.surface && tile.ground.index.count) {
      tile.surface = w.physics.tile(tile.ground)
      labels.set(tile.surface, 'ground')
    }
    if (tile.blocks) {
      tile.wall = w.physics.tile(tile.blocks.geometry)
      labels.set(tile.wall, 'blocks')
    }
  }
  function removeFloor(tile) {
    for (const body of [tile.surface, tile.wall]) if (body) w.physics.remove(body)
    tile.surface = tile.wall = null
  }
  function patch(tile, existing) {
    const { col, row, base, root } = tile
    const x = col * span,
      z = row * span
    const { ground, walls, lights } = excavate(tileId(x, z), x, z, base, groundDB, w.elevation, existing)
    if (tile.ground && tile.ground !== ground && tile.ground !== base) tile.ground.dispose()
    tile.ground = tile.mesh.geometry = ground
    tile.lights = lights
    if (tile.blocks) {
      tile.blocks.geometry.dispose()
      tile.blocks.removeFromParent()
      tile.blocks = null
    }
    if (walls) {
      tile.blocks = new T.Mesh(walls, paint)
      root.add(tile.blocks)
    }
  }
  // Rebuild only affected floor and voxel meshes, keeping plants, water,
  // village decoration and their Rapier handles alive across edits.
  function rebuild(dirty, newCuts) {
    for (const id of dirty) {
      const tile = tiles.get(id)
      if (!tile) continue
      if (newCuts.has(id)) {
        removeFloor(tile)
        patch(tile)
      } else {
        if (tile.wall) w.physics.remove(tile.wall)
        tile.wall = null
        patch(tile, tile.ground)
      }
      if (tile.plants) solid(tile)
    }
    w.reindex()
    w.stream(w.player.position.x, w.player.position.z)
  }
  w.groundKind = (body) => labels.get(body)
  w.ticks.push(() => {
    const p = w.player.position
    const near = []
    if (!w.vault)
      for (const tile of tiles.values())
        for (const v of tile.lights ?? []) {
          if (p.distanceToSquared(v) < 25 * 25) near.push(v)
        }
    near.sort((a, b) => p.distanceToSquared(a) - p.distanceToSquared(b))
    const count = Math.min(3, near.length)
    while (lamps.length < count) {
      const light = new T.PointLight(0xffb656, 6, 5)
      w.scene.add(light)
      lamps.push(light)
    }
    for (const [i, light] of lamps.entries()) {
      light.intensity = i < count ? 6 : 0
      if (i < count) light.position.copy(near[i])
    }
  })
  const lookup = Array.from(
    { length: 256 },
    (_, i) => new T.Color().setRGB(i / 255, 0, 0, T.SRGBColorSpace).r
  )
  const batches = new Map()
  for (const [col, row, mode, offset, n] of structures?.meta ?? []) {
    const id = col + ',' + row
    if (!batches.has(id)) batches.set(id, [])
    batches.get(id).push({ mode, offset, n })
  }
  w.encounters = encounterTerrain(w, tiles, roads, w.progress.seed ?? meta.seed, batches, structures)
  function details(id, root) {
    const meshes = []
    for (const { mode, offset, n } of batches.get(id) ?? []) {
      const g = new T.BufferGeometry()
      const positions = structures.read([offset, n * 12])
      const colors = structures.read([offset + n * 12, n * 3], Uint8Array)
      const rgb = new Float32Array(colors.length)
      for (let i = 0; i < colors.length; i++) rgb[i] = lookup[colors[i]]
      g.setAttribute('position', new T.BufferAttribute(positions, 3))
      g.setAttribute('color', new T.BufferAttribute(rgb, 3))
      g.computeVertexNormals()
      root.add(new T.Mesh(g, mode === 2 && trail ? trail : land))
      meshes.push({ g, mode })
    }
    return meshes
  }
  function release(tile) {
    removeFloor(tile)
    for (const body of tile.bodies) w.physics.remove(body)
    tile.bodies = []
    tile.plants?.removeFromParent()
    tile.plants?.children.forEach((batch) => batch.dispose?.())
    tile.plants = null
    tile.far = undefined
    tile.stems = null
  }
  function drop(tile) {
    release(tile)
    tile.root.removeFromParent()
    if (tile.ground !== tile.base) tile.ground.dispose()
    tile.base.dispose()
    tile.blocks?.geometry.dispose()
    tile.water?.dispose()
    for (const { g } of tile.details) g.dispose()
  }
  // Tile vertices are already in world space. Reuse their packed triangles
  // until an edit actually replaces the geometry.
  const indexed = new WeakMap()
  function indexMesh(mesh) {
    let data = indexed.get(mesh.geometry)
    if (!data)
      grid.geometry(mesh.geometry, mesh.matrix, (triangles) => {
        data = triangles
        indexed.set(mesh.geometry, data)
      })
    grid.insert(data)
  }
  function refresh(cx, cz) {
    for (const [id, tile] of tiles) {
      const distance = Math.max(Math.abs(cx - tile.col), Math.abs(cz - tile.row))
      if (distance > 3) {
        drop(tile)
        tiles.delete(id)
      } else if (distance > 1 && tile.plants) release(tile)
    }
    const eyeX = cx * span + span / 2,
      eyeZ = cz * span + span / 2
    if (indexChanged || !grid.rewindGrid(eyeX, eyeZ)) {
      grid.focus(eyeX, eyeZ)
      for (const { bounds, batches } of permanent) {
        if (
          bounds.max.x < eyeX - 192 ||
          bounds.min.x > eyeX + 192 ||
          bounds.max.z < eyeZ - 192 ||
          bounds.min.z > eyeZ + 192
        )
          continue
        for (const batch of batches) grid.insert(batch)
      }
      for (const box of layout.boxes)
        if (Math.abs(box[0] - eyeX) < 192 && Math.abs(box[2] - eyeZ) < 192) grid.box(...box)
      grid.checkpoint()
      indexChanged = false
    }
    for (const box of w.homeBoxes ?? [])
      if (Math.abs(box[0] - eyeX) < 192 && Math.abs(box[2] - eyeZ) < 192) grid.box(...box)
    for (let row = cz - 3; row <= cz + 3; row++)
      for (let col = cx - 3; col <= cx + 3; col++) {
        const x = col * span,
          z = row * span,
          id = tileId(x, z)
        let tile = tiles.get(id)
        const lines = roads.get(id)
        if (!tile) {
          const { ground, water } = terrain(grid, x, z, lines)
          const root = new T.Group()
          const mesh = new T.Mesh(ground, grass ?? land)
          root.add(mesh)
          if (water) root.add(new T.Mesh(water, sea))
          w.scene.add(root)
          tile = { col, row, root, mesh, base: ground, water, details: details(id, root), bodies: [] }
          patch(tile)
          tiles.set(id, tile)
        }
        if (Math.max(Math.abs(col - cx), Math.abs(row - cz)) > 1) continue
        if (!tile.plants) {
          w.encounters.release(id)
          const { group, trunks, stems } = woodland(
            w,
            x,
            z,
            lines,
            decor.trees,
            w.progress.seed ?? meta.seed
          )
          tile.root.add(group)
          tile.plants = group
          tile.trunks = trunks
          tile.stems = stems
          solid(tile)
          for (const { g, mode } of tile.details) if (mode) tile.bodies.push(w.physics.tile(g))
          const roots = new Map(stems.map((t) => [t.shape, t]))
          for (const b of trunks) {
            const body = w.physics.prop(...b)
            tile.bodies.push(body)
            if (roots.has(b)) labels.set(body, roots.get(b))
          }
        }
        indexMesh(tile.mesh)
        if (tile.blocks) indexMesh(tile.blocks)
        for (const b of tile.trunks) grid.box(...b)
      }
  }
  let active = '',
    neighborhood = '',
    ready
  w.reindex = () => {
    resetGrass?.()
    active = ''
  }
  w.stream = (x, z) => {
    if (w.vault) {
      active = ''
      w.water = undefined
      return
    }
    const id = tileId(x, z)
    if (id !== active) {
      active = id
      refresh(Math.floor(x / span), Math.floor(z / span))
    }
    const area = tileId(x * 3, z * 3)
    if (area !== neighborhood) {
      neighborhood = area
      ready = decor.update(x, z)
      ready.catch((error) => {
        console.error(error)
        w.loadError = error
      })
    }
    const [, water, , kind] = grid.survey(x, z)
    w.water = kind ? water : undefined
    return ready
  }
  w.clean.push(() => {
    for (const tile of tiles.values()) drop(tile)
    tiles.clear()
    paint.dispose()
    land.dispose()
    sea.dispose()
    grass?.dispose()
    trail?.dispose()
  })
  w.sight = (camera) => clearSight(tiles, camera, w.player.position)
  w.woodland = timber(w, tiles, (x, z) => {
    const tile = tiles.get(tileId(x, z))
    if (tile) release(tile)
    w.reindex()
    w.stream(w.player.position.x, w.player.position.z)
  })
  w.pitch = -0.145
  await w.stream(...castle)
  w.spawn(...castle)
  w.yaw = castleYaw
  w.player.rotation.y = w.yaw
}
