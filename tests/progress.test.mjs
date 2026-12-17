import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdtemp, mkdir, writeFile, readFile, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { migrate, unlock, rememberWorn } from '@niumaverse/frontend/features/profile/progress.js'
import { decodeLegacy, marker, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { readProgress } from '@niumaverse/desktop/progress.cjs'
import { tryPiece, encode, readRecord, selected } from '@niumaverse/character/record.js'
const db = JSON.parse(await readFile('content/tables/catalog.json'))
const space = {
  format: 'morph-space',
  version: 3,
  identity_token: 'private',
  items: { ruin_aid_kit: 4, estate_sword: 1, unknown: 31 },
  settings: {
    hunter_xp: 1024,
    hunt_count: 7,
    white_crag_track: 2,
    beast_counts: { 0: 1, 7: 4, 83: 1, 84: 47, private: 55 },
    dungeon_clears: { 0: 3, 1: 2, 2: 4, 3: 5 },
    practice_credits: 0,
    main_story_step: 2,
  },
}
test('desktop migration isolates damaged files and filters personal fields and expired games', async (t) => {
  const dir = await mkdtemp(join(tmpdir(), 'morph-test-'))
  t.after(() => rm(dir, { force: true, recursive: true }))
  const write = (name, obj) => writeFile(join(dir, name), JSON.stringify(obj))
  await write(files[0], space)
  await write(files[2], {
    favorites: ['PlayCultivation', 'PlayTown', 'PlayCultivation', 'constructor'],
    recent: ['PlayCargoShip'],
  })
  await writeFile(join(dir, files[1]), '{')
  await mkdir(join(dir, 'character.cosmetics'))
  await write('character.cosmetics/cargo.owned', null)
  const result = await readProgress(dir)
  assert.equal(result.complete, false)
  assert.equal(JSON.stringify(result).includes('private'), false)
  const p = { xp: 38, princess: 30, stars: ['defense'] }
  assert.equal(migrate(p, result.rows), 3)
  assert.deepEqual(p.stars, ['defense', 'princess'])
  assert.deepEqual(p.recent, ['shooter'])
  assert.deepEqual(p.bag, { 废墟急救包: 4, 蔷薇长剑: 1 })
  assert.equal(p.xp, 1032)
  assert.deepEqual(p.games.princess.tracks, { 0: true, 1: true })
  assert.equal(p.games.princess.credits, 0)
  assert.deepEqual(p.games.princess.beasts, { 0: 1, 7: 4, 83: 1 })
  assert.equal(p.games.princess.dungeon, 3)
  assert.deepEqual(p.games.princess.clears, { 0: 3, 1: 2, 2: 4 })
  assert.equal(unlock(p, 'cargo'), false)
  assert.equal(unlock(p, 'berry_beanie'), true)
  p.bag['废墟急救包']--
  p.stars = []
  await write(files[1], { format: 'lakeside_journal', version: 1, camps: { 0: true, 3: true, 7: true } })
  const next = await readProgress(dir)
  assert.equal(next.complete, true)
  assert.equal(migrate(p, next.rows), 1)
  assert.deepEqual(p.games.princess.camps, { 0: true, 3: true })
  assert.deepEqual(p.stars, [])
  assert.equal(p.bag['废墟急救包'], 3)
  assert.equal(migrate(p, next.rows), 0)
  assert.deepEqual(JSON.parse(await readFile(join(dir, files[0]))), space)
})
test('unknown markers, versions and malformed values do not grant rewards', () => {
  assert.equal(marker('constructor.owned'), undefined)
  assert.equal(decodeLegacy(files[0], { ...space, version: 4 }), undefined)
  const p = {}
  migrate(p, [
    decodeLegacy(files[0], { ...space, items: { ruin_aid_kit: -2 }, settings: { hunter_xp: Infinity } }),
  ])
  assert.deepEqual(p.bag, {})
  assert.equal(p.games.princess.xp, 0)
  assert.throws(() => readRecord(db, { ...encode(readRecord(db)), version: 999 }))
})
test('both genders retain single rewards, outfit accessories and independent unlocks', () => {
  const state = readRecord(db)
  for (const c of Object.values(state.appearances)) {
    const cfg = db[c.gender]
    assert.equal(selected(cfg, c, 'outfits'), 0)
    tryPiece(cfg, c, 'navy_cap')
    tryPiece(cfg, c, 'mint_jacket')
    assert.equal(selected(cfg, c, 'outfits'), 3)
    const p = {}
    rememberWorn(p, db, state)
    assert.ok(!p.owned.includes('mint_jacket'))
    assert.ok(p.owned.includes('navy_cap'))
    for (const id of ['cargo', 'jogger', 'night_jacket', 'amber_shoes', 'ink_shoes']) {
      tryPiece(cfg, c, id)
      assert.equal(selected(cfg, c, 'outfits'), -1)
      assert.equal(c.wardrobe.hat, 'navy_cap')
      assert.deepEqual(readRecord(db, encode(state)), state)
    }
  }
})
