import { settings as princessSettings } from '@niumaverse/games/princess/shared/settings.ts'
import test from 'node:test'
import assert from 'node:assert/strict'
import { PerspectiveCamera, Mesh, BoxGeometry, Texture } from 'three/webgpu'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { provisions } from '@niumaverse/games/princess/client/provisions.js'
import { decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { travel } from '@niumaverse/games/princess/client/travel.js'
import { field } from '@niumaverse/games/princess/client/field.js'
import { key } from '@niumaverse/games/princess/client/journal.js'
import fs from 'node:fs'
import z from 'node:zlib'
import { compute } from '@niumaverse/engine/compute/index.js'
const b = z.gunzipSync(fs.readFileSync('content/terrain/survey.gzdata')),
  off = 4 + b.readUInt32LE(0)
const d = JSON.parse(b.toString('utf8', 4, off))
const a = JSON.parse(fs.readFileSync('content/tables/atlas.json'))
const g = await compute(new Response(fs.readFileSync('build/wasm/engine.wasm')))
g.loadSurvey(b.subarray(off), d.tiles)

import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { World } from '@niumaverse/engine/scene/world.js'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { pasture } from '@niumaverse/games/princess/client/meadow.js'
import { startLandscape } from '@niumaverse/games/princess/client/island.js'
import { Group, Vector3, Raycaster } from 'three/webgpu'
const load = async (name) => {
  if (!/castle|ashlar_bridge|royal_stable/.test(name)) return new Group()
  const b = fs.readFileSync('content/models/' + name + '.glb')
  return (await new GLTFLoader().parseAsync(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength), ''))
    .scene
}
const layout = JSON.parse(fs.readFileSync('content/tables/scenery.json'))
function archive(name) {
  const s = z.gunzipSync(fs.readFileSync('content/terrain/' + name + '.gzdata')),
    at = 4 + s.readUInt32LE(0)
  return {
    meta: JSON.parse(s.toString('utf8', 4, at)),
    read: ([off, len], Type = Float32Array) =>
      new Type(s.buffer.slice(s.byteOffset + at + off, s.byteOffset + at + off + len)),
  }
}
const structures = archive('structures'),
  groveData = archive('grove')
const hunt = JSON.parse(fs.readFileSync('content/tables/hunt.json'))

