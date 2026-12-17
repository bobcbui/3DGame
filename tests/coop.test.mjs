import test from 'node:test'
import assert from 'node:assert/strict'
import { Group, Scene, Vector3 } from 'three/webgpu'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { hunting } from '@niumaverse/games/princess/client/hunt.js'
import { sharedHunt } from '@niumaverse/games/princess/client/coop/hunt.js'
import { ward } from '@niumaverse/games/princess/client/combat/ward.js'
import { journal, key } from '@niumaverse/games/princess/client/journal.js'
import { normalize } from '@niumaverse/games/princess/shared/combat/loadout.mjs'
import hunt from '../content/tables/hunt.json' with { type: 'json' }

async function stage(t, kind = 7, beasts = [[-900000, 0, 0, kind, 1]]) {
  const physics = await simulation({ reset() {}, waypoint: (_, p) => p })
  physics.start(0)
  t.after(() => physics.destroy())
  const members = new Map(
    [1, 2, 3].map((id) => [
      id,
      { id, name: '旅人' + id, mode: 'walk', ready: true, target: new Vector3(0, 0, 3) },
    ])
  )
  const packets = [],
    worlds = []
  for (const id of [1, 2, 3]) {
    const w = {
      physics,
      health: 100,
      elapsed: 1,
      player: new Group(),
      enemies: [],
      markers: [],
      ticks: [],
      clean: [],
      scene: new Scene(),
      progress: {},
      bag: {},
      elevation: () => 0,
      save() {},
      unlock() {},
      reward() {},
      onPulse() {},
      atlas: { camps: Array(4).fill([0, 0]) },
      combat: {
        available: () => true,
        restore(n) {
          w.health = Math.min(w.health + n, 100)
        },
        reset() {},
        receive(n) {
          w.health -= n
        },
        store: { current: () => normalize() },
      },
    }
    const book = journal(w, [])
    hunting(w, { ...hunt, beasts }, book)
    w.ward = ward(w, book, new Group())
    const room = {
      self: id,
      hosting: id === 1,
      members,
      changed() {},
      request: (msg) => worlds[0].sharedHunt.request(id, structuredClone(msg)),
      broadcast: (msg) => {
        packets.push(structuredClone(msg))
        for (const other of worlds.slice(1))
          if (members.has(other.id)) other.sharedHunt.apply(structuredClone(msg))
      },
    }
    w.id = id
    w.sharedHunt = sharedHunt(w, room)
    worlds.push(w)
  }
  const [host, guest, other] = worlds
  const sim = host.sharedHunt
  function step(dt = 0.1) {
    for (const w of worlds) w.elapsed += dt
    sim.advance(dt)
    sim.sync()
  }
  step()
  return { host, guest, other, sim, worlds, members, step, packets, f: host.herd.animals[0] }
}
const hit = { hunt: 'hit', uid: '-900000/0', rank: 1, level: 1, stars: 0, weapon: 0, slot: 0 }

test('shared hunt validates hits, grants only contributors, replays a lost delivery once', async (t) => {
  const { host, guest, other, sim, members, f, packets } = await stage(t)
  const m = members.get(2)
  for (const bad of [
    { rank: 21 },
    { level: 10 },
    { stars: 200 },
    { slot: 5 },
    { ring: 'bogus' },
    { weapon: 99 },
    { uid: 'vault/0' },
  ])
    sim.request(2, { ...hit, ...bad })
  m.target.z = 12
  sim.request(2, hit)
  m.target.z = 3
  m.mode = 'private'
  sim.request(2, hit)
  m.mode = 'walk'
  guest.sharedHunt.assist(f, 'star_moth')
  assert.equal(f.health, f.max)
  guest.sharedHunt.strike(f, 0, 0)
  sim.request(2, hit)
  assert.equal(f.health, f.max - 34)
  guest.sharedHunt.assist(f, 'star_moth')
  guest.sharedHunt.assist(f, 'star_moth')
  assert.equal(f.health, f.max - 56)
  members.delete(2)
  sim.dropped(2)
  f.health = 4
  other.sharedHunt.strike(f, 0, 0)
  assert.equal(f.health, 0)
  assert.equal(host.progress.boss, 0)
  assert.equal(host.progress.guards.boss_vault_00, undefined)
  assert.equal(guest.progress.hunt, 0)
  assert.equal(other.progress.boss, 1)
  assert.equal(other.bag[key], 1)
  assert.deepEqual(
    sim.report.players.map((p) => p.hits),
    [2, 1]
  )
  members.set(2, m)
  sim.joined(2)
  const replay = packets.find((p) => p.hunt === 'reward' && p.to === 2)
  guest.sharedHunt.apply(replay)
  sim.joined(2)
  assert.equal(packets.filter((p) => p.hunt === 'reward' && p.to === 2).length, 1)
  assert.equal(guest.progress.hunt, 1)
  assert.equal(guest.bag[key], 1)
  assert.equal(guest.progress.guards.boss_vault_00, true)
  assert.equal(other.bag[key], 1)
  assert.equal(host.bag[key], undefined)
})

test('shared tiger telegraphs preserve identity, sweep each nearby player once and respect private instances', async (t) => {
  const { guest, host, other, members, step, f } = await stage(t)
  const twin = guest.herd.animals[0],
    a = twin.warning
  assert.equal(a.title, '伏身蓄势')
  assert.deepEqual(a.heading.toArray(), f.warning.heading.toArray())
  step()
  assert.equal(twin.warning, a)
  members.get(3).mode = 'private'
  for (let i = 0; i < 27; i++) step(0.05)
  assert.equal(guest.health, 77)
  assert.equal(host.health, 77)
  assert.equal(other.health, 100)
  assert.equal(twin.warning.title, '再扑')
})

