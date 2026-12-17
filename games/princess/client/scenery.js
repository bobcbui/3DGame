import { cableClearance } from './transit/routes.js'
import { gateTrees, maturity, stemKey } from './timber.js'
import * as T from 'three/webgpu'
import { glb, dispose } from '@niumaverse/engine/assets/assets.js'
import { quayRoad, shortcut } from '../shared/courier/orders.mjs'
import { tileId, roadDistance, span, indexRoads } from './terrain.js'

const permanentSurfaces = new Set(['lakeside_castle', 'lakeside_ashlar_bridge', 'royal_stable'])
const flora = [
  'atlas_woodland_birch',
  'atlas_winter_snow_fir',
  'atlas_frontier_oasis_palm',
  'atlas_woodland_erratic',
  'lakeside_round_oak',
]
const highDetail = /rosebed|round_oak|terrace_oak|cherry|_lamp$|lantern$|_ivy/
function transform([x, y, z, ...basis]) {
  const m = new T.Matrix4()
  m.fromArray([...basis.slice(0, 3), 0, ...basis.slice(3, 6), 0, ...basis.slice(6), 0, x, y, z, 1])
  return m
}
// The old placements predate the freight roads. Move overlapping props to
// the nearest shoulder before deriving both their render and collision data.
const freight = indexRoads([quayRoad, shortcut])
function roadside(id, row, elevation) {
  const [x, , z] = row
  const lines = freight.get(tileId(x, z))
  if (!/cherry|_palm|_lamp$|rosebed/.test(id) || roadDistance(lines, x, z) >= 3) return row
  for (let d = 1; d <= 5; d++) {
    for (let i = 0; i < 12; i++) {
      const a = x + d * Math.cos((i * Math.PI) / 6),
        b = z + d * Math.sin((i * Math.PI) / 6)
      if (roadDistance(lines, a, b) >= 3.8) return [a, elevation(a, b), b, ...row.slice(3)]
    }
  }
  return row
}
function modelsFor(meta, layout, elevation) {
  const entries = []
  const boxes = layout.boxes
  for (const [id, placements] of Object.entries(layout.placements)) {
    if (['Rosewatch_Adventurer', 'Victoria_Rubin'].includes(id)) continue
    for (const original of placements) {
      const row = roadside(id, original, elevation)
      const [x, y, z] = row
      entries.push({ id, x, z, m: transform(row) })
      if (id === 'lakeside_lamp') boxes.push([x, y + 1.32, z, 0.35, 2.64, 0.35, 0])
      if (/cherry|_oak$|_birch|_palm|_maple/.test(id)) boxes.push([x, y + 1.85, z, 0.68, 3.7, 0.68, 0])
    }
  }
  for (const v of meta.villages)
    for (const [id, x, z, yaw, a, b] of v.houses) {
      const y = elevation(x, z)
      const m = new T.Matrix4()
        .makeRotationY(yaw)
        .scale(new T.Vector3().setScalar(1.064))
        .setPosition(x, y, z)
      entries.push({ id, x, z, m })
      boxes.push([x, y + 2.15, z, a * 1.8, 4.3, b * 1.75, yaw])
    }
  return entries
}
export async function scenery(w, meta, layout, load = glb) {
  const entries = modelsFor(meta, layout, w.elevation)
  const cache = new Map()
  let ended = false
  function asset(id) {
    if (!cache.has(id)) {
      cache.set(
        id,
        load(id).then((obj) => {
          if (ended) dispose(obj)
          else w.sunCycle?.bindGlass(obj)
          return obj
        })
      )
    }
    return cache.get(id)
  }
  for (const b of layout.boxes) w.physics.prop(...b)
  w.buildings = layout.boxes
  // The castle has walkable steps, arches and an upper gallery.
  // Use the source triangles there, including its authored half-turn.
  async function mount(e) {
    const model = await asset(e.id)
    if (ended || !e.near) return
    const obj = model.clone()
    obj.applyMatrix4(e.m)
    // The gallery slab was coplanar with the surveyed lawn.
    if (e.id === 'lakeside_gallery') obj.position.y += 0.045
    w.scene.add(obj)
    e.node = obj
    if (e.id === 'lakeside_castle') w.sunCycle?.mountCastle(obj)
    if (/_(lamp|lantern)$/.test(e.id)) w.sunCycle?.mountLamp(obj)
    if (e.id === 'lakeside_sparring_post') w.post = obj
    if (permanentSurfaces.has(e.id)) w.fixedSurface(obj)
  }
  const trees = await Promise.all((w.grove ? flora.slice(0, 4) : flora).map(asset))
  if (w.grove) trees.push(...w.grove.models)
  function update(x, z) {
    const pending = []
    for (const e of entries) {
      const d = Math.hypot(e.x - x, e.z - z)
      const permanent = permanentSurfaces.has(e.id)
      if (permanent || d < (highDetail.test(e.id) ? 112 : 280)) {
        if (!e.near) {
          e.near = true
          e.task = mount(e)
        }
        pending.push(e.task)
      } else if (e.near && d > (highDetail.test(e.id) ? 155 : 340)) {
        e.near = false
        w.sunCycle?.unmountLamp(e.node)
        e.node?.removeFromParent()
        if (w.post === e.node) w.post = null
        e.node = null
      }
    }
    return Promise.all(pending)
  }
  w.clean.push(() => {
    ended = true
    for (const e of entries) e.node?.removeFromParent()
    for (const task of cache.values()) task.then((obj) => dispose(obj)).catch(() => {})
    cache.clear()
  })
  return { trees, update }
}

