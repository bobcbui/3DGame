import test from 'node:test'
import assert from 'node:assert/strict'
import { estateStore } from '@niumaverse/games/princess/client/home/inventory.js'
import { decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

function fixture() {
  const w = {
    progress: {},
    bag: { 木板: 15, 鼠尾草布沙发: 1, 母鸡: 1, 麦种: 1 },
    near: () => false,
    save() {
      if (w.fail) throw Error('quota')
      w.last = structuredClone(w.progress.home)
    },
  }
  const store = estateStore(w, (rows) => {
    w.visible = rows
  })
  return { w, store, bag: w.bag, here: () => w.progress.home[0] }
}

test('A failed home save leaves the live models, history and inventory in sync', () => {
  const { w, store, bag, here } = fixture()
  const row = { id: 'estate_sage_settee', x: 1, z: 3 }
  w.fail = true
  assert.match(store.place(row), /撤回/)
  assert.equal(store.canUndo(), false)
  assert.equal(bag.鼠尾草布沙发, 1)
  w.fail = false
  assert.equal(store.place(row), '')
  assert.equal(bag.鼠尾草布沙发, undefined)
  const moved = { ...row, x: 8 }
  w.fail = true
  assert.match(store.place(moved, row), /撤回/)
  assert.match(store.remove(row), /撤回/)
  assert.match(store.undo(), /撤回/)
  assert.equal(here(), row)
  assert.equal(w.visible[0], row)
  assert.equal(bag.鼠尾草布沙发, undefined)
  w.fail = false
  assert.equal(store.place(moved, row), '')
  assert.match(store.remove(row), /变更/)
  assert.equal(store.undo(), '')
  assert.equal(here(), row)
  assert.equal(store.remove(row), '')
  assert.match(store.remove(row), /变更/)
  assert.equal(bag.鼠尾草布沙发, 1)
  w.near = () => true
  assert.match(store.undo(), /离开/)
  assert.deepEqual(w.last, [])
  assert.equal(bag.鼠尾草布沙发, 1)
})
test('A module needs support until the last attached piece is removed', () => {
  const { store, bag } = fixture()
  const base = { id: 'floor', x: 3, y: 4, z: 0 }
  const wall = { ...base, id: 'window', z: 1.5 }
  const roof = { ...base, id: 'roof' }
  for (const r of [base, wall, roof]) assert.equal(store.place(r), '')
  assert.match(store.remove(base), /地板/)
  assert.equal(store.remove(wall), '')
  assert.match(store.remove(base), /地板/)
  assert.equal(store.remove(roof), '')
  assert.equal(store.remove(base), '')
  assert.equal(bag.木板, 15)
})
test('Wheat, hens, eggs and trades use real time and cannot be collected twice', () => {
  const { w, store, bag, here } = fixture()
  store.place({ id: 'garden' })
  assert.match(store.tend(here(), false, 1000), /播种/)
  assert.equal(store.canUndo(), false)
  assert.match(store.remove(here()), /收获/)
  const seeded = here()
  assert.match(store.tend(seeded, false, 60999), /1 秒/)
  w.fail = true
  assert.match(store.tend(seeded, false, 61000), /撤回/)
  assert.equal(bag.小麦, undefined)
  w.fail = false
  assert.match(store.tend(seeded, false, 61000), /收获/)
  store.tend(seeded, false, 61000)
  assert.equal(bag.小麦, 5)
  assert.equal(bag.麦种, 1)
  store.remove(here())
  store.place({ id: 'coop' })
  store.tend(here())
  assert.match(store.remove(here()), /母鸡/)
  store.tend(here(), false, 70000)
  assert.equal(bag.小麦, 4)
  assert.match(store.tend(here(), true, 114999), /1 秒/)
  store.tend(here(), false, 115000)
  assert.equal(bag.鸡蛋, 2)
  store.tend(here(), true)
  assert.equal(bag.母鸡, 1)
  assert.equal(store.remove(here()), '')
  assert.equal(bag.木板, 15)
  assert.match(store.trade('母鸡', true), /缺少港币/)
  assert.equal(store.trade('鸡蛋', false), '')
  assert.equal(store.trade('麦种', true), '')
  assert.equal(bag.港币, 3)
  assert.equal(bag.麦种, 2)
  assert.equal(bag.鸡蛋, 1)
})
test('Only the owner’s home transfers once, with no identity fields or private object data', () => {
  const owner = 'a'.repeat(32)
  const prop = {
    item: 'estate_antler_trophy',
    owner,
    x: 8,
    z: 0,
    yaw: 0,
    upper: true,
    piece: { pattern: 2, plaque: ' 星\n月 ', secret: 'private' },
  }
  const floor = { id: 'floor', x: -147, y: 13, z: 165, turn: 1 }
  const row = decodeLegacy('character.space.json', {
    format: 'morph-space',
    version: 3,
    items: {},
    player_id: owner,
    placements: {
      ['1'.repeat(32)]: prop,
      ['2'.repeat(32)]: { ...prop, owner: 'b'.repeat(32) },
      ['3'.repeat(32)]: { ...prop, x: Infinity },
      ['4'.repeat(32)]: { ...prop, item: 'constructor' },
    },
    settings: {
      gear_level_sword: 3,
      estate_crafting: {
        items: { wood: 8 },
        world: {
          trees: {
            removed: ['oak:-14200:18000', 'private'],
            planted: { 'planted:-15100:16950': [-151, 169.5, 23], 'planted:10:20': [9, 9, 9] },
          },
          home: {
            parts: [floor, { ...floor, z: NaN }, { ...floor, id: 'coop', x: -144, ready: 23, hen: true }],
          },
        },
      },
    },
  })
  assert.equal(row.home.length, 3)
  assert.deepEqual(row.home[0], {
    id: prop.item,
    x: -136,
    z: 194,
    yaw: Math.PI,
    upper: true,
    pattern: 2,
    plaque: '星 月',
  })
  assert.equal(row.home[1].yaw, Math.PI / 2)
  assert.equal(row.home[2].ready, 23000)
  const profile = { imported: ['space'], importedAtlas: true, importedHunt: true }
  assert.equal(migrate(profile, [row]), 1)
  assert.equal(profile.games.princess.swordRank, 3)
  assert.deepEqual(profile.games.princess.trees, {
    removed: { 'oak:-14200:18000': true },
    planted: { 'planted:-15100:16950': [-151, 169.5, 23000] },
  })
  assert.equal(profile.games.princess.craftStock, true)
  assert.doesNotMatch(JSON.stringify(profile), /private|owner|aaaaaaaa/)
  profile.games.princess.home = []
  assert.equal(migrate(profile, [row]), 0)
  assert.deepEqual(profile.games.princess.home, [])
  const existing = { games: { princess: { home: [floor] } } }
  migrate(existing, [row])
  assert.deepEqual(existing.games.princess.home, [floor])
})
