import test from 'node:test'
import assert from 'node:assert/strict'
import { cast, record } from '@niumaverse/games/princess/shared/angling/catch.mjs'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

function bite(phase = 0) {
  const s = cast(() => phase)
  s.press()
  assert.equal(s.step(1, true), 'waiting')
  assert.equal(s.step(1.81, true), 'bite')
  return s
}

test('early presses do not hook a fish, missing the bite, holding too long and 28 s timeout all lose', () => {
  assert.equal(bite().step(2.71, false), 'miss')
  for (const held of [true, false]) {
    const s = bite()
    s.press()
    assert.equal(s.seconds, 28)
    for (let i = 0; i < 1700; i++) s.step(1 / 60, held)
    assert.equal(s.stage, 'lost')
    assert.ok(s.remaining > 0)
    if (!held) assert.equal(s.tension, 0)
  }
})
test('alternating the line tension lands both fish across phases and frame rates', () => {
  for (const fps of [24, 60, 144]) {
    for (let j = 0; j < 24; j++) {
      const s = bite(j / 24)
      s.press()
      let held = true
      for (let i = 0; i < fps * 28 && s.stage === 'reeling'; i++) {
        if (s.tension > 0.67) held = false
        if (s.tension < 0.32) held = true
        s.step(1 / fps, held)
      }
      assert.equal(s.stage, 'caught')
    }
  }
})
test('first catch moves into the tank, last and best are independent and sizes use original limits', () => {
  let data = record(undefined, 0, () => 0.8)
  const first = data.shown
  data = record(data, 0, () => 0)
  data = record(data, 1, () => 0.9999)
  assert.equal(data.shown, first)
  assert.equal(data.log[0].best.length, 28.8)
  assert.equal(data.log[0].last.length, 16)
  assert.equal(data.log[0].count, 2)
  assert.equal(data.log[1].best.length, 70)
})
test('import supplements fishing records once, excluding invalid lengths and private names', () => {
  const best = { species: 1, length: 44.4, catcher: 'private', site: 'private' }
  const row = decodeLegacy(files[0], {
    format: 'morph-space',
    version: 3,
    items: {},
    settings: {
      fishing_log: {
        0: { count: 2, best: { species: 0, length: 77 } },
        1: { count: 7, best, last: { species: 1, length: 40 } },
      },
      aquarium_fish: best,
    },
  })
  assert.ok(!JSON.stringify(row).includes('private'))
  const state = { imported: ['space'], games: { princess: {} } }
  migrate(state, [row])
  const data = state.games.princess.fishing
  assert.equal(data.log[0], undefined)
  assert.equal(data.log[1].count, 7)
  assert.equal(data.log[1].last.length, 40)
  assert.equal(data.shown.site, '河谷石桥')
  state.games.princess.fishing = record(data, 0)
  migrate(state, [row])
  assert.equal(state.games.princess.fishing.log[0].count, 1)
})
