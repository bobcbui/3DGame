import { test } from 'node:test'
import assert from 'node:assert/strict'
import { battle, sample } from '@niumaverse/games/defense/shared/battle.js'

test('fort uses the original lane and loses all three relays without towers', () => {
  const b = battle()
  assert.deepEqual(sample(0), [-18, -15])
  assert.deepEqual(sample(1e5), [-1, 17])
  for (let i = 0; i < 5 && b.state.phase === 'ready'; i++) {
    b.start()
    for (let t = 0; t < 5000 && b.state.phase === 'wave'; t++) b.tick(1 / 60)
  }
  assert.equal(b.state.phase, 'lost')
  assert.deepEqual(b.state.hp, [0, 0, 0])
})
test('purchase, upgrade, refund and clearing the five authored waves', () => {
  const b = battle(() => 0.5)
  b.build(0, 'arc')
  assert.equal(b.state.gold, 186)
  b.build(0)
  assert.equal(b.state.pads[0].tier, 2)
  assert.equal(b.build(0), false)
  b.build(0, 'sell')
  assert.equal(b.state.gold, 106 + Math.round(209 * 0.6))
  const c = battle(() => 0.5)
  for (const i of [1, 5, 7]) assert.ok(c.build(i))
  for (let i = 1; i <= 5; i++) {
    assert.equal(c.state.wave, i)
    c.start()
    for (let j = 0; j < 5000 && c.state.phase === 'wave'; j++) c.tick(1 / 60)
    for (const slot of [1, 5, 7, 4, 2, 8, 10, 11, 6]) c.build(slot)
  }
  assert.equal(c.state.phase, 'won')
  assert.equal(c.state.kills, 49)
})