// Group repeated plants by source surface, sharing their original materials.
export function woodland(w, x, z, lines, models, seed) {
  let state = (Math.imul(x, 2467) ^ Math.imul(z, 7699) ^ seed) >>> 0
  const next = () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return state / 4294967296
  }
  const matrices = models?.map(() => [])
  const canopies = models?.map(() => [])
  const group = models && new T.Group(),
    trunks = []
  const stems = []
  const { removed, planted } = w.progress.trees
  function grow(key, px, pz, id, scale, angle, born, stamp) {
    if (removed[key]) return
    const y = w.elevation(px, pz)
    const matrix = stamp ? transform([px, y - 0.09, pz, ...stamp.basis]) : null
    if (stamp?.kind === 'bush') {
      matrices?.[id].push(matrix)
      return
    }
    const young = born && Date.now() - born < maturity
    const r = stamp
      ? T.MathUtils.clamp(0.32 * scale, 0.32, 1.1)
      : Math.max(0.32, (id === 4 ? 0.52 : 0.32) * scale)
    const h = stamp ? T.MathUtils.clamp(stamp.height * 0.45, 2, 4.5) : 2.8 * scale
    const shape = [px, y + h * 0.5, pz, 2 * r, h, 2 * r, 0]
    if (!young) trunks.push(shape)
    if (!models) return
    const t = { x: px, z: pz, y, key, angle, scale, born, stamp, source: models[id] }
    stems.push(t)
    if (young) {
      const node = (t.young = new T.Group())
      node.add(models[id].clone())
      node.position.set(px, y - 0.04, pz)
      node.rotation.y = angle
      node.scale.setScalar(0.19 + 0.81 * T.MathUtils.smoothstep(Date.now() - born, 0, maturity))
      group.add(node)
      return
    }
    t.index = matrices[id].length
    t.crown = canopies[id]
    matrices[id].push(
      matrix ??
        new T.Matrix4()
          .makeRotationY(angle)
          .scale(new T.Vector3().setScalar(scale))
          .setPosition(px, y - 0.13, pz)
    )
    t.shape = shape
  }
  const here = (px, pz) => px >= x && px < x + span && pz >= z && pz < z + span
  for (const [px, pz, scale] of gateTrees)
    if (here(px, pz)) grow(stemKey('oak', px, pz), px, pz, 4, scale, px)
  for (const [key, [px, pz, born]] of Object.entries(planted))
    if (here(px, pz)) grow(key, px, pz, 4, 1, px + pz, born)
  const saplings = Object.values(planted)
  const placed = w.grove?.placements.get(tileId(x, z)) ?? []
  for (const item of placed) {
    const { x: px, z: pz, kind, id, scale, angle } = item
    // Keep the lakeside construction plot and pre-migration saves usable.
    if (Math.hypot(px + 153, pz - 171) < 3 || roadDistance(freight.get(tileId(x, z)), px, pz) < 3) continue
    if (
      w.progress.home?.some((r) => Math.hypot(px - r.x, pz - r.z) < 2.4) ||
      saplings.some(([u, v]) => Math.hypot(px - u, pz - v) < 3.2)
    )
      continue
    grow(stemKey(kind, px, pz), px, pz, id, scale, angle, undefined, item)
  }
  for (let i = 0; i < 15; i++) {
    const px = x + next() * span,
      pz = z + next() * span
    const [, water, region, kind] = w.physics.compute.survey(px, pz)
    if (
      cableClearance(px, pz) ||
      Math.hypot(px + 128, pz - 194) < 45 ||
      Math.hypot(px, pz) < 85 ||
      roadDistance(lines, px, pz) < 5
    )
      continue
    const y = w.elevation(px, pz)
    if ((kind && water > y - 0.7) || Math.abs(w.elevation(px + 2, pz) - y) > 1.8) continue
    const rock = next() < 0.28
    const id = rock ? 3 : region === 8 ? 1 : region === 9 ? 2 : 0
    const scale = rock ? 0.57 + next() * 0.6 : 0.68 + next() * 0.45
    const angle = next() * Math.PI * 2
    if (!rock) {
      const species = w.grove && id === 0 && i % 4 !== 0 ? (region === 1 || i % 5 === 1 ? 5 : 4) : id
      grow(stemKey(['birch', 'fir', 'palm'][id], px, pz), px, pz, species, scale, angle)
      continue
    }
    const m = new T.Matrix4()
      .makeRotationY(angle)
      .scale(new T.Vector3().setScalar(scale))
      .setPosition(px, y - 0.13, pz)
    matrices?.[id].push(m)
    const size = 1.18
    const h = 1.24 * scale
    trunks.push([px, y + h / 2, pz, size * scale, h, size * scale, 0])
  }
  if (!models) return { trunks }
  for (const [i, model] of models.entries()) {
    const poses = matrices[i]
    if (!poses.length) continue
    model.updateMatrixWorld(true)
    model.traverse((node) => {
      if (!node.isMesh) return
      const batch = new T.InstancedMesh(node.geometry, node.material, poses.length)
      poses.forEach((m, j) => batch.setMatrixAt(j, new T.Matrix4().multiplyMatrices(m, node.matrixWorld)))
      if (/leaf|needles|snow|feather|crown|foliage/i.test(node.material?.name)) canopies[i].push(batch)
      if (node.geometry.userData.distant || node.material.name === 'LeafSprigs')
        batch.userData.nearGeometry = node.geometry
      group.add(batch)
    })
  }
  return { group, trunks, stems }
}