test('shared trail enforces the rune order, timeout, participation, and wave id', async (t) => {
  const { host, guest, other, members, sim, step } = await stage(t)
  guest.sharedHunt.begin(3)
  for (const m of members.values()) m.target.set(99, 0, -4773)
  step()
  const giant = host.herd.party[1],
    twin = guest.herd.party[1]
  assert.equal(giant.kind, 6)
  giant.health = giant.max / 2 + 1
  guest.sharedHunt.strike(twin, 0, 0)
  step()
  assert.ok(twin.shielded)
  const stones = guest.ward.snapshot().stones
  const move = (id, i) => members.get(id).target.fromArray(stones[i])
  move(3, 1)
  other.sharedHunt.rune(twin, 1)
  other.sharedHunt.rune(twin, 0)
  assert.equal(host.ward.snapshot().next, 0)
  move(3, 0)
  other.sharedHunt.rune(twin, 0)
  step()
  assert.equal(guest.ward.snapshot().next, 1)
  host.elapsed += 25
  move(2, 1)
  guest.sharedHunt.rune(twin, 1)
  assert.equal(host.ward.snapshot().next, 0)
  other.sharedHunt.rune(twin, 0)
  guest.sharedHunt.rune(twin, 1)
  step()
  assert.equal(twin.shielded, false)
  assert.ok(twin.stagger > guest.elapsed)
  giant.health = 1
  members.get(2).target.copy(giant.obj.position).z += 2
  guest.sharedHunt.strike(twin, 0, 0)
  assert.equal(guest.progress.hunt, 1)
  assert.equal(other.progress.hunt, 1)
  assert.equal(host.progress.hunt, 0)
  assert.deepEqual(
    sim.report.players.map((p) => p.runes),
    [1, 1]
  )
  const prior = sim.wave
  for (const m of members.values()) m.target.set(0, 0, 0)
  guest.sharedHunt.begin(3)
  members.get(2).target.set(99, 0, -4773)
  step()
  assert.ok(sim.wave > prior)
  sim.request(2, { ...hit, uid: giant.uid, wave: prior })
  assert.equal(host.herd.party[1].health, giant.max)
})

test('three burn ticks continue while the host has a panel open, and do not refresh pet range', async (t) => {
  const { host, guest, sim, f, members } = await stage(t)
  guest.sharedHunt.strike(f, 1, 3)
  const hp = f.health,
    b = f.burning.damage
  for (const m of members.values()) m.mode = 'private'
  for (let i = 0; i < 31; i++) sim.idle(0.1)
  assert.equal(f.health, hp - b * 3)
  assert.equal(f.burning, null)
  host.elapsed += 5
  members.get(2).mode = 'walk'
  sim.advance(0.01)
  guest.sharedHunt.assist(f, 'river_kingfisher')
  assert.equal(f.health, hp - b * 3)
  sim.dispose()
  assert.equal(f.health, f.max)
  assert.equal(f.contributors, null)
})
test('花潮 checks ally distance, line of sight, private areas and resonance cooldown', async (t) => {
  const { host, guest, other, members, sim } = await stage(t)
  host.health = other.health = guest.health = 50
  members.get(3).target.x = 6.1
  guest.sharedHunt.bloom()
  assert.equal(host.health, 72)
  assert.equal(guest.health, 50)
  assert.equal(other.health, 50)
  guest.sharedHunt.bloom()
  assert.equal(host.health, 72)
  members.get(3).target.x = 5.9
  guest.sharedHunt.resonate(1)
  guest.sharedHunt.bloom()
  assert.equal(other.health, 72)
  assert.equal(host.health, 94)
  guest.sharedHunt.resonate(1)
  guest.sharedHunt.bloom()
  assert.equal(host.health, 94)
  host.elapsed += 16
  members.get(3).mode = 'private'
  host.physics.clear = () => false
  sim.request(2, { hunt: 'bloom', amount: 100, allies: [3] })
  assert.equal(host.health, 94)
  assert.equal(other.health, 72)
})
test('guarded chests unlock for the room only when both guards fall, with individual drops', async (t) => {
  const { host, guest, other, sim, f } = await stage(t, 1, [
    [130, 0, 0, 1, 1],
    [130, 2, 0, 1, 1],
  ])
  const second = host.herd.animals[1]
  f.health = second.health = 1
  sim.request(2, { ...hit, uid: f.uid })
  for (const w of [host, guest, other]) assert.ok(!w.progress.guards.meadow_cache)
  sim.request(3, { ...hit, uid: second.uid })
  for (const w of [host, guest, other]) assert.ok(w.progress.guards.meadow_cache)
  assert.equal(guest.progress.hunt, 1)
  assert.equal(other.progress.hunt, 1)
  assert.equal(host.progress.hunt, 0)
})
test('a failed local save cannot consume a receipt or duplicate loot on retry', async (t) => {
  const { guest } = await stage(t)
  const msg = { hunt: 'reward', uid: hit.uid, rank: 1, stamp: '3'.repeat(32), to: 2, cleared: true }
  guest.reward = () => {
    throw Error('quota')
  }
  assert.throws(() => guest.sharedHunt.apply(msg), /quota/)
  assert.deepEqual(guest.bag, {})
  assert.equal(guest.progress.boss, 0)
  assert.ok(!guest.progress.guards.boss_vault_00)
  guest.reward = () => {}
  guest.sharedHunt.apply(msg)
  assert.equal(guest.bag[key], 1)
  assert.equal(guest.progress.boss, 1)
})