test('Original atlas, every village, all guardian sites and their GLBs ship with the game', () => {
  assert.equal(a.points.length, 106)
  assert.equal(d.villages.length, 19)
  assert.equal(d.bridges.length, 56)
  assert.equal(hunt.species.length, 84)
  assert.equal(hunt.chests.length, 39)
  assert.equal(hunt.resources.length, 32)
  assert.equal(hunt.beasts.filter((f) => f[0] < 0).length, 6)
  for (const row of hunt.chests)
    if (row[5] !== -1)
      assert.ok(
        hunt.beasts.some((f) => f[0] === row[5]),
        row[0]
      )
  const files = [
    ...hunt.species.map((r) => r[1]),
    ...hunt.resources.map((r) => r[5]),
    ...d.villages.flatMap((v) => v.houses.map((h) => h[0])),
    ...Object.keys(layout.placements).filter(
      (k) => !['Rosewatch_Adventurer', 'Victoria_Rubin'].includes(k)
    ),
  ]
  for (const name of new Set(files)) {
    const file = 'content/models/' + name + '.glb'
    assert.ok(fs.existsSync(file), file)
    assert.equal(fs.readFileSync(file).toString('ascii', 0, 4), 'glTF', file)
  }
})
test('Rapier streams real terrain, castle entrance, camps and resources without leaking tiles', async (t) => {
  const physics = await simulation(g, princessSettings.physics)
  const w = new World(princessSettings, physics, { group: new Group(), pose() {}, eyeY: 1.48 }, () => {})
  t.after(() => w.destroy())
  w.progress = {}
  w.bag = {}
  w.unlock = () => {}
  await startLandscape(w, d, a, structuredClone(layout), load, structures, undefined, undefined, groveData)
  const trees = [...w.grove.placements.values()].flat()
  assert.equal(trees.length, 1012)
  assert.ok(new Set(trees.map((tree) => tree.x + ',' + tree.z)).size > 1000)
  assert.ok(trees.every((t) => t.scale > 0 && t.height > 0))
  const grass = pasture(w, groveData)
  let leaves = 0,
    petals = 0
  for (let x = -38; x <= -34; x++)
    for (let z = 40; z <= 44; z++) {
      const { blades, flowers } = grass(x, z, true)
      leaves += blades.length / 11
      petals += flowers.length / 11
      for (let i = 0; i < blades.length; i += 11) {
        assert.ok(Math.abs(blades[i + 1] - w.elevation(blades[i], blades[i + 2])) < 0.001)
      }
    }
  assert.ok(leaves > 1000 && petals > 10)
  const initial = physics.size()
  const tiger = new Vector3(-218, w.elevation(-218, -990), -990)
  const sync = () => w.encounters.update([{ target: tiger }], [{ home: tiger }])
  sync()
  const remote = physics.size()
  assert.ok(remote > initial)
  const onGround = physics.ground(tiger.x, tiger.y + 0.3, tiger.z, -100)
  assert.ok(Math.abs(onGround - tiger.y) < 0.05)
  sync()
  assert.equal(physics.size(), remote)
  w.encounters.update([], [])
  assert.equal(physics.size(), initial)
  assert.equal(physics.ground(tiger.x, tiger.y + 0.3, tiger.z, -100), -100)
  const p = w.player.position
  const cam = new PerspectiveCamera()
  const tick = () => w.update(1 / 60, cam)
  function walk(key, metres) {
    const frames = Math.round((metres / 2.1) * 60)
    w.keys.clear()
    w.keys.add(key)
    for (let i = 0; i < frames; i++) tick()
  }
  walk('KeyW', 28.5)
  assert.ok(p.z > 189 && p.y > 16.5 && p.y < 16.8, JSON.stringify(p))
  w.spawn(-128, 187.6)
  w.yaw = Math.PI
  walk('KeyW', 1.84)
  walk('KeyD', 4.8)
  walk('KeyW', 12)
  assert.ok(p.y > 20.6 && p.y < 20.8 && p.z > 198, 'second-floor gallery')
  w.spawn(-95, 90)
  walk('KeyW', 3.63)
  assert.ok(w.swim && Math.abs(p.y - w.water + 0.42) < 0.04, 'lake swimming')
  w.keys.clear()
  await field(
    w,
    hunt,
    [],
    async (name) => {
      if (
        !/house_parts|lakeside_inner_court|lakeside_settee|lakeside_desk|habitats|outing_photo_frame|outing_bell|field_coach_arch/.test(
          name
        )
      )
        return new Mesh(new BoxGeometry())
      const file = fs.readFileSync('content/models/' + name + '.glb')
      return (
        await new GLTFLoader().parseAsync(
          file.buffer.slice(file.byteOffset, file.byteOffset + file.byteLength),
          ''
        )
      ).scene
    },
    async () => ({
      arch: new Group(),
      pillar: new Group(),
      plant: new Group(),
      lantern: new Group(),
      stone: new Texture(),
    })
  )
  w.press('End')
  await w.stream(p.x, p.z)
  const count = physics.size()
  assert.ok(count > initial)
  const { jump } = travel(w)
  w.save = () => {}
  // The right post used to hide plate three from the mapped arrival point.
  assert.ok(jump(w.markers.find((m) => m.name === '钟声接力')))
  for (let i = 0; i < 20; i++) tick()
  const bellMark = w.markers.find((m) => m.name === '钟声接力')
  for (const [offsetX, offset] of bellMark.arrivals) {
    assert.ok(jump({ ...bellMark, offsetX, offset }))
    for (let i = 0; i < 12; i++) tick()
    const eye = p.clone()
    eye.y += 1
    for (const f of w.range.plates) {
      const slot = f.name + ' from ' + offsetX + ',' + offset
      assert.ok(physics.clear(eye, f.obj.position), 'aim ' + slot)
      assert.ok(physics.clear(cam.position, f.obj.position), 'camera ' + slot)
    }
  }
  assert.ok(jump(bellMark))
  for (let i = 0; i < 12; i++) tick()
  const eye = p.clone()
  eye.y += 1.32
  for (const f of w.range.plates) assert.ok(physics.clear(eye, f.obj.position), f.name)
  assert.equal(physics.clear(new Vector3(-35.73, 4, 30), new Vector3(-35.73, 3, 28)), false)
  let bells
  w.panel = (page) => {
    bells = page
  }
  const bellAction = (label) => bells.actions.find(([name]) => name === label)[1]()
  w.press('KeyF')
  bellAction('单人练习')
  tick()
  assert.deepEqual(
    w.practice.map((f) => f.name),
    ['金钟', '青钟', '紫钟']
  )
  for (const f of w.practice) assert.ok(physics.clear(eye, f.obj.position), f.name)
  w.range.strike(w.practice[1])
  tick()
  const initialCredits = w.progress.credits
  w.combat.store.borrow(1)
  assert.match(w.prompt(), /青靶 1/)
  w.range.strike(w.practice[1])
  w.save = () => {
    throw Error('disk full')
  }
  w.range.strike(w.practice[0])
  assert.match(w.prompt(), /中断.*未保存/)
  assert.equal(w.progress.bellBest ?? 0, 0)
  w.save = () => {}
  w.press('KeyJ')
  bellAction('重试保存')
  assert.equal(w.progress.bellBest, 1)
  bellAction('结束这场接力')
  assert.equal(w.progress.credits, initialCredits)
  assert.ok(!w.bells.active())
  w.combat.store.borrow(null)
  assert.ok(jump(w.rider.marks()[0]))
  for (let i = 0; i < 20; i++) tick()
  assert.ok(!physics.clear(new Vector3(16, 4, -46), new Vector3(16, 3, -50)), 'stable back wall')
  assert.ok(physics.clear(new Vector3(14, 4, -42), new Vector3(14, 3, -46)), 'stable front opening')
  w.press('KeyF')
  assert.ok(w.rider.mounted && !w.combat.available())
  w.press('End')
  assert.ok(!w.rider.mounted)
  // Start just before each actual rail. Input drives the whole jump, including the landing.
  for (const gate of w.markers.filter((m) => m.category === '马场' && m.name.startsWith('障碍'))) {
    const { x, z } = gate
    w.rider.horse.position.set(x, w.elevation(x, z + 5), z + 5)
    assert.ok(jump(w.rider.marks()[0]))
    for (let j = 0; j < 20; j++) tick()
    w.press('KeyF')
    assert.ok(w.rider.mounted)
    w.keys.add('KeyW')
    for (let j = 0; j < 35; j++) tick()
    w.press('Space')
    for (let j = 0; j < 43; j++) tick()
    w.keys.clear()
    for (let j = 0; j < 23; j++) tick()
    assert.ok(p.z < z - 2 && w.grounded, gate.name + JSON.stringify(p))
    w.press('End')
  }
  assert.equal(w.rider.obstacles, 3)
  const spots = w.angling.marks
  assert.equal(spots.length, 3)
  let fishMenu
  w.panel = (m) => {
    fishMenu = m
  }
  for (const [i, spot] of spots.entries()) {
    assert.ok(jump(spot))
    for (let j = 0; j < 30; j++) tick()
    assert.ok(!w.swim && w.grounded, spot.name + JSON.stringify(p))
    if (i === 0) assert.ok(p.y > 2.8 && p.y < 3, 'dock ' + JSON.stringify(p))
    if (i === 1) assert.ok(p.y > 9.75 && p.y < 10.2, 'bridge surface, ' + JSON.stringify(p))
    w.press('KeyF')
    assert.equal(fishMenu.title, '湖畔渔获手册')
    if (i === 2) break
    const old = w.first
    fishMenu.actions[0][1]()
    assert.ok(w.angling.active && w.first && !w.combat.available())
    tick()
    w.press('KeyF')
    assert.ok(!w.angling.active && w.first === old)
    if (i === 1) {
      fishMenu.actions[1][1]()
      w.angling.state.stage = 'reeling'
      w.yaw += 1
      tick()
      assert.ok(cam.position.z > -1590 + 2.95, 'rod clears the bridge posts')
      const fish = new Vector3(-247, g.survey(-247, -1584)[1], -1584)
      assert.ok(cam.getWorldDirection(new Vector3()).angleTo(fish.sub(cam.position)) < 0.01)
      w.press('KeyF')
    }
    if (i === 0) {
      fishMenu.actions[1][1]()
      w.save = () => {
        throw Error('disk full')
      }
      w.angling.state.stage = 'reeling'
      w.angling.state.remaining = 0
      w.keys.add('Mouse')
      tick()
      assert.ok(!w.angling.active && !w.progress.fishing && !w.keys.has('Mouse'))
      assert.match(w.prompt(), /未能写入/)
      w.save = () => {}
    }
    fishMenu = null
  }
  for (const [x, z] of d.camps) {
    assert.ok(jump({ x, z, offset: 1.55 }))
    tick()
    assert.ok(w.near(x, z, 2.7))
    assert.ok(Math.abs(p.y - w.elevation(p.x, p.z)) < 0.5)
    w.press('KeyF')
  }
  assert.equal(Object.keys(w.progress.camps).length, 4)
  function visit([, x, z]) {
    assert.ok(jump({ x, z, offset: 1.55 }))
    tick()
    assert.ok(w.near(x, z, 2.7))
  }
  const herb = hunt.resources[0]
  visit(herb)
  w.press('KeyF')
  w.press('KeyF')
  assert.equal(w.bag[herb[3]], herb[4])
  const bosses = w.markers.filter((m) => m.category === '世界首领')
  assert.equal(bosses.length, 6)
  for (const point of bosses) {
    assert.ok(jump(point))
    tick()
    await Promise.resolve()
    for (let i = 0; i < 300 && !w.encounter?.warning; i++) tick()
    assert.equal(w.encounter?.name, point.name)
    assert.ok(w.encounter.warning, point.name + ' failed to cast at ' + w.encounter.obj.position.toArray())
    assert.ok(w.encounter.warning.zones?.length || w.encounter.warning.heading)
  }
  const vault = hunt.chests.find((r) => r[4] === 2)
  visit(vault)
  w.bag[key] = 1
  w.press('KeyF')
  assert.equal(w.progress.opened[vault[0]], undefined)
  delete w.bag[key]
  await Promise.resolve()
  tick()
  const boss = w.enemies.find((f) => f.site === vault[5])
  assert.ok(boss)
  w.combat.hit(boss, boss.max)
  assert.equal(w.bag[key], 1)
  assert.equal(w.progress.beasts[7], 1)
  assert.equal(w.bag.白虎纹马毯, 1)
  assert.equal(w.bag.柔韧兽皮, 2)
  const beforeOpen = { ...w.bag }
  w.press('KeyF')
  w.press('KeyF')
  assert.equal(w.progress.opened[vault[0]], true)
  assert.equal(w.bag[key], undefined)
  for (const [label, num] of Object.entries(vault[6]))
    assert.equal(w.bag[label], num + (beforeOpen[label] ?? 0))
  for (const point of [d.villages[3], d.villages[17]]) assert.ok(jump(point))
  w.press('End')
  await w.stream(p.x, p.z)
  assert.equal(physics.size(), count)
  assert.ok(w.near(-142, 168, 1))
  let menu,
    fail = false
  w.panel = (m) => {
    menu = m
  }
  w.save = () => {
    if (fail) throw Error('Quota')
  }
  w.progress.xp = 5776
  w.health = 74
  const original = p.clone()
  w.progress.combat.arms[2] = { level: 5, stars: 5, finish: 'original' }
  const crystals = w.progress.crystals
  async function enter(index) {
    for (let i = 0; i < 15; i++) tick()
    w.press('KeyL')
    menu.actions.find(([t]) => t === '满级副本')[1]()
    await menu.actions[index][1]()
    for (let i = 0; i < 15; i++) tick()
    assert.ok(w.vault && w.grounded && Math.abs(p.y + 360) < 0.1, JSON.stringify(p))
    assert.equal(w.health, 100)
    assert.equal(physics.size(), count + 4)
  }
  function exited() {
    assert.equal(w.vault, false)
    assert.equal(w.health, 74)
    assert.ok(original.distanceTo(p) < 0.3, JSON.stringify(p))
    assert.equal(w.enemies.length, 0)
    assert.equal(physics.size(), count)
    assert.ok(!w.scene.getObjectByName('AdventureVault'))
  }
  await enter(0)
  walk('KeyS', 7.82)
  assert.ok(p.z > 13.8 && p.z < 14.3, JSON.stringify(p))
  w.press('KeyF')
  exited()
  await enter(1)
  w.health = 0
  tick()
  exited()
  assert.equal(w.progress.crystals, crystals)
  const bag = structuredClone(w.bag)
  for (let index = 0; index < 3; index++) {
    await enter(index)
    for (let wave = 0; wave < 3; wave++) {
      for (let i = 0; i < 180 && !w.enemies.length; i++) {
        tick()
        await Promise.resolve()
      }
      assert.ok(w.enemies.length > 0 && w.enemies.every((f) => f.run))
      if (index === 0 && wave === 0) {
        const first = w.enemies[0]
        const start = first.obj.position.clone()
        for (let i = 0; i < 30; i++) tick()
        assert.ok(first.obj.position.distanceTo(start) > 0.1, 'nearby enemies approach the player')
        w.press('Tab')
        const focus = w.target
        assert.ok(focus)
        w.press('Tab')
        assert.notEqual(w.target, focus)
        w.keys.add('ShiftLeft')
        w.press('Tab')
        w.keys.clear()
        assert.equal(w.target, focus)
      }
      if (wave === 0) w.press('F3')
      w.health = 50
      fail = index === 0 && wave === 2
      const alive = [...w.enemies]
      const attack = () => {
        w.press('KeyE')
        w.combat.release('KeyE')
      }
      if (w.target) attack()
      for (let i = 0; i < 3600 && alive.some((f) => !f.dead); i++) {
        if (!w.target) {
          w.press('Tab')
          assert.ok(w.target)
          attack()
        }
        if (w.target && w.combat.automatic) {
          for (const key of ['Digit4', 'Digit1', 'Digit3', 'KeyT', 'KeyR']) {
            const slot = w.progress.combat.order[{ Digit4: 6, Digit1: 3, Digit3: 5, KeyT: 2, KeyR: 1 }[key]]
            if (!w.combat.left(slot)) {
              w.press(key)
              w.combat.release(key)
              break
            }
          }
        }
        tick()
        assert.ok(w.vault, 'defeated in trial ' + index + ' wave ' + wave)
      }
      tick()
      assert.ok(
        alive.every((f) => f.dead),
        'a refined loadout should clear the wave'
      )
      if (wave !== 2) assert.ok(w.health > 50 && w.health <= 72)
    }
    if (fail) {
      assert.equal(w.progress.crystals, crystals)
      assert.equal(w.progress.dungeon, 0)
      assert.equal(w.progress.beasts[1], undefined)
      fail = false
      w.press('KeyF')
    }
    assert.equal(w.progress.clears[index], 1)
    assert.equal(w.progress.beasts[1], 2)
    assert.equal(w.progress.dungeon, 1)
    w.press('KeyF')
    exited()
    assert.equal(w.progress.crystals, crystals + [3, 8, 16][index])
    assert.deepEqual(w.bag, bag)
  }
  for (const [index, [x, z]] of d.camps.entries()) {
    jump({ x, z, offset: 1.55 })
    tick()
    if (index < 2) {
      // The second F at the herb already followed the grassland trail.
      const [cx, cz] = index === 0 ? [8, -585] : [-363, -1525]
      assert.ok(jump({ x: cx, z: cz }))
      tick()
      w.press('KeyF')
      w.press('KeyM')
      assert.equal(menu.atlas.destinations.filter((r) => r.category === '追踪').length, index === 0 ? 0 : 4)
      jump({ x, z, offset: 1.55 })
    } else w.press('Digit6')
    w.press('Digit6')
    w.press('KeyM')
    const marks = menu.atlas.destinations.filter((row) => row.category === '追踪')
    assert.equal(marks.length, [2, 4, 3, 2][index])
    if (index === 3) {
      assert.ok(menu.atlas.jump(marks[1]))
      tick()
      await Promise.resolve()
      tick()
      const giant = w.enemies.find((f) => f.kind === 6 && f.trail)
      assert.ok(giant)
      w.combat.hit(giant, giant.max, true)
      assert.equal(giant.health, giant.max / 2)
      assert.equal(giant.shielded, true)
      assert.equal(giant.burning, null)
      w.combat.hit(giant, giant.max)
      assert.equal(giant.health, giant.max / 2)
      for (const name of ['西符石', '东符石']) {
        w.press('KeyM')
        const stone = menu.atlas.destinations.find((r) => r.name === name)
        assert.ok(stone)
        assert.ok(menu.atlas.jump(stone))
        tick()
        assert.match(w.prompt(), /F 激活/)
        w.press('KeyF')
      }
      assert.equal(giant.shielded, false)
      assert.ok(giant.stagger > w.elapsed)
      w.combat.hit(giant, giant.max)
      assert.equal(w.bag.古岩核心, (bag.古岩核心 ?? 0) + 1)
      assert.equal(w.progress.beasts[6], 1)
    }
    w.press('End')
    for (let i = 0; i < 190; i++) tick()
    w.press('KeyM')
    assert.equal(menu.atlas.destinations.filter((row) => row.category === '追踪').length, 0)
    assert.equal(physics.size(), count)
  }
  const settle = () => {
    for (let i = 0; i < 30; i++) tick()
  }
  const go = (name) => {
    assert.ok(jump(w.markers.find((m) => m.name === name)))
    settle()
    assert.ok(w.grounded)
  }
  const choose = (id, turn = 0) => {
    w.press('F9')
    const { parts, furnishings } = menu.estate.read()
    const choice = [...parts, ...furnishings].find((r) => r.id === id)
    assert.ok(!choice.disabled)
    choice.act()
    for (let i = 0; i < turn; i++) w.press('KeyR')
    tick()
    assert.match(w.prompt(), /F 确认/)
    w.press('KeyF')
    assert.ok(!w.placing)
    tick()
  }
  Object.assign(w.bag, { 木板: 16, 鼠尾草布沙发: 1, 胡桃木书桌: 1 })
  go('水果店')
  w.press('KeyF')
  assert.ok(menu.market)
  go('一楼客厅')
  fail = true
  choose('estate_sage_settee')
  assert.equal(w.bag.鼠尾草布沙发, 1)
  assert.equal(w.progress.home.length, 0)
  fail = false
  choose('estate_sage_settee')
  assert.equal(w.progress.home[0].upper, false)
  p.set(-136, 20.68, 193)
  settle()
  choose('estate_writing_desk')
  assert.equal(w.progress.home[1].upper, true)
  go('湖畔草地')
  choose('floor')
  choose('entrance')
  choose('window', 1)
  choose('wall', 2)
  choose('roof')
  assert.equal(w.progress.home.length, 7)
  assert.equal(w.bag.木板, 1)
  const floor = w.progress.home.find((r) => r.id === 'floor')
  p.x = floor.x
  walk('KeyW', 3.63)
  assert.ok(Math.abs(p.z - floor.z) < 1 && Math.abs(p.y - floor.y) < 0.05, 'passes through the entrance')
  walk('KeyW', 3.35)
  assert.ok(p.z > floor.z - 1.25 && p.z < floor.z - 1, 'stops at the wall')
  w.keys.clear()
  w.press('End')
  settle()
  for (let i = 0; i < 7; i++) {
    w.press('F9')
    menu.estate.read().undo()
    tick()
  }
  assert.equal(w.progress.home.length, 0)
  assert.equal(w.bag.木板, 16)
  assert.equal(physics.size(), count)
  go('城门果林')
  const wood = w.bag.木材
  fail = true
  w.press('KeyF')
  assert.equal(w.bag.木材, wood)
  assert.equal(physics.size(), count)
  fail = false
  w.press('KeyF')
  w.press('KeyF')
  assert.equal(w.bag.木材, wood + 3)
  assert.equal(physics.size(), count - 1)
  assert.ok(w.progress.trees.removed['oak:-14200:18000'])
  assert.ok(jump(d.villages[3]))
  go('城门果林')
  assert.equal(physics.size(), count - 1)
  assert.equal(w.woodland.prompt(), '')
  go('湖畔草地')
  w.bag.树苗 = 2
  w.press('Digit0')
  w.press('Digit0')
  assert.equal(w.bag.树苗, 1)
  assert.match(w.woodland.prompt(), /生长/)
  assert.equal(physics.size(), count - 1)
  w.press('KeyF')
  assert.equal(w.bag.木材, wood + 3)
  const clock = Date.now
  const time = clock()
  try {
    Date.now = () => time + 181000
    for (let i = 0; i < 70; i++) tick()
    assert.equal(physics.size(), count)
    assert.match(w.woodland.prompt(), /伐木/)
    w.press('KeyF')
    assert.deepEqual(w.progress.trees.planted, {})
    assert.equal(w.bag.木材, wood + 6)
    assert.equal(physics.size(), count - 1)
  } finally {
    Date.now = clock
  }
})
test('Rapier and Zig share a cross-tile excavation, reload, underground tunnel and backfill', async (t) => {
  const physics = await simulation(g, princessSettings.physics)
  const w = new World(princessSettings, physics, { group: new Group(), pose() {}, eyeY: 1.48 }, () => {})
  t.after(() => w.destroy())
  w.markers = []
  w.bag = { 木镐: 1 }
  w.progress = {}
  w.save = () => {}
  await startLandscape(w, d, a, structuredClone(layout), load, structures, undefined, undefined, groveData)
  const db = w.groundDB,
    p = w.player.position,
    cam = new PerspectiveCamera()
  const tick = (n) => {
    for (let i = 0; i < n; i++) w.update(1 / 60, cam)
  }
  const down = { x: 0, y: -1, z: 0 },
    east = { x: 1, y: 0, z: 0 }
  const floor = () => physics.pick({ x: -128.5, y: 16, z: 164.5 }, down, 14)
  const across = () => physics.pick({ x: -128.5, y: 10.5, z: 164.5 }, east, 8)
  const groundY = floor().point.y
  const upstairs = () => g.sample(-136, 20.8, 193, 0, 1.5, -130)
  const before = upstairs()
  assert.ok(before > 20.55 && before < 20.8)
  const count = physics.size(),
    triangles = g.size()
  assert.equal(w.groundKind(floor().collider), 'ground')
  for (const x of [-129, -128]) {
    assert.equal(db.top(x, 164), 12)
    for (let y = 12; y >= 10; y--) assert.equal(db.dig([x, y, 164], 'pickaxe'), '')
    assert.equal(across().point.x, x + 1)
  }
  assert.equal(physics.size(), count + 2)
  assert.ok(g.size() > triangles)
  assert.equal(upstairs(), before)
  assert.equal(g.sample(-128.5, 10.1, 164.5, 0, 1.5, -130), 10)
  assert.equal(w.groundKind(floor().collider), 'blocks')
  assert.equal(floor().point.y, 10)
  const { jump } = travel(w)
  assert.ok(jump(d.villages[3]))
  assert.ok(jump({ x: -153, z: 175 }))
  assert.equal(physics.size(), count + 2)
  assert.equal(floor().point.y, 10)
  assert.equal(across().point.x, -127)
  p.set(-128.6, groundY + 0.1, 164.5)
  tick(65)
  assert.ok(w.grounded && Math.abs(p.y - 10) < 0.025)
  w.yaw = -Math.PI / 2
  w.keys.add('KeyW')
  tick(45)
  w.keys.clear()
  assert.ok(p.x > -127.28 && p.x < -127.24, 'no invisible wall at x=-128')
  assert.match(db.pickup(), /石块/)
  assert.equal(w.bag.石块, 2)
  assert.equal(w.bag.泥土, 4)
  // A horizontal tunnel retains its undisturbed roof and exposes the underside.
  for (const y of [10, 11]) assert.equal(db.dig([-127, y, 164], 'pickaxe'), '')
  assert.equal(across().point.x, -126)
  const ceiling = physics.pick({ x: -126.5, y: 10.8, z: 164.5 }, { x: 0, y: 1, z: 0 }, 4)
  assert.ok(Math.abs(ceiling.point.y - 12) < 1e-5)
  assert.ok(jump({ x: -153, z: 175 }))
  for (const [y, id] of [
    [10, 'stone'],
    [11, 'soil'],
  ])
    assert.equal(db.place([-127, y, 164], id), '')
  assert.equal(across().point.x, -127)
  assert.equal(physics.size(), count + 2)
  assert.equal(db.place([-129, 10, 164], 'stone'), '')
  assert.equal(db.place([-129, 11, 164], 'soil'), '')
  assert.equal(db.place([-129, 12, 164], 'soil'), '')
  assert.equal(floor().point.y, 13)
  assert.ok(jump(d.villages[3]))
  assert.ok(jump({ x: -153, z: 175 }))
  assert.equal(floor().point.y, 13)
  assert.equal(physics.size(), count + 2)
})
test('Zig projects vertices onto the rounded stone SDF with unit normals', () => {
  const stone = g.roundedBox(3, 2, 1, 0.05)
  const { position: v, normal: n } = stone.attributes
  for (let i = 0; i < v.count; i++) {
    const q = [Math.abs(v.getX(i)) - 1.45, Math.abs(v.getY(i)) - 0.95, Math.abs(v.getZ(i)) - 0.45]
    assert.ok(Math.abs(Math.hypot(...q.map((a) => Math.max(0, a))) - 0.05) < 1e-5)
    assert.ok(Math.abs(Math.hypot(n.getX(i), n.getY(i), n.getZ(i)) - 1) < 1e-5)
  }
  stone.dispose()
  assert.throws(() => g.roundedBox(2, 2, 2, 2), RangeError)
})
test('Import retains known chest and guard awards without exposing unrelated records', () => {
  const { state } = decodeLegacy('character.space.json', {
    format: 'morph-space',
    version: 3,
    items: {},
    awards: {
      'wild_chest/road_cache_03': true,
      'wild_chest/boss_vault_78': true,
      'wild_chest_guard/river_cache': true,
      'wild_chest/other': true,
    },
    settings: { world_seed: 1234 },
  })
  assert.deepEqual(state.opened, { road_cache_03: true })
  assert.deepEqual(state.guards, { river_cache: true })
  assert.equal(state.seed, 1234)
})

