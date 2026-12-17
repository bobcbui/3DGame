import assert from 'node:assert/strict'
import test from 'node:test'
import { caption, estateClock, timeSync } from '@niumaverse/games/princess/client/clock.ts'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

test('day length, midnight rollover, elapsed time after reloading and clock rollback', () => {
  let saves = 0,
    at = 500
  const state = { clockEpoch: NaN }
  const open = (wall) =>
    estateClock(
      state,
      () => saves++,
      wall,
      () => at
    )
  const clock = open(50000)
  assert.equal(clock.hours(), 16)
  at += 320000
  assert.equal(clock.hours(), 0)
  assert.equal(open(50320).hours(), 0)
  assert.equal(open(50000 + 960 * 30).hours(), 16)
  assert.equal(open(50000 - 720).hours(), 22)
  assert.equal(saves, 1)
  for (const [m, label] of [
    [309, '夜晚　05:09'],
    [310, '清晨　05:10'],
    [420, '白天　07:00'],
    [1020, '黄昏　17:00'],
    [1160, '夜晚　19:20'],
  ]) {
    assert.equal(caption(m / 60), label)
  }
})

test('time follows only valid host hours, re-syncs after 30 seconds, and resumes local time', () => {
  let t = 0
  const now = () => t
  const host = estateClock({ clockEpoch: 1680 }, assert.fail, 2000, now)
  const state = { clockEpoch: 1200 }
  const guest = estateClock(state, assert.fail, 2000, now)
  const sent = []
  const visitor = timeSync(guest, { hosting: false, broadcast: assert.fail }, now)
  const owner = timeSync(
    host,
    {
      hosting: true,
      broadcast: (msg) => {
        sent.push(msg)
        visitor.apply(msg.hour)
      },
    },
    now
  )
  assert.equal(guest.hours(), 12)
  owner.joined()
  for (const v of [null, '1', NaN, 24, -1, Infinity]) visitor.apply(v)
  owner.apply(14)
  assert.equal(guest.hours(), 0)
  t = 29999
  owner.sync()
  assert.equal(guest.hours(), host.hours())
  guest.follow(14)
  t++
  visitor.sync()
  owner.sync()
  assert.deepEqual(sent, [{ hour: 0 }, { hour: 0.75 }])
  assert.equal(guest.hours(), 0.75)
  visitor.dispose()
  assert.equal(guest.hours(), 12.75)
  assert.deepEqual(state, { clockEpoch: 1200 })
})

test('legacy epoch supplements previously imported saves without resetting existing clocks', () => {
  const read = (epoch) =>
    decodeLegacy(files[0], {
      format: 'morph-space',
      version: 3,
      items: {},
      settings: { estate_clock_epoch: epoch },
    })
  for (const bad of [undefined, -1, 0, Infinity, '10']) assert.equal(read(bad).clockEpoch, undefined)
  const state = { imported: ['space'], games: { princess: {} } }
  migrate(state, [read(1719191919.123)])
  migrate(state, [read(1819191919)])
  assert.equal(state.games.princess.clockEpoch, 1719191919.123)
})
