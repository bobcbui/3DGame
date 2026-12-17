import * as T from 'three/webgpu'
import { dispose } from '@niumaverse/engine/assets/assets.js'

const palette = [0x7ce9bd, 0x78ccff, 0xffae67]
const pigment = [0x73867c, 0x7185a2, 0x685457]
const base = -360
export async function chamberAssets(herd, index) {
  const [arch, pillar, plant, lantern] = await Promise.all([
    herd.model('atlas_ruin_three_arches'),
    herd.model('atlas_ruin_monolith'),
    herd.model(index === 0 ? 'atlas_ruin_ivy' : 'atlas_calcite_cluster'),
    herd.model('atlas_market_hanging_lantern'),
  ])
  const stone = await new T.TextureLoader().loadAsync('./data/textures/terrain/yunling_limestone.webp')
  return { arch, pillar, plant, lantern, stone }
}

// Keep the avatar, materials and camera in one Rapier world. The vault has
// its own navigation grid and a sealed floor well below the exterior.
export function enterChamber(w, index, { arch, pillar, plant, lantern, stone }) {
  const p = w.player.position
  const prev = {
    position: p.clone(),
    yaw: w.yaw,
    pitch: w.pitch,
    health: w.health,
    first: w.first,
    distance: w.distance,
    start: w.start,
    floor: w.floor,
    fog: w.scene.fog,
    sun: w.sun.intensity,
  }
  const grid = w.physics.compute,
    tint = new T.Color(palette[index])
  const root = new T.Group(),
    props = new T.Group()
  root.name = 'AdventureVault'
  root.position.y = base
  root.add(props)
  const barriers = []
  function object(mesh, x, y, z) {
    mesh.position.set(x, y, z)
    root.add(mesh)
    return mesh
  }
  function prop(src, x, y, z, turn = 0, scale = 1) {
    const model = src.clone()
    model.position.set(x, y, z)
    model.rotation.y = turn
    model.scale.multiplyScalar(scale)
    props.add(model)
  }
  function light(x, y, z, color, energy, range) {
    object(new T.PointLight(color, energy, range, 1.4), x, y, z)
  }
  function ring(radius, x, y, z, vertical = false) {
    const mat = new T.MeshBasicMaterial({
      color: tint,
      transparent: true,
      opacity: vertical ? 1 : 0.68,
      depthWrite: false,
    })
    const o = object(new T.Mesh(new T.TorusGeometry(radius, vertical ? 0.09 : 0.022, 6, 84), mat), x, y, z)
    if (!vertical) o.rotation.x = -Math.PI / 2
    return o
  }
  stone.wrapS = stone.wrapT = T.RepeatWrapping
  stone.colorSpace = T.SRGBColorSpace
  stone.anisotropy = 4
  const wall = new T.MeshLambertMaterial({ map: stone })
  const brick = grid.roundedBox(3.39, 1.15, 0.9, 0.05)
  const masonry = new T.InstancedMesh(brick, wall, 440)
  const tiles = new T.InstancedMesh(grid.roundedBox(1.985, 0.18, 1.985, 0.018), wall, 17 * 17)
  const m = new T.Matrix4(),
    tone = new T.Color(pigment[index])
  let cursor = 0
  for (let i = -8; i <= 8; i++)
    for (let j = -8; j <= 8; j++) {
      tiles.setMatrixAt(
        cursor,
        m.makeRotationY(Math.PI * 0.5 * ((i * i + j * 3) % 4)).setPosition(2 * i, -0.09, 2 * j)
      )
      tiles.setColorAt(cursor++, new T.Color(0xc8c7ce).lerp(tone, 0.28 + 0.05 * Math.sin(i * 3 + j)))
    }
  root.add(tiles, masonry)
  object(
    new T.Mesh(new T.BoxGeometry(34, 0.5, 34), new T.MeshLambertMaterial({ color: 0x22283e })),
    0,
    11.62,
    0
  )
  cursor = 0
  for (const side of [-1, 1]) {
    for (let level = 0; level < 10; level++)
      for (let k = -5; k <= 5; k++) {
        const x = 3.4 * k + 1.7 * (level % 2),
          h = 0.58 + 1.16 * level
        const color = tone.clone().multiplyScalar(0.78 + ((5 * level + 3 * k + 21) % 7) * 0.069)
        masonry.setMatrixAt(cursor, m.makeTranslation(x, h, 16.27 * side))
        masonry.setColorAt(cursor++, color)
        masonry.setMatrixAt(cursor, m.makeRotationY(Math.PI / 2).setPosition(16.27 * side, h, x))
        masonry.setColorAt(cursor++, color)
      }
    prop(arch, 0, -0.45, side * 15.12, side < 0 ? 0 : Math.PI, 0.95)
    for (let k = -2; k <= 2; k++) {
      const x = 14.95 * side,
        z = k * 6.58
      prop(pillar, x, 0, z, side * 1.4, 0.74 + 0.13 * Math.abs(k % 2))
      prop(plant, x - side * 0.65, 0, z + 0.83, k * 0.73, 0.84)
      prop(lantern, x - side * 1.2, 3.4, z)
      if (k % 2 === 0) light(x - side * 2.2, 3.24, z, tint, 18, 10)
    }
  }
  light(0, 6.1, -4.1, tint.clone().lerp(new T.Color(0xffffff), 0.52), 28, 23)
  light(0, 4.7, 8.1, 0xffdbbc, 18, 16)
  light(0, 1.41, 12, tint, 7, 5)
  for (const r of [5.8, 6.1, 11.55]) ring(r, 0, 0.016, 0)
  const gate = ring(1.54, 0, 1.56, 12, true)
  w.scene.add(root)
  w.vault = true
  w.floor = base
  w.sun.intensity = 0.36
  w.scene.fog = new T.FogExp2(0x233451, 0.018)
  grid.focus(0, 0)
  for (const side of [-1, 1]) {
    barriers.push(w.physics.box(0, base + 5, side * 14.8, 32, 11, 0.7))
    barriers.push(w.physics.box(side * 14.8, base + 5, 0, 0.7, 11, 32))
  }
  w.spawn(0, 8.5)
  w.health = 100
  w.first = false
  w.yaw = 0
  w.pitch = 0.14
  w.distance = 4.65
  w.keys.clear()
  w.beam.visible = false
  w.enemies.length = 0
  return {
    update() {
      const orbit = w.first ? 0 : (w.orbitDistance ?? w.distance) * Math.cos(w.orbitPitch ?? w.pitch)
      const d = Math.hypot(p.x + Math.sin(w.yaw) * orbit, p.z + Math.cos(w.yaw) * orbit - 12)
      gate.material.opacity = T.MathUtils.smoothstep(d, 1.9, 3.4)
    },
    close(destroying = false) {
      for (const b of barriers) w.physics.remove(b)
      props.removeFromParent() // externally cached glTF surfaces belong to the field
      root.removeFromParent()
      dispose(root)
      w.combat?.reset()
      w.vault = false
      w.floor = prev.floor
      w.scene.fog = prev.fog
      w.sun.intensity = prev.sun
      if (destroying) return
      w.physics.start(prev.floor)
      w.stream(prev.position.x, prev.position.z)
      p.copy(prev.position)
      w.start = prev.start
      w.health = prev.health
      w.yaw = prev.yaw
      w.pitch = prev.pitch
      w.first = prev.first
      w.distance = prev.distance
      w.vy = 0
      w.swim = false
      w.keys.clear()
      w.beam.visible = false
    },
  }
}