test('Atlas upgrade imports materials once and never replaces spent supplies', () => {
  const profile = { imported: ['space'], bag: { 野果: 3, 废墟急救包: 1 } }
  const row = decodeLegacy('character.space.json', {
    format: 'morph-space',
    version: 3,
    items: { ruin_aid_kit: 9 },
    awards: { 'wild_chest/road_cache_03': true },
    settings: {
      estate_crafting: {
        items: { wood: 7, fruit: 1, unknown: 9 },
        world: { gathered: { trail_gather_01: Date.now() / 1000 + 100 } },
      },
    },
  })
  assert.equal(migrate(profile, [row]), 1)
  assert.deepEqual(profile.bag, { 野果: 3, 木材: 7, 废墟急救包: 1 })
  assert.ok(profile.games.princess.collected.trail_gather_01 > Date.now())
  assert.ok(profile.games.princess.opened.road_cache_03)
  const w = { bag: profile.bag, health: 70 }
  const food = provisions(
    w,
    (_, delta) => {
      for (const [k, n] of Object.entries(delta)) w.bag[k] = (w.bag[k] || 0) + n
    },
    () => {}
  )
  food.eat('野果')
  assert.equal(w.health, 90)
  food.make(food.recipes.findIndex((r) => r[0] === '木板'))
  food.make(food.recipes.findIndex((r) => r[0] === '麦香面包'))
  assert.equal(w.bag.木板, 4)
  assert.equal(migrate(profile, [row]), 0)
  assert.equal(w.bag.木材, 6)
  assert.equal(w.bag.野果, 2)
})

