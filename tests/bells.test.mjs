import assert from 'node:assert/strict'
import test from 'node:test'
import { trial } from '@niumaverse/games/princess/client/bells/trial.mjs'
import { tone } from '@niumaverse/games/princess/client/bells/stand.js'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

test('all nine opening pairs count six notes, changing direction after three', () => {
  for (let a = 0; a < 3; a++)
    for (let b = 0; b < 3; b++) {
      const t = trial()
      const say = (k, i) => t.command(1, k, i)
      assert.ok(say('start'))
      assert.ok(!say('start'))
      assert.ok(!say('hit', a))
      assert.ok(!say('ring', -1))
      assert.ok(!say('ring', 3))
      assert.ok(!say('ring', 1.25))
      assert.ok(say('ring', a))
      assert.ok(!say('ring', b))
      for (const i of [a, (a + 1) % 3, (a + 2) % 3]) assert.ok(say('hit', i))
      assert.equal(t.state.round, 1)
      assert.ok(say('ring', b))
      for (const i of [b, (b + 2) % 3, (b + 1) % 3]) assert.ok(say('hit', i))
      assert.equal(t.state.phase, 'done')
      assert.equal(t.state.best, 6)
      assert.equal(t.active(), false)
      assert.ok(!say('retry'))
      assert.ok(say('start'))
      assert.equal(t.state.best, 0)
    }
})
test('per-plate deadline, retry from the exact plate, and expiration of idle games', () => {
  let now = 0
  const t = trial(() => now)
  const say = (k, i) => t.command('a', k, i)
  say('start')
  now += 60001
  assert.ok(!say('ring', 1))
  assert.ok(!t.active())
  say('start')
  say('ring', 0)
  now += 17999
  assert.ok(say('hit', 0))
  now += 17999
  assert.ok(say('hit', 1))
  assert.equal(t.seconds(), 18)
  now += 18001
  assert.ok(!say('hit', 2))
  assert.equal(t.state.phase, 'failed')
  assert.equal(t.state.step, 2)
  assert.ok(say('retry'))
  assert.equal(t.state.streak, 0)
  assert.equal(t.state.best, 2)
  assert.ok(say('hit', 2))
  say('ring', 1)
  assert.ok(say('hit', 1))
  assert.ok(say('hit', 2))
  assert.equal(t.state.phase, 'failed')
  assert.equal(t.state.step, 1)
  assert.ok(say('retry'))
  assert.ok(say('hit', 0))
  assert.ok(say('hit', 2))
  assert.equal(t.state.phase, 'done')
  assert.equal(t.state.best, 2)
  say('start')
  say('ring', 2)
  say('hit', 1)
  now += 120001
  assert.ok(t.expire())
  assert.ok(!t.active())
  assert.ok(!say('retry'))
})
test('two participants exchange roles each round, and outsiders cannot modify the relay', () => {
  const t = trial()
  const say = t.command
  say(1, 'invite')
  assert.ok(!say(1, 'join'))
  assert.ok(say(2, 'join'))
  assert.ok(!say(3, 'join'))
  assert.ok(!say(3, 'leave'))
  assert.ok(!say(2, 'ring', 0))
  assert.ok(say(1, 'ring', 0))
  assert.ok(!say(1, 'hit', 0))
  for (const i of [0, 1, 2]) assert.ok(say(2, 'hit', i))
  assert.ok(!say(1, 'ring', 2))
  assert.ok(say(2, 'ring', 2))
  for (const i of [2, 1, 0]) assert.ok(say(1, 'hit', i))
  assert.equal(t.state.phase, 'done')
  assert.ok(say(2, 'leave'))
  assert.ok(!t.active())
})
test('three bell voices are distinct, tapered, half-second samples with headroom', () => {
  const waves = [523.25, 659.25, 783.99].map(tone)
  for (const wave of waves) {
    assert.equal(wave.length, 8000)
    assert.equal(wave[0], 0)
    assert.ok(Math.max(...wave) > 0.24)
    assert.ok(wave.every((s) => Math.abs(s) < 0.5))
    assert.ok(wave.slice(-240).every((s) => Math.abs(s) < 0.01))
  }
  assert.notDeepEqual(waves[0], waves[1])
  assert.notDeepEqual(waves[1], waves[2])
})
test('the original bell record supplements an already migrated profile and never lowers the local best', () => {
  const legacy = (bell_best) =>
    decodeLegacy(files[0], { format: 'morph-space', version: 3, items: {}, settings: { bell_best } })
  const a = { imported: ['space'], games: { princess: { bellBest: 3 } } }
  migrate(a, [legacy(5)])
  assert.equal(a.games.princess.bellBest, 5)
  migrate(a, [legacy(6)])
  assert.equal(a.games.princess.bellBest, 5)
  const b = { games: { princess: { bellBest: 4 } } }
  migrate(b, [legacy(2)])
  assert.equal(b.games.princess.bellBest, 4)
  assert.equal(legacy(-1).bellBest, 0)
  assert.equal(legacy('six').bellBest, 0)
  assert.equal(legacy(7).bellBest, 6)
})
