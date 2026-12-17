import test from 'node:test'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { gunzipSync } from 'node:zlib'
import { poseLibrary } from '@niumaverse/games/princess/client/motion.js'
import { companion } from '@niumaverse/games/princess/client/combat/companion.js'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { Group, Scene, Vector3 } from 'three/webgpu'
import { combat } from '@niumaverse/games/princess/client/combat/combat.js'
import { practice } from '@niumaverse/games/princess/client/combat/practice.js'
import { targeting } from '@niumaverse/games/princess/client/target.js'
import { normalize } from '@niumaverse/games/princess/shared/combat/loadout.mjs'
import { files, decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import rules from '../content/rules/combat.json' with { type: 'json' }
function setup(rank = 1) {
  const w = {
    player: new Group(),
    scene: new Scene(),
    elapsed: 1,
    yaw: 0,
    pitch: 0.03,
    health: 100,
    grounded: true,
    enemies: [],
    progress: { credits: 20, crystals: 65 },
    keys: new Set(),
    gather: { active: false },
    markers: [],
    ticks: [],
    save() {},
    defeated() {},
    physics: { clear: () => true, pick() {}, ground: () => 0 },
    elevation: () => 0,
    near(x, z, r) {
      return Math.hypot(x - this.player.position.x, z - this.player.position.z) < r
    },
  }
  const book = { message() {}, level: () => rank }
  const g = (w.combat = combat(w, book, targeting(w)))
  w.range = practice(w, book)
  w.cast = (f) => g.cast(0, f)
  function foe(x, z) {
    const obj = new Group()
    obj.position.set(x, 0, z)
    const f = { obj, size: 1.5, health: 1000, kind: 1, level: 1 }
    w.enemies.push(f)
    return f
  }
  function tick(dt) {
    w.elapsed += dt
    for (const cb of w.ticks) cb(w.elapsed, dt)
  }
  return { w, g, tick, foe }
}

test('all 24 class and 5 support skills resolve, show the original artwork and respect cooldowns', () => {
  const seen = new Set()
  for (let i = 0; i < 3; i++)
    for (let id = 0; id < 13; id++) {
      const s = rules.skills[i][id]
      seen.add(s.icon)
      assert.match(readFileSync('content/icons/skills/' + s.icon, 'utf8'), /<svg/)
      const { g, w, foe } = setup()
      g.store.change('equip', i)
      w.health = 40
      const f = foe(0, -2)
      assert.ok(g.cast(id), s.name)
      assert.ok(Math.abs(g.left(id) - s.time) < 0.001, s.name)
      assert.equal(g.cast(id), false)
      assert.equal(f.health, 1000 - s.base, s.name)
      if (id === 5) assert.equal(w.health, 85)
      if (i === 1 && id === 11) assert.equal(w.health, 62)
    }
  assert.equal(seen.size, 29)
})

test('allied effects share cooldowns, growth and training costs persist atomically', () => {
  const { w, g } = setup(20)
  const set = g.store.change
  assert.equal(set('gear', 'spring_ring', 'ring'), '')
  set('gear', 'tide_top', 'top')
  w.health = 5
  g.cast(5)
  assert.equal(w.health, 64)
  set('equip', 2)
  assert.equal(g.left(5), 18)
  for (let i = 1; i < 5; i++) assert.equal(set('level'), '')
  for (let i = 0; i < 10; i++) assert.equal(set('stars'), '')
  assert.equal(w.progress.credits, 0)
  assert.equal(w.progress.crystals, 0)
  assert.equal(g.store.view().power, 484)
  assert.ok(set('level'))
  assert.ok(set('stars'))
  assert.ok(set('finish', 'gold'))
  assert.ok(set('gear', 'dawn_ring', 'pants'))
  w.owned = ['weapon_skin_runner']
  assert.equal(set('finish', 'gold'), '')
  assert.equal(set('switch', 10, 1), '')
  assert.deepEqual(g.store.current().order, [0, 10, 12, 1, 2, 3, 4, 11])
  assert.ok(set('switch', 10, 0))
  set('equip', 1)
  w.progress.credits = 2
  const before = structuredClone(w.progress)
  w.save = () => {
    throw Error('Quota')
  }
  assert.ok(set('level'))
  assert.ok(set('equip', 2))
  assert.deepEqual(w.progress, before)
})

test('projecting legacy skill keys and slots keeps newer spending and rejects unknown fields', () => {
  const settings = {
    gear_level_sword: 2,
    gear_level_bow: 5,
    refinement_bow: 7,
    estate_weapon: 2,
    estate_combat_gear: { top: 'stone_top', pants: 'bad', ring: 'spring_ring', secret: 'private' },
    estate_combat_bar: [0, 1, 2, 3, 4, 5, 6, 9],
    gear_finish_staff: 'dusk',
  }
  const row = decodeLegacy(files[0], { format: 'morph-space', version: 3, items: {}, settings })
  const journal = decodeLegacy(files[1], {
    format: 'lakeside_journal',
    version: 1,
    camps: {},
    targets: 5,
    sword_hits: 17,
  })
  const state = { credits: 0, swordRank: 4 }
  const profile = { games: { princess: state }, imported: ['space', 'estate'] }
  migrate(profile, [row, journal])
  assert.deepEqual(state.combat.gear, { top: 'stone_top', ring: 'spring_ring' })
  assert.equal(state.combat.equipped, 2)
  assert.equal(state.combat.arms[0].level, 4)
  assert.equal(state.combat.arms[1].finish, 'dusk')
  assert.equal(state.combat.arms[2].stars, 7)
  assert.equal(state.swordHits, 17)
  assert.equal(state.targets, 5)
  assert.equal(state.credits, 0)
  state.combat.order[7] = 12
  migrate(profile, [row, journal])
  assert.equal(state.combat.order[7], 12)
  assert.deepEqual(normalize({ estate_combat_bar: [0, 1, 1, 2, 3, 4, 5, 6] }).order, rules.order)
})

test('three-hit combo cleaves forward, lane preview excludes cover, burning snapshots at release', () => {
  const { foe, g, tick, w } = setup()
  const a = foe(0, -2),
    b = foe(1.4, -1.6),
    rear = foe(0, 1),
    wall = foe(-0.1, -2)
  w.physics.clear = (_, p) => p.x >= 0
  for (let i = 1; i <= 3; i++) {
    assert.ok(g.cast(0))
    assert.equal(g.chain, i)
    assert.equal(b.health, i === 3 ? 966 : 1000)
    tick(0.56)
  }
  assert.equal(rear.health, 1000)
  assert.equal(a.health, 898)
  assert.equal(wall.health, 1000)
  g.press('Digit5')
  assert.deepEqual(g.preview.hits, [a, b])
  g.cancel()
  g.release('Digit5')
  assert.equal(g.left(10), 0)
  g.press('KeyR')
  g.release('KeyR')
  assert.equal(a.health, 826)
  assert.equal(g.left(11), 12)
  g.store.change('equip', 1)
  assert.equal(g.left(11), 0)
  for (let i = 0; i < 4; i++) tick(1)
  assert.equal(a.health, 799)
  assert.equal(a.burning, null)
})

test('dodge drains one continuous reserve, blocks an incoming strike and respects the last substep', () => {
  const { w, g, foe, tick } = setup()
  const a = foe(0, -1.5)
  g.store.change('gear', 'light_pants', 'pants')
  g.engage(a, 1.5)
  tick(0.39)
  g.press('ArrowLeft')
  tick(0.1)
  g.press('ArrowLeft')
  g.engage(a, 1.5)
  assert.equal(w.health, 100)
  assert.equal(g.endurance, 55)
  let x = 0
  for (let i = 0; i < 3; i++) {
    const v = new Vector3()
    g.steer(v, 0.1)
    x += v.x * 0.1
  }
  assert.ok(Math.abs(x + 12.8 * 0.27) < 1e-5)
  assert.ok(Math.abs(g.endurance - 55.3) < 1e-6)
  g.store.change('gear', 'stone_top', 'top')
  g.receive(20)
  assert.equal(w.health, 82)
  g.cast(7)
  g.receive(20)
  assert.equal(w.health, 76)
  g.cast(8)
  assert.equal(g.endurance, 100)
})

test('range loans never replace equipped gear, hit credits use a reset timer and roll back on failure', () => {
  const { w, g, tick } = setup()
  w.player.position.set(-33, 3, 36.5)
  tick(0.1)
  assert.ok(w.range.take())
  assert.equal(g.store.current().equipped, 1)
  assert.equal(w.progress.combat.equipped, 0)
  const f = w.practice[0]
  w.range.strike(f, 0.1)
  w.range.strike(f, 0.1)
  assert.equal(w.progress.credits, 21)
  tick(0.45)
  assert.equal(f.disc.rotation.x, -1.48)
  tick(1.1)
  assert.equal(f.health, 1)
  assert.equal(f.disc.position.y, 1.32)
  w.save = () => {
    throw Error('full')
  }
  w.range.strike(f, 0.1)
  assert.equal(w.progress.credits, 21)
  w.player.position.set(0, 0, 0)
  tick(0.1)
  assert.equal(g.store.current().equipped, 0)
  assert.equal(w.practice.length, 0)
})
test('real companion models fly independently, obey visibility and never renew their own engagement', async () => {
  const { w, g, tick, foe } = setup()
  const bank = gunzipSync(readFileSync('content/rigs/fauna.rig'))
  const start = 4 + bank.readUInt32LE()
  const hunt = JSON.parse(readFileSync('content/tables/hunt.json'))
  hunt.clips = poseLibrary({
    meta: JSON.parse(bank.toString('utf8', 4, start)),
    read([at, len]) {
      const pos = bank.byteOffset + start + at
      return new Float32Array(bank.buffer.slice(pos, pos + len))
    },
  })
  const models = {}
  for (const kind of [21, 54]) {
    const id = hunt.species[kind][1]
    const file = readFileSync('content/models/' + id + '.glb')
    models[id] = (
      await new GLTFLoader().parseAsync(
        file.buffer.slice(file.byteOffset, file.byteOffset + file.byteLength),
        ''
      )
    ).scene
  }
  w.clean = []
  w.pet = companion(w, { level: () => 1, message() {} }, hunt, { model: async (id) => models[id] })
  const set = g.store.change
  const view = w.scene.getObjectByName('EstateCompanion')
  assert.ok(set('pet', 'not-in-catalog'))
  set('pet', 'river_kingfisher')
  set('pet', 'star_moth')
  await Promise.resolve()
  const a = foe(0, -4),
    b = foe(3, -4)
  tick(0.6)
  assert.equal(view.children.length, 1)
  assert.ok(view.visible && view.getObjectByName('AntennaR'))
  assert.equal(a.health, 1000)
  w.target = b
  w.pet.engage(a)
  w.pet.engage(b)
  tick(0.35)
  assert.equal(b.health, 978)
  assert.equal(a.health, 1000)
  assert.equal(w.target, b)
  w.physics.clear = () => false
  tick(2.2)
  assert.equal(b.health, 978)
  w.physics.clear = () => true
  tick(0.21)
  assert.equal(b.health, 956)
  tick(5.4)
  tick(0.2)
  assert.equal(b.health, 956)
  set('assist', 0)
  g.receive(1, a)
  tick(0.7)
  assert.equal(a.health, 1000)
  set('pet', 'river_kingfisher')
  set('assist', 1)
  await Promise.resolve()
  g.receive(1, a)
  tick(0.6)
  assert.equal(a.health, 988)
  assert.ok(!view.getObjectByName('AntennaR'))
  w.gather.active = true
  tick(0.05)
  assert.ok(!view.visible)
  w.gather.active = false
  tick(2.5)
  assert.equal(a.health, 988)
  assert.ok(view.visible)
  set('pet', '')
  assert.ok(!view.visible && !view.children.length)
  w.clean.forEach((fn) => fn())
  assert.ok(!w.scene.getObjectByName('EstateCompanion'))
})