async function estateWorld(t) {
  const physics = await simulation(g, princessSettings.physics)
  const w = new World(princessSettings, physics, { group: new Group(), pose() {}, eyeY: 1.48 }, () => {})
  t.after(() => w.destroy())
  w.progress = {}
  w.bag = {}
  w.unlock = () => {}
  await startLandscape(w, d, a, structuredClone(layout), load, structures, undefined, undefined, groveData)
  const assets = async (name) => {
    if (
      !/royal_room_door|lakeside_mirror|atlas_market_hanging_lantern|house_parts|lakeside_inner_court|lakeside_settee|lakeside_desk|habitats|outing_photo_frame|outing_flowers|outing_porcelain|^car$|kart|atlas_lake_ferry|atlas_frontier_gondola|atlas_timber_rail|royal_horse/.test(
        name
      )
    )
      return new Mesh(new BoxGeometry())
    const data = fs.readFileSync('content/models/' + name + '.glb')
    const loader = new GLTFLoader().register(() => ({
      name: 'headless',
      loadTexture: async () => new Texture(),
    }))
    return (
      await loader.parseAsync(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength), '')
    ).scene
  }
  await field(w, hunt, [], assets)

  return w
}
test('both steward contracts complete by driving or riding across streamed Rapier terrain', async (t) => {
  const w = await estateWorld(t)
  let menu, backup
  w.save = () => {
    backup = structuredClone(w.progress.courier)
  }
  w.panel = (page) => {
    menu = page
  }
  const p = w.player.position,
    cam = new PerspectiveCamera()
  const tick = (n = 1) => {
    for (let i = 0; i < n; i++) w.update(1 / 30, cam)
  }
  const choose = (name) => menu.actions.find(([caption]) => caption === name)[1]()
  const jump = () => {
    assert.ok(menu.atlas.jump(menu.atlas.destinations[0]))
    tick(15)
  }
  const route = (x, z, distance, horse) => {
    const limit = 90 + Math.ceil(Math.hypot(x - p.x, z - p.z) * (horse ? 2.5 : 7))
    for (let i = 0; i < limit; i++) {
      if (w.near(x, z, distance)) return
      const angle = Math.atan2(p.x - x, p.z - z)
      w.keys.clear()
      if (horse) {
        w.yaw = angle
        w.keys.add('KeyW')
        w.keys.add('ShiftLeft')
      } else {
        const diff = angle - w.ride.rotation.y
        const steer = Math.atan2(Math.sin(diff), Math.cos(diff))
        if (Math.abs(steer) > 0.048) w.keys.add(steer > 0 ? 'KeyA' : 'KeyD')
        if (w.speed < (Math.abs(steer) > 0.5 ? 4 : 8)) w.keys.add('KeyW')
      }
      tick()
    }
    assert.fail('cannot reach ' + [x, z] + ' from ' + p.toArray() + ' ' + w.prompt())
  }
  const { kit } = await import('@niumaverse/games/princess/client/journal.js')
  for (const kind of ['瓷器', '鲜花']) {
    w.courier.panel()
    choose('拜访管家安德')
    jump()
    w.press('KeyF')
    choose('接取' + kind + '托运')
    assert.equal(backup.order.stage, 'pickup')
    jump()
    if (kind === '鲜花') {
      w.press('KeyF')
      assert.ok(w.rider.mounted)
    }
    w.press('KeyF')
    assert.equal(backup.order.stage, 'loaded')
    if (kind === '瓷器') {
      assert.ok(w.ride)
      assert.equal(w.combat.available(), false)
      const road = w.courier.guide().path
      assert.deepEqual(road.at(-1), [-1.5, 69])
      for (const [x, z] of road.slice(1)) route(x, z, 3, false)
    } else {
      const road = w.courier.guide().path
      assert.deepEqual(road.at(-1), d.camps[1])
      for (const [x, z] of road.slice(1)) route(x, z, 3, true)
    }
    w.keys.clear()
    const before = w.bag[kit] ?? 0
    const save = w.save
    w.save = () => {
      throw Error('full')
    }
    w.press('KeyF')
    assert.equal(w.bag[kit] ?? 0, before)
    assert.equal(w.progress.courier.order.stage, 'loaded')
    w.save = save
    w.press('KeyF')
    assert.equal(backup.order, undefined)
    const record = backup.records[kind === '瓷器' ? 'china' : 'flowers']
    assert.equal(record.count, 1)
    assert.ok(record.quality > 80)
    assert.equal(record.kits, 3)
    assert.equal(w.bag[kit], before + 3)
    w.press('KeyF')
    assert.equal(w.bag[kit], before + 3)
    assert.equal(w.vehicles.length, 1)
    assert.equal(w.vehicles[0].userData.vehicle, 'kart')
    assert.ok(!w.ride)
  }
})

