import { settings as shooterSettings } from '@niumaverse/games/shooter/shared/settings.ts'
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { BoxGeometry, Group, Mesh, Scene, Vector3 } from 'three/webgpu'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { compute } from '@niumaverse/engine/compute/index.js'
import { World } from '@niumaverse/engine/scene/world.js'
import { startSession } from '@niumaverse/games/shooter/client/index.js'
import { district } from '@niumaverse/games/shooter/client/district.js'
import { figure, advance } from '@niumaverse/games/shooter/client/infected.js'
import {
  roundTimer,
  waveKind,
  stats,
  phaseChange,
  clearWave,
  waveCount,
} from '@niumaverse/games/shooter/client/horde.js'
async function setup(t, session = false) {
  const physics = await simulation(
    await compute(new Response(readFileSync('build/wasm/engine.wasm'))),
    shooterSettings.physics
  )
  t.after(() => physics.destroy())
  const bytes = readFileSync('content/models/ruin_district.glb')
  const { scene } = await new GLTFLoader().parseAsync(
    bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength),
    ''
  )
  if (session) {
    const w = new World(shooterSettings, physics, { group: new Group(), pose() {}, eyeY: 1.5 }, () => {})
    w.bag = {}
    w.progress = {}
    w.save = () => {}
    w.owned = new Set()
    w.unlock = (id) => w.owned.add(id)
    startSession(w, scene, new Mesh(new BoxGeometry()), new Group())
    w.vehicles.forEach((v) => physics.vehicle(v))
    return w
  }
  const w = {
    scene: new Scene(),
    physics,
    player: new Group(),
    spawn() {
      physics.start(this.floor)
    },
    elapsed: 0,
    health: 100,
  }
  const sites = district(w, scene, new Mesh(new BoxGeometry()), new Group(), figure())
  return { w, ...sites }
}
test('all four Rapier barriers block, breach, reclose and leave usable portal landings', async (t) => {
  const { w, gates } = await setup(t)
  for (const g of gates) {
    const walk = (hp) => {
      g.hp = hp
      g.update(4)
      const p = new Vector3(g.x + g.dx * 2.35, 0.08, g.z + g.dz * 2.35)
      for (let i = 0; i < 80; i++)
        p.add(w.physics.move(p, { x: -g.dx * 0.06, y: -0.01, z: -g.dz * 0.06 }, 'npc').motion)
      return (p.x - g.x) * g.dx + (p.z - g.z) * g.dz
    }
    assert.ok(walk(4) > 0.25, g.name + ' closed')
    const distance = walk(0)
    assert.ok(distance < -1.5, g.name + ' breached ' + distance)
    assert.ok(walk(1) > 0.25, g.name + ' repaired')
    const p = new Vector3(g.exit.x, 0.06, g.exit.z)
    for (let i = 0; i < 30; i++)
      p.add(w.physics.move(p, { x: g.dx * 0.05, y: -0.01, z: g.dz * 0.05 }).motion)
    assert.ok(Math.hypot(p.x - g.exit.x, p.z - g.exit.z) > 1, g.name + ' outer exit ' + p.toArray())
  }
})
test('district ramps, water, rescue road and enemy movement use real scene colliders', async (t) => {
  const { w, gates, locks } = await setup(t)
  const { physics } = w
  const p = new Vector3(-20, 0.05, 16)
  const move = (x, z, n, kind = 'walk') => {
    for (let i = 0; i < n; i++)
      p.add(physics.move(p, { x, y: -0.01, z }, kind, kind === 'car' ? -Math.PI / 2 : 0).motion)
  }
  move(0, -0.06, 605)
  assert.ok(p.y > 6.3 && p.z < -16, p.toArray().join())
  move(0.06, 0, 100)
  assert.ok(p.x < -16)
  locks[0].open()
  move(0.06, 0, 100)
  assert.ok(p.x > -13, p.toArray().join())
  assert.ok(physics.ground(0, 0, 0, 0) < -1.5)
  p.set(45, 0.03, -7)
  move(0.1, 0, 85, 'car')
  assert.ok(p.x > 51, p.toArray().join())
  w.player.position.set(-2, 0.02, 22)
  for (let i = 0; i < 4; i++) {
    const g = gates[i],
      f = { ...stats('runner', 1), obj: figure(), lane: i, wait: 0, windup: 0, routeAt: 0 }
    f.obj.position.set(g.x + g.dx * 2.35, 0.08, g.z + g.dz * 2.35)
    w.health = 100
    for (let j = 0; j < 1200 && w.health === 100; j++) {
      w.elapsed += 1 / 30
      advance(w, f, gates[f.lane], 1 / 30)
      g.update(4)
    }
    assert.equal(g.hp, 0)
    assert.ok(w.health < 100, g.name + ' enemy reached player ' + f.obj.position.toArray())
  }
})
test('20 waves, boss phases and persistent one-time rewards', () => {
  const timer = roundTimer(),
    s = timer.state
  const w = {
    health: 40,
    bag: {},
    progress: {},
    unlock(id) {
      this.item = id
    },
    save() {},
  }
  for (let wave = 1; wave <= 20; wave++) {
    if (wave === 1) timer.tick(6, 0, 0)
    else timer.start()
    const list = []
    for (let i = 0; i < waveCount(wave); i++)
      timer.tick(1.2, 0, 0, (kind, lane) => list.push({ kind, lane }))
    assert.equal(list.length, 6 + 2 * wave)
    assert.equal(list[0].lane, (wave - 1) % 4)
    if (wave === 10 || wave === 20) {
      assert.equal(list[0].kind, wave === 10 ? 'sentinel' : 'titan')
      const boss = stats(waveKind(wave, 0), wave)
      for (const [pct, n] of [
        [0.74, 3],
        [0.49, 3],
        [0.24, 5],
        [0.08, 0],
      ]) {
        boss.health = boss.maximum * pct
        assert.equal(phaseChange(boss), n)
      }
    }
    timer.tick(0.1, 1, 0)
    assert.equal(s.rest, 0)
    timer.tick(0.1, 0, 0, null, (n) => clearWave(w, n))
    assert.equal(s.rest, 6)
  }
  assert.equal(w.progress.best, 20)
  assert.equal(w.item, 'weapon_skin_ruins')
  clearWave(w, 1)
  assert.equal(w.bag['废墟急救包'], 12)
  assert.equal(w.bag['六角庭灯'], 4)
  assert.equal(w.health, 100)
})
test('ruins progression links shared rewards, four portals, survivors and vehicle extraction', async (t) => {
  const w = await setup(t, true),
    p = w.player.position
  const tick = (dt) => {
    w.elapsed += dt
    w.physics.advance(dt)
    w.ticks.forEach((fn) => fn(w.elapsed, dt))
  }
  w.press('KeyG')
  for (let i = 0; i < 500 && !w.progress.best; i++) {
    tick(1 / 30)
    for (const f of w.enemies) if (f.obj.visible) w.pulse(p.clone(), f)
  }
  assert.equal(w.progress.best, 1)
  assert.equal(w.bag['废墟急救包'], 3)
  assert.ok(w.owned.has('navy_cap'))
  w.health = 45
  w.press('Digit5')
  assert.equal(w.health, 90)
  assert.equal(w.bag['废墟急救包'], 2)
  for (const [x, z] of [
    [-26, 10],
    [1, -28],
    [9, 27],
    [27, -8],
  ]) {
    p.set(x, 0.03, z)
    w.press('KeyE')
    assert.ok(Math.max(Math.abs(p.x), Math.abs(p.z)) >= 36)
    const landing = p.clone()
    if (x !== 27) {
      const person = w.markers.find((m) => m.name === '幸存者' && m.object.visible)
      p.set(person.x, 0.03, person.z)
      w.press('KeyF')
      assert.ok(!person.object.visible)
      p.copy(landing)
      w.press('KeyE')
      assert.ok(w.near(x, z, 2))
    }
  }
  p.set(45, 0.02, -5)
  w.press('KeyF')
  assert.ok(w.ride)
  w.keys.add('KeyW')
  for (let i = 0; i < 100 && !w.complete; i++) {
    w.move(1 / 60)
    tick(1 / 60)
  }
  assert.match(w.complete, /三名幸存者已撤离/)
})