function updateDetail(tile, player) {
  const d = Math.hypot(
    Math.max(0, Math.abs(player.x - (tile.col + 0.5) * span) - span / 2),
    Math.max(0, Math.abs(player.z - (tile.row + 0.5) * span) - span / 2)
  )
  const far = d > (tile.far ? 48 : 54)
  if (far !== tile.far) {
    tile.far = far
    for (const batch of tile.plants.children) {
      const near = batch.userData.nearGeometry
      if (!near) continue
      if (near.userData.distant) batch.geometry = far ? near.userData.distant : near
      else batch.visible = !far
    }
  }
}

// Occlusion is camera-only. Keep the trunk, labels and Rapier body in place.
// Only change an individual crown's instance matrix when the sightline crosses it.
const hiddenCrown = new T.Matrix4().makeScale(0.001, 0.001, 0.001)
export function clearSight(tiles, camera, player) {
  const dx = camera.x - player.x,
    dz = camera.z - player.z,
    d2 = dx * dx + dz * dz
  for (const tile of tiles.values()) {
    if (!tile.stems) continue
    if (tile.plants) updateDetail(tile, player)
    for (const tree of tile.stems) {
      if (!tree.crown?.length) continue
      const x = tree.x - player.x,
        z = tree.z - player.z
      const t = d2 > 0.01 ? Math.min(1, (x * dx + z * dz) / d2) : 0
      const radius = 2.65 * tree.scale + (tree.hidden ? 0.4 : 0)
      const y = player.y + 1.3 + (camera.y - player.y - 1.3) * t - tree.y
      const hide =
        t > 0 &&
        (x - dx * t) ** 2 + (z - dz * t) ** 2 < radius ** 2 &&
        y > 1.35 * tree.scale &&
        y < 8 * tree.scale
      if (hide === !!tree.hidden) continue
      tree.hidden = hide
      tree.original ??= tree.crown.map((mesh) => {
        const matrix = new T.Matrix4()
        mesh.getMatrixAt(tree.index, matrix)
        return matrix
      })
      tree.crown.forEach((mesh, i) => {
        mesh.setMatrixAt(
          tree.index,
          hide ? hiddenCrown.setPosition(tree.x, tree.y - 0.13, tree.z) : tree.original[i]
        )
        mesh.instanceMatrix.needsUpdate = true
      })
    }
  }
}
