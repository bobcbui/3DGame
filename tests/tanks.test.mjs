import { test } from 'node:test'
import assert from 'node:assert/strict'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { settings } from '@niumaverse/games/tanks/shared/settings.ts'
import {
  cover,
  control,
  result,
  damage,
  turn,
  shell,
  captureTime,
} from '@niumaverse/games/tanks/shared/field.mjs'
import { isGame, rooms } from '@niumaverse/games/server.ts'
import { catalog } from '@niumaverse/games/registry.ts'
import { existsSync } from 'node:fs'

const unit = (team, x, z) => ({ p: { x, z }, team, aim: 0, hp: 100 })
test('the lobby and server replace the retired port and keep Fog Harbor', () => {
  assert.equal(catalog.length, 6)
  for (const entry of catalog) {
    assert.ok(isGame(entry.id))
    assert.ok(existsSync('content/covers/' + entry.cover))
  }
  assert.ok(isGame('fogharbor') && isGame('tanks'))
  assert.equal(isGame('harbor'), false)
  assert.deepEqual(Object.keys(rooms), ['princess'])
})
test('tank shells hit the nearest vehicle and respect cover, armor angle and turret travel', () => {
  const me = unit(1, 0, 20),
    ally = unit(1, 0, 11),
    foe = unit(-1, 0, 0)
  assert.equal(shell(me, [me, foe, ally], 100).victim, ally)
  assert.equal(shell(me, [me, foe], 10).victim, undefined)
  assert.equal(shell(me, [me, foe], 100).victim, foe)
  me.aim = Math.PI
  assert.equal(shell(me, [me, foe], 100).victim, undefined)
  assert.deepEqual(
    [Math.PI, Math.PI / 2, 0].map((a) => damage(0, a)),
    [30, 40, 55]
  )
  assert.ok(turn(3, -3, 0.1) > 3)
})
test('capture is contested, decays when empty, and ends a match alongside elimination', () => {
  const me = unit(1, 0, 0),
    foe = unit(-1, 0, 30),
    units = [me, foe]
  const lead = control(units, 0, 5)
  foe.p.z = 3
  assert.equal(control(units, lead, 2), lead)
  me.p.x = 40
  assert.equal(control(units, lead, 1), lead - 1)
  assert.match(result(units, control(units, 0, captureTime)), /失守/)
  foe.p.z = 33
  assert.ok(control(units, lead, 1) < lead)
  me.p.x = 0
  assert.match(result(units, control(units, 0, captureTime)), /胜利/)
  foe.hp = 0
  assert.match(result(units, 0), /全灭/)
  me.hp = 0
  assert.match(result(units, 0), /击毁/)
})
test('the same Rapier cover stops the tank hull and blocks shells without closing the centre lane', async (t) => {
  const physics = await simulation({ reset() {} }, settings.physics)
  t.after(() => physics.destroy())
  for (const row of cover) physics.box(...row)
  physics.start(0)
  const ray = (x) => physics.pick({ x, y: 2.28, z: 55 }, { x: 0, y: 0, z: -1 }, 110)
  assert.equal(ray(0), undefined)
  assert.ok(Math.abs(ray(9).distance - 18.5) < 0.01)
  const p = { x: 9, y: 0.018, z: 40 }
  for (let i = 0; i < 40; i++) {
    physics.advance(1 / 60)
    p.z += physics.move(p, { x: 0, y: -0.045, z: -0.17 }, 'tank').motion.z
  }
  assert.ok(p.z > 38.7 && p.z < 39.1)
})
