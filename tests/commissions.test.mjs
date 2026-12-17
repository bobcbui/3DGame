import test from 'node:test'
import assert from 'node:assert/strict'
import { doors, speakers, jobs, ledger, count } from '@niumaverse/games/princess/shared/quests/ledger.mjs'
import { journal } from '@niumaverse/games/princess/client/journal.js'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

function setup(initial = {}) {
  const w = {
    elapsed: 0,
    progress: initial,
    bag: {},
    save() {},
    reward(n) {
      this.save()
      this.gained = (this.gained ?? 0) + n
    },
  }
  const book = journal(w, [])
  const log = ledger(w, book, (id) => ({ id }), { open() {} })
  return { w, log, book }
}
test('all original commission thresholds, caps and single-use rewards survive reload', () => {
  const { w, log } = setup()
  const state = w.progress
  assert.equal(jobs.length, 13)
  for (const [id] of jobs) assert.equal(log.claim(id), false)
  Object.assign(state, {
    riding: { fed: true, ridden: true },
    targets: 7,
    hunt: 25,
    boss: 1,
    tracks: { 0: true, 1: true, 2: true },
    camps: { 0: true, 1: true, 2: true, 3: true },
    displayed: true,
  })
  for (const [id] of doors.slice(0, 4)) {
    log.record('visited', id)
    log.record('met', id)
  }
  for (const [id] of speakers.slice(0, 3)) log.record('contacts', id)
  for (const [id, , , required] of jobs) {
    assert.ok(count(state, id) >= required, id)
    assert.ok(log.claim(id), id)
    assert.ok(!log.claim(id))
  }
  assert.equal(w.gained, 5776)
  assert.equal(state.credits, 4 + jobs.reduce((a, r) => a + r[5], 0))
  const reload = setup(JSON.parse(JSON.stringify(state)))
  for (const [id] of jobs) assert.ok(!reload.log.claim(id))
  assert.equal(reload.w.gained, undefined)
})
test('a failed write rolls back receipts, XP, credits, tracking and visits', () => {
  const { w, log } = setup({ credits: 99998, xp: 5740, hunt: 3 })
  log.track('first')
  w.save = () => {
    throw Error('out of space')
  }
  assert.ok(!log.record('met', doors[0][0]))
  assert.equal(count(w.progress, 'friends'), 0)
  assert.ok(!log.claim('first'))
  assert.equal(w.progress.xp, 5740)
  assert.equal(w.progress.credits, 99998)
  assert.equal(w.progress.commissions.tracking, 'first')
  w.save = () => {}
  assert.ok(log.claim('first'))
  assert.equal(w.gained, 36)
  assert.equal(w.progress.credits, 99999)
  assert.equal(w.progress.commissions.tracking, undefined)
  assert.ok(!log.claim('first'))
})
test('import supplements existing saves without names, duplicates or fabricated addresses', () => {
  const key = doors[0][0]
  const old = decodeLegacy(files[0], {
    format: 'morph-space',
    version: 3,
    items: {},
    player_id: 'private',
    last_boss: { players: { private: { name: 'private' } } },
    awards: { 'commission/feed': true, 'commission/fake': true },
    settings: {
      tracking: 'feed',
      addresses_visited: { [key]: true, private: true },
      residents_met: { [key]: true },
      town_contacts: { harbor_staff_1: true, harbor_staff_99: true },
    },
  })
  const journal = decodeLegacy(files[1], {
    format: 'lakeside_journal',
    version: 1,
    camps: {},
    displayed: true,
  })
  assert.doesNotMatch(JSON.stringify(old.commissions), /private|fake|99"|tracking/)
  const p = {
    imported: ['estate', 'space'],
    games: { princess: { commissions: { met: { [doors[1][0]]: true } } } },
  }
  migrate(p, [old, journal])
  const state = p.games.princess
  assert.ok(state.commissions.paid.feed)
  for (const id of ['guest', 'chief', 'collector', 'courier']) assert.equal(count(state, id), 1, id)
  assert.equal(count(state, 'friends'), 2)
  assert.equal(migrate(p, [old, journal]), 0)
})
