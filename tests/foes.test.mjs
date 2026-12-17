import assert from 'node:assert/strict'
import test from 'node:test'
import { clearSight } from '@niumaverse/games/princess/client/scenery.js'
import { Matrix4, InstancedMesh, Group, Scene, Vector3 } from 'three/webgpu'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { enemies, swept } from '@niumaverse/games/princess/client/combat/foes.js'
import { covers, pattern, profile } from '@niumaverse/games/princess/client/combat/pattern.js'
import { footprint, telegraphs } from '@niumaverse/games/princess/client/combat/telegraph.js'
import { ward } from '@niumaverse/games/princess/client/combat/ward.js'
import hunt from '../content/tables/hunt.json' with { type: 'json' }
import moves from '../content/tables/moves.json' with { type: 'json' }

function foe(kind) {
  const [name, , max, size, speed, tier] = hunt.species[kind]
  return {
    kind,
    name,
    max,
    size,
    speed,
    tier,
    level: 1,
    health: max,
    obj: new Group(),
    home: new Vector3(),
  }
}
async function stage(t, kind, d) {
  const f = foe(kind)
  const physics = await simulation({ reset() {} })
  t.after(() => physics.destroy())
  physics.start(0)
  const w = {
    physics,
    floor: 0,
    elapsed: 0,
    scene: new Scene(),
    ticks: [],
    clean: [],
    enemies: [f],
    player: new Group(),
    elevation: () => 0,
  }
  const p = w.player.position
  p.z = d
  w.near = (x, z, r) => Math.hypot(x - p.x, z - p.z) < r
  const damages = []
  const think = enemies(w, (n) => damages.push(n))
  const step = (dt) => {
    w.elapsed += dt
    think(f, p.distanceTo(f.obj.position), dt)
  }
  return { w, f, p, step, damages }
}
test('all 74 pattern users match the move guide, produce finite terrain projections and lock the aim point', () => {
  const seen = new Set()
  const w = { scene: new Scene(), vault: true, floor: -360 }
  for (let id = 10; id < hunt.species.length; id++) {
    const f = foe(id)
    const spec = profile(f)
    seen.add(spec.move)
    assert.equal(spec.title, moves[id])
    const p = new Vector3(0.7, 0, 2)
    const a = pattern(f, p, 0)
    assert.ok(covers(a, p), f.name)
    const mark = footprint(w, a)
    mark.update(0.21)
    for (const attr of Object.values(mark.mesh.geometry.attributes))
      assert.ok(attr.array.every(Number.isFinite))
    p.set(11, 0, 20)
    assert.ok(!covers(a, p))
    assert.ok(covers(a, a.aim))
    mark.dispose()
    assert.equal(w.scene.children.length, 0)
  }
  assert.equal(seen.size, 12)
})
test('tide ring leaves an actual safe core, blocks vertical hits and alternates with near bursts', () => {
  const f = foe(43)
  const aim = new Vector3(0, 0, 2.7)
  const near = pattern(f, aim, 0)
  assert.ok(covers(near, f.home))
  f.surge = near.surge
  const a = pattern(f, aim, 2)
  assert.ok(!covers(a, f.home))
  assert.ok(covers(a, new Vector3(1.83, 0, 0)))
  assert.ok(covers(a, new Vector3(8.4, 0, 0)))
  assert.ok(!covers(a, new Vector3(8.41, 0, 0)))
  assert.ok(!covers(a, new Vector3(2, 3.61, 0)))
  const cue = footprint({ vault: true, floor: 0, scene: new Scene() }, a)
  const attr = cue.mesh.geometry.getAttribute('position')
  for (let i = 0; i < attr.count; i++) assert.ok(Math.hypot(attr.getX(i), attr.getZ(i)) > 1.829)
  cue.dispose()
})
test('overlapping enraged fire fans deal damage once and a sidestep evades the next strike', async (t) => {
  const { f, w, p, step, damages } = await stage(t, 44, 3.1)
  f.health = f.max / 2
  step(0.01)
  assert.equal(f.warning.angry, true)
  assert.equal(f.warning.zones.length, 6)
  assert.equal(f.warning.zones[0].radius, 2.36 * 1.18)
  const cues = telegraphs(w, () => {})
  cues.sync(w.elapsed)
  assert.equal(w.scene.children.length, 1)
  step(1.13)
  assert.deepEqual(damages, [21])
  cues.sync(w.elapsed)
  assert.equal(w.scene.children.length, 0)
  step(1.23)
  assert.equal(f.warning.surge, false)
  p.z = -5
  step(1.13)
  assert.deepEqual(damages, [21])
})
test('tiger retargets from its landing, sweeps each lane once and exposes itself after the second pounce', async (t) => {
  const { w, f, step, p, damages } = await stage(t, 7, 10)
  step(0.01)
  assert.equal(f.warning.duration, 0.86)
  for (let i = 0; i < 81; i++) step(1 / 60)
  assert.equal(f.warning.duration, 0.62)
  assert.ok(Math.abs(f.warning.origin.z - 12.6) < 0.08)
  assert.equal(f.warning.heading.z, -1)
  assert.deepEqual(damages, [23])
  p.x = 3
  for (let i = 0; i < 68; i++) step(1 / 60)
  assert.deepEqual(damages, [23])
  assert.ok(f.exposed - w.elapsed > 2.1)
  assert.ok(swept(new Vector3(), new Vector3(0, 0, 9), new Vector3(0, 0, 1), new Vector3(0, 0, 5)))
})
test('Rapier stops a committed pounce at a new barrier and prevents contact behind it', async (t) => {
  const { w, f, step, damages } = await stage(t, 7, 10)
  step(0.01)
  w.physics.prop(0, 1.5, 5, 8, 3, 0.4)
  for (let i = 0; i < 151; i++) step(1 / 60)
  assert.ok(f.obj.position.z > 4 && f.obj.position.z < 4.8)
  assert.deepEqual(damages, [])
})
test('west rune must precede east, expires at 24 seconds and clears when the actor retires', async (t) => {
  const { w, f, p } = await stage(t, 6, 0)
  const shield = ward(w, { message() {} }, new Group())
  w.scene.add(f.obj)
  shield.raise(f)
  p.set(9, 0, 2)
  assert.equal(shield.take(), false)
  p.x = -9
  assert.ok(shield.take())
  assert.equal(shield.marks()[0].name, '东符石')
  w.elapsed = 24
  for (const tick of [...w.ticks]) tick(w.elapsed)
  assert.equal(shield.marks()[0].name, '西符石')
  f.obj.visible = false
  for (const tick of [...w.ticks]) tick(w.elapsed)
  assert.equal(shield.marks().length, 0)
  assert.equal(f.shielded, false)
  w.clean.forEach((fn) => fn())
})
test('distant groves simplify crowns and hide sprigs until the player returns', () => {
  const far = {},
    near = { userData: { distant: far } }
  const crown = { geometry: near, userData: { nearGeometry: near } }
  const sprigs = { visible: true, userData: { nearGeometry: { userData: {} } } }
  const tile = { col: 0, row: 0, stems: [], plants: { children: [crown, sprigs] } }
  const view = (x) => clearSight([tile], new Vector3(x, 3, 7), new Vector3(x, 0, 2))
  view(-56)
  assert.equal(crown.geometry, far)
  assert.equal(sprigs.visible, false)
  view(-51)
  assert.equal(crown.geometry, far)
  view(-44)
  assert.equal(crown.geometry, near)
  assert.equal(sprigs.visible, true)
})
test('camera occlusion only changes the near crown and restores its exact transform', () => {
  const mesh = new InstancedMesh(undefined, undefined, 2)
  const pose = new Matrix4().makeRotationY(1).setPosition(0, 1, 5)
  mesh.setMatrixAt(0, pose)
  const initial = mesh.instanceMatrix.array.slice()
  const stem = { x: 0, y: 1, z: 5, scale: 1, index: 0, crown: [mesh] }
  const tiles = [{ stems: [stem] }]
  clearSight(tiles, new Vector3(0, 6, 10), new Vector3())
  assert.notDeepEqual(mesh.instanceMatrix.array, initial)
  assert.deepEqual(mesh.instanceMatrix.array.slice(16), initial.slice(16))
  clearSight(tiles, new Vector3(0, 6, -10), new Vector3())
  assert.deepEqual(mesh.instanceMatrix.array, initial)
  mesh.dispose()
})
