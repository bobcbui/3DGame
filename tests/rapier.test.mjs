import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { compute } from '@niumaverse/engine/compute/index.js'
import { Vector3 } from 'three/webgpu'
const binary = readFileSync('build/wasm/engine.wasm')
async function make(t) {
  const sim = await simulation(await compute(new Response(binary)))
  t.after(() => sim.destroy())
  return sim
}
const step = (sim, p, x = 0, y = -0.01, z = 0, kind = 'walk') => {
  const result = sim.move(p, { x, y, z }, kind)
  p.add(result.motion)
  return result.grounded
}
test('Rapier capsule stands on floor, climbs a curb and stops at a wall', async (t) => {
  const sim = await make(t)
  sim.box(1.5, 0.11, 0, 1, 0.22, 4)
  sim.box(3, 1, 0, 0.2, 2, 4)
  sim.start(0)
  const p = new Vector3(0, 0.04, 0)
  for (let i = 0; i < 150; i++) step(sim, p)
  assert.ok(p.y >= 0 && p.y < 0.04, JSON.stringify(p))
  for (let i = 0; i < 30; i++) step(sim, p, 0.05)
  assert.ok(p.y > 0.21 && p.x > 1.27, JSON.stringify(p))
  for (let i = 0; i < 80; i++) step(sim, p, 0.05)
  assert.ok(p.x >= 2.5 && p.x <= 2.68, JSON.stringify(p))
  const distance = sim.distance({ x: 0, y: 1, z: 0 }, { x: 1, y: 0, z: 0 }, 5)
  assert.ok(distance > 2.64 && distance < 2.8)
})
test('Rapier placement probes respect rotation and ignore only the item being moved', async (t) => {
  const sim = await make(t)
  sim.start(0)
  const body = sim.prop(0, 1, 0, 0.5, 2, 0.5)
  const wall = sim.prop(1.2, 1, 0, 0.25, 2, 3)
  const probe = (yaw = 0, ignore = []) => sim.vacant(0, 1, 0, 2.7, 1, 0.3, yaw, ignore)
  assert.equal(probe(), false)
  assert.equal(probe(0, [body]), false)
  assert.equal(probe(Math.PI / 2), false)
  assert.equal(probe(Math.PI / 2, [body]), true)
  sim.remove(wall)
  assert.equal(probe(0, [body]), true)
  sim.remove(body)
  assert.equal(probe(), true)
})
test('Rapier head clearance, elevated deck, car and boat shapes', async (t) => {
  const sim = await make(t)
  sim.box(0, 2.2, 0, 20, 0.4, 20)
  sim.box(0, 1, -4, 6, 2, 0.22)
  sim.start(0)
  assert.ok(Math.abs(sim.ground(0, 2.41, 0, 0) - 2.4) < 0.01)
  const p = new Vector3(0, 0.02, 0)
  for (let i = 0; i < 20; i++) step(sim, p, 0, 0.06)
  assert.ok(p.y > 0.32 && p.y < 0.43, JSON.stringify(p))
  for (const kind of ['car', 'boat']) {
    p.set(0, 0.05, 0)
    for (let i = 0; i < 80; i++) step(sim, p, 0, 0, -0.1, kind)
    assert.ok(p.z > -2.15 && p.z < -1.7, JSON.stringify(p))
  }
})
test('Rapier walks Fog Harbor collision mesh without sinking', async (t) => {
  const sim = await make(t)
  const file = gunzipSync(readFileSync('content/scenes/district.fog'))
  const base = 4 + file.readUInt32LE(0)
  const {
    walls: [offset, bytes],
  } = JSON.parse(file.toString('utf8', 4, base))
  sim.insert(
    new Float32Array(
      file.buffer.slice(file.byteOffset + base + offset, file.byteOffset + base + offset + bytes)
    )
  )
  sim.start(0)
  const p = new Vector3(0.94, 0.06, 10.25)
  for (let i = 0; i < 180; i++) step(sim, p, 0, -0.005, -0.035)
  assert.ok(p.z < 4.5 && p.y >= -0.01 && p.y < 0.08, JSON.stringify(p))
})

test('parking, boarding, moving, and dismounting restore the obstacle at its new position', async (t) => {
  const sim = await make(t)
  sim.start(0)
  const car = { rotation: { y: 0 }, position: new Vector3(0, 0, 0), quaternion: { x: 0, y: 0, z: 0, w: 1 } }
  sim.vehicle(car)
  const p = new Vector3(-2, 0.02, 0)
  for (let i = 0; i < 30; i++) step(sim, p, 0.08)
  assert.ok(p.x < -1)
  sim.board(car)
  for (let i = 0; i < 30; i++) step(sim, p, 0.08)
  assert.ok(p.x > 0)
  car.position.set(4, 0, 0)
  const exit = sim.dismount(car, 0)
  assert.ok(exit && Math.abs(exit.x - 4) > 1.2)
  assert.ok(sim.ground(4, 1, 0, 0) > 1)
  assert.ok(Math.abs(sim.ground(0, 1, 0, 0)) < 1e-5)
})