import { routes, fraction } from '@niumaverse/games/princess/client/transit/routes.js'
test('the port channel stays wet under the ferry and the cable clears both islands', () => {
  const pos = new Vector3()
  for (const [id, route] of routes.entries()) {
    assert.equal(fraction(0, route.ramp), 0)
    assert.equal(fraction(1, route.ramp), 1)
    let last = -1
    for (let i = 0; i <= 1500; i++) {
      const f = fraction(i / 1500, route.ramp)
      assert.ok(f > last)
      last = f
      route.position(f, pos)
      const [h, level, , kind] = g.survey(pos.x, pos.z)
      if (!id)
        assert.ok(
          kind && h < level - 0.38 && Math.abs(level - 0.4) < 0.005,
          'dry ' + pos.toArray() + ' ' + [h, level, kind]
        )
      else assert.ok(pos.y > h + 0.45, 'cable buried ' + pos.toArray() + ' ' + h)
    }
  }
})
test('both real docks and both gantries accept F and deliver passengers onto Rapier surfaces', async (t) => {
  const w = await estateWorld(t),
    cam = new PerspectiveCamera(),
    p = w.player.position
  const tick = (n = 1) => {
    for (let i = 0; i < n; i++) w.update(1 / 30, cam)
  }
  w.save = () => {}
  for (const [id, route] of routes.entries()) {
    const [from, to] = route.stops
    function visibleDeck(s) {
      w.scene.updateMatrixWorld()
      const ray = new Raycaster(new Vector3(s.x, s.height + 1, s.z), new Vector3(0, -1, 0), 0, 1.1)
      assert.ok(
        ray.intersectObjects(w.scene.children).some((hit) => Math.abs(hit.point.y - s.height) < 0.08),
        s.name + ' missing deck'
      )
    }
    assert.ok(travel(w).jump(from))
    tick(12)
    assert.ok(Math.abs(p.y - from.height) < 0.2, from.name + ' ' + p.toArray())
    visibleDeck(from)
    assert.match(w.transit.prompt(), new RegExp(to.name))
    w.press('KeyF')
    assert.ok(w.transit.active, w.prompt())
    assert.ok(!w.combat.available())
    w.press('KeyF')
    assert.ok(w.transit.active)
    w.keys.add('KeyW')
    tick(50)
    assert.ok(w.transit.active)
    w.keys.clear()
    const pos = new Vector3()
    for (let i = 1; i <= 12; i++) {
      const time = (route.duration * i) / 13
      w.transit.move(i === 1 ? time - 50 / 30 : route.duration / 13)
      w.stream(p.x, p.z)
      route.position(fraction(time / route.duration, route.ramp), pos)
      assert.ok(Math.hypot(p.x - pos.x, p.z - pos.z) < 0.01)
      assert.ok(Math.abs(p.y - pos.y - (id ? 0.079 : 0.58)) < 0.05)
    }
    w.transit.move(route.duration / 13 + 0.01)
    tick(18)
    assert.ok(!w.transit.active)
    assert.ok(w.near(to.x, to.z, 2.1))
    visibleDeck(to)
    assert.ok(
      Math.abs(w.physics.ground(p.x, p.y, p.z, w.floor) - p.y) < 0.065 &&
        !w.swim &&
        Math.abs(p.y - to.height) < 0.18,
      to.name + ' ' + p.toArray()
    )
    w.press('KeyF')
    assert.ok(w.transit.active, w.prompt())
    tick(40)
    w.press('KeyF')
    tick(18)
    assert.ok(!w.transit.active)
    assert.ok(w.near(from.x, from.z, 2.1))
    assert.ok(
      Math.abs(w.physics.ground(p.x, p.y, p.z, w.floor) - p.y) < 0.065 &&
        !w.swim &&
        Math.abs(p.y - from.height) < 0.18,
      from.name + ' ' + p.toArray()
    )
  }
})

