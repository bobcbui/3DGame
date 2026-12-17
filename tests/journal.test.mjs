import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { loot } from '@niumaverse/games/princess/client/loot.js'
import { journal, key, kit } from '@niumaverse/games/princess/client/journal.js'
const chapters = JSON.parse(readFileSync('content/tables/chapters.json'))
function game() {
  const w = {
    progress: {},
    bag: {},
    elapsed: 0,
    health: 75,
    reward() {},
    panel(s) {
      this.overlay = s
    },
  }
  return w
}
test('hunt progression, biome materials and one-time world boss drops', () => {
  const w = game(),
    book = journal(w, chapters)
  const kill = (kind, level, z, boss = false) => loot(w, book, { kind, level, boss, home: { z } })
  kill(0, 2, -609)
  kill(2, 7, -1566)
  kill(3, 12, -3069)
  kill(6, 17, -4776)
  assert.equal(w.progress.hunt, 4)
  assert.equal(w.progress.xp, 162)
  for (const item of ['草原角鹿双角', '溪蛇蜕鳞', '赤岩晶簇', '古岩核心', '野兽利齿', '灵溪鱼鳍'])
    assert.equal(w.bag[item], 1, item)
  kill(7, 18, -990, true)
  kill(7, 18, -990, true)
  assert.equal(w.bag.白虎纹马毯, 1)
  kill(43, 10, -1668, true)
  assert.equal(w.progress.credits, 8)
  kill(46, 18, -4930, true)
  kill(47, 20, -3520, true)
  assert.equal(w.bag.晶纹卡宾枪, 1)
  assert.equal(w.bag[key], 5)
  assert.equal(w.progress.boss, 5)
  assert.equal(w.progress.hunt, 9)
  assert.equal(w.bag[kit], 9)
})
test('story uses original chapter sequence, once-only rewards and rank cap across reloads', () => {
  const w = game(),
    book = journal(w, chapters),
    s = w.progress
  book.claim()
  assert.equal(s.step, 0)
  s.hunt = 3
  book.claim()
  book.claim()
  assert.equal(s.xp, 420)
  assert.equal(s.step, 1)
  s.camps = { 0: true, 1: true, 2: true, 3: true }
  s.tracks = { 0: true, 1: true, 2: true }
  s.boss = 1
  for (let i = 0; i < 3; i++) book.claim()
  assert.equal(s.step, 4)
  assert.equal(s.xp, 2960)
  book.claim()
  assert.equal(s.step, 4)
  book.grant(4000)
  assert.equal(book.level(), 20)
  assert.equal(s.xp, 5776)
  book.claim()
  s.dungeon = 1
  const restored = journal(w, chapters)
  restored.claim()
  restored.claim()
  assert.equal(s.step, 6)
  assert.equal(s.crystals, 3)
  assert.equal(s.credits, 28)
})
test('only consume an aid kit when injured and spend one boss key for super loot', () => {
  const w = game(),
    book = journal(w, chapters)
  book.grant(20, { [kit]: 2, [key]: 1 })
  book.heal()
  book.heal()
  assert.equal(w.health, 100)
  assert.equal(w.bag[kit], 1)
  book.grant(15, { [key]: -1, 古岩核心: 2 })
  assert.equal(w.bag[key], undefined)
  assert.equal(w.bag['古岩核心'], 2)
})