import { circuit } from '@niumaverse/games/princess/client/garage/circuit.js'
import { approach } from '@niumaverse/games/princess/shared/garage/records.mjs'
test('garage to lakeside finish via steering on the actual streamed Rapier circuit', async (t) => {
  const w = await estateWorld(t),
    cam = new PerspectiveCamera(),
    p = w.player.position
  let menu, saved
  w.panel = (m) => {
    menu = m
  }
  w.save = () => {
    saved = structuredClone(w.progress.garage)
  }
  const tick = (n = 1) => {
    for (let i = 0; i < n; i++) w.update(1 / 30, cam)
  }
  const choose = (text) => {
    const row = menu.actions.find(([label]) => label === text)
    assert.ok(row, text + ' in ' + menu.title + ' ' + menu.actions.map((a) => a[0]))
    row[1]()
  }
  w.garage.panel()
  choose('前往跑车收藏馆')
  assert.ok(menu.atlas.jump(menu.atlas.destinations[0]))
  tick(15)
  w.press('KeyF')
  assert.equal(menu.title, '跑车收藏馆')
  assert.ok(!menu.actions.some(([name]) => name.includes('旅行车')))
  choose('湖蓝')
  assert.equal(saved.paints.rose, '#539baa')
  choose('取车出库')
  assert.equal(w.ride?.userData.vehicle, 'kart', w.prompt())
  let painted = 0
  w.ride.traverse((o) => {
    if (o.material?.name === 'BodyPaint') {
      assert.equal(o.material.color.getHex(), 0x539baa)
      painted++
    }
  })
  assert.ok(painted)
  const route = [...approach.slice(1), ...circuit.slice(1)]
  for (const [j, [x, z]] of route.entries()) {
    const limit = 120 + Math.ceil(Math.hypot(x - p.x, z - p.z) * 4)
    for (let i = 0; i < limit; i++) {
      if (w.near(x, z, j < 3 ? 2.35 : 4.7)) break
      const diff = Math.atan2(p.x - x, p.z - z) - w.ride.rotation.y
      const steer = Math.atan2(Math.sin(diff), Math.cos(diff))
      w.keys.clear()
      if (Math.abs(steer) > 0.04) w.keys.add(steer > 0 ? 'KeyA' : 'KeyD')
      if (w.speed < (Math.abs(steer) > 0.45 ? 4 : j < 3 ? 8 : 21)) w.keys.add('KeyW')
      tick()
    }
    assert.ok(
      w.near(x, z, 4.75),
      'stuck on ' + j + ' ' + [x, z] + ' from ' + p.toArray() + ' ' + w.speed + ' ' + w.prompt()
    )
  }
  const last = saved.laps?.rose.last
  assert.ok(last?.path.length > 1, w.prompt())
  assert.equal(last.sectors.length, 3)
  assert.equal(
    last.time,
    last.sectors.reduce((a, b) => a + b)
  )
  assert.equal(saved.best, last.time)
  w.keys.clear()
  tick(90)
  w.press('KeyF')
  assert.ok(!w.ride)
  assert.equal(w.vehicles.length, 1)
  w.bag.海岬竞速卡丁车 = 1
  w.garage.panel()
  choose('前往跑车收藏馆')
  assert.ok(menu.atlas.jump(menu.atlas.destinations[0]))
  tick(10)
  w.press('KeyF')
  choose('海岬竞速卡丁车')
  choose('象牙白')
  assert.equal(saved.paints.sprint, '#ded5bd')
  assert.equal(saved.paints.rose, '#539baa')
  assert.equal(saved.selected, 'sprint')
  assert.equal(w.vehicles.length, 1)
})

import { homes, street, nearestHome } from '@niumaverse/games/princess/client/quests/visits.js'
test('commission waypoints reach each original doorstep and all port speakers with Rapier', async (t) => {
  const w = await estateWorld(t)
  const { jump } = travel(w)
  const p = w.player.position
  const errors = []
  w.save = () => {}
  assert.equal(homes.length, 117)
  assert.equal(new Set(homes.map((s) => s.id)).size, 117)
  assert.equal(street.length, 6)
  for (const s of [...street, ...homes]) {
    const ok = jump(s)
    if (
      !ok ||
      !w.visits.prompt().includes(s.name) ||
      (s.kind != null && nearestHome(p, {}, true)?.id !== s.id)
    ) {
      errors.push([
        s.id,
        ok,
        ...[p.x - s.x, p.y - s.height, p.z - s.z].map((n) => +n.toFixed(1)),
        w.visits.prompt(),
      ])
    }
  }
  assert.deepEqual(errors, [])
})
test('commissions run inside furnished rooms, open the partition, return and record distinct contacts', async (t) => {
  const w = await estateWorld(t)
  const p = w.player.position,
    cam = new PerspectiveCamera()
  let page
  w.save = () => {}
  w.panel = (m) => {
    page = m
  }
  const tick = (n) => {
    for (let i = 0; i < n; i++) w.update(1 / 30, cam)
  }
  function visit(id) {
    w.commissions.track(id)
    const goal = page.atlas.destinations[0]
    assert.ok(page.atlas.jump(goal))
    tick(10)
    return goal
  }
  for (let i = 0; i < 4; i++) {
    const goal = visit('friends')
    assert.match(w.prompt(), /推门进入/)
    const before = p.clone(),
      size = w.physics.size()
    w.press('KeyF')
    tick(34)
    assert.ok(w.visits.inside)
    assert.ok(w.progress.commissions.visited[goal.id])
    assert.ok(Math.abs(p.y + 360) < 0.1)
    w.yaw = -0.61
    w.keys.add('KeyW')
    tick(19)
    w.keys.clear()
    assert.match(w.prompt(), /交谈 · /)
    w.press('KeyF')
    assert.match(page.body, /欢迎来到/)
    assert.equal(Object.keys(w.progress.commissions.met).length, i + 1)
    w.press('KeyF')
    assert.equal(Object.keys(w.progress.commissions.met).length, i + 1)
    p.set(0, -359.98, 0.3)
    w.yaw = 0
    w.keys.add('KeyW')
    tick(24)
    w.keys.clear()
    assert.ok(p.z > -1.35)
    w.press('KeyF')
    tick(22)
    w.keys.add('KeyW')
    tick(31)
    w.keys.clear()
    assert.ok(p.z < -2.5)
    w.keys.add('KeyS')
    for (let frame = 0; frame < 160 && p.z < 5.8; frame++) tick(1)
    w.keys.clear()
    assert.match(w.prompt(), /回到街上/, JSON.stringify(p))
    w.press('KeyF')
    tick(36)
    assert.ok(!w.visits.inside)
    assert.ok(p.distanceTo(before) < 0.2)
    assert.equal(w.physics.size(), size)
  }
  for (const id of ['friends', 'guest']) assert.ok(w.commissions.claim(id))
  for (let i = 0; i < 3; i++) {
    const s = visit('courier')
    w.press('KeyF')
    assert.ok(page.title.includes(s.name))
  }
  assert.ok(w.commissions.claim('courier'))
  w.bag.草原角鹿双角 = 1
  visit('collector')
  w.press('KeyF')
  page.actions.find((r) => r[0] === '陈列草原角鹿双角')[1]()
  assert.ok(w.progress.displayed)
  w.press('KeyF')
  page.actions.find((r) => r[0] === '取回标本')[1]()
  assert.equal(w.bag.草原角鹿双角, 1)
  assert.ok(w.commissions.claim('collector'))
})
