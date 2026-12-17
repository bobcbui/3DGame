import { createHash } from 'node:crypto'
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { Vector3 } from 'three/webgpu'
import { readFileSync } from 'node:fs'
import { compute } from '@niumaverse/engine/compute/index.js'
import { blockPaint } from '@niumaverse/games/princess/client/quarry/mesh.js'
import { cells } from '@niumaverse/games/princess/client/quarry/cells.js'
import { decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { blocks, defaults } from '@niumaverse/games/princess/shared/quarry/items.mjs'

const wasm = await compute(new Response(readFileSync('build/wasm/engine.wasm')))
function fixture(earth, seed = 302) {
  const position = new Vector3(12, 10, 12)
  const w = {
    progress: { earth },
    physics: { compute: wasm },
    elevation: () => 10,
    player: { position },
    bag: { 木镐: 1, 铁锹: 1, 木材: 4 },
    save() {
      if (w.fail) throw Error('quota')
      w.last = structuredClone(w.progress.earth)
    },
  }
  const changes = []
  const db = cells(w, seed, (keys) => changes.push([...keys]))
  return { w, db, changes, position }
}
test('The torch atlas clamps highlights and only emits light on torch faces', () => {
  const paint = blockPaint()
  const { width, data } = paint.map.image
  const emission = paint.emissiveMap.image.data
  const offset = Object.keys(blocks).indexOf('torch') * width * width * 4
  assert.ok(!emission.subarray(0, offset).some((n) => n !== 0))
  for (let i = offset; i < data.length; i += 4) {
    assert.ok(data[i] >= data[i + 1] && data[i + 1] >= data[i + 2], 'warm spectrum on every texel')
    assert.equal(data[i], emission[i])
  }
  paint.dispose()
})
test('Ten thousand ore decisions agree with the old smooth simplex field', () => {
  // Reference from Godot 4.7.2 FastNoiseLite, seed ^ 0x4dd6d, frequency .138,
  // two octaves. Classify against the same depth thresholds with top y=12.
  const samples = []
  for (const seed of [302, 90561, 1234567, 0, 30173231])
    for (let i = 0; i < 2000; i++) {
      const y = 12 - (i % 31)
      const v = wasm.vein(seed, -156 + (i % 32), y, 165 - Math.floor(i / 32))
      samples.push(v < -0.12 ? 1 : v > 0.12 && y <= 7 ? 2 : 0)
    }
  assert.equal(
    createHash('sha256').update(Buffer.from(samples)).digest('hex'),
    '703d215aebea25427c8c89d3aafa17fd486ac1a110d397eb5c9883d903456716'
  )
})
test('Grid snapshots preserve fixed geometry and cannot cross scene resets', () => {
  wasm.focus(-192, 192)
  wasm.box(-144, 1, 192, 2, 2, 2)
  wasm.checkpoint()
  wasm.box(-140, 1, 192, 2, 2, 2)
  assert.equal(wasm.size(), 24)
  assert.equal(wasm.rewindGrid(0, 0), 0)
  assert.equal(wasm.rewindGrid(-192, 192), 1)
  assert.equal(wasm.size(), 12)
  assert.equal(wasm.sample(-144, 2.1, 192, 0, 1.6, 0), 2)
  assert.equal(wasm.sample(-140, 2.1, 192, 0, 1.6, 0), 0)
  wasm.focus(-192, 192)
  assert.equal(wasm.rewindGrid(-192, 192), 0)
  assert.equal(wasm.size(), 0)
})
test('Zig mineral seams are independent of visit order, cross negative tiles and depend on seed', () => {
  const { db } = fixture()
  const later = fixture().db
  const another = fixture(undefined, 931).db
  const list = []
  for (let x = -256; x < 0; x++) list.push([x, 1, 70])
  const first = list.map(db.original)
  assert.deepEqual(first, list.slice().reverse().map(later.original).reverse())
  assert.notDeepEqual(first, list.map(another.original))
  assert.deepEqual(new Set(first), new Set(['iron_ore', 'stone', 'coal']))
  assert.ok(first.filter((v, i) => first[i - 1] === v).length > 160)
  for (const x of [-129, -128, 0, 127, 128]) {
    assert.equal(db.original([x, 10, 0]), '')
    assert.equal(db.original([x, 9, 0]), 'soil')
    assert.equal(db.original([x, 8, 0]), 'soil')
    assert.equal(db.original([x, 7, 0]), 'stone')
    assert.notEqual(db.original([x, 5, 0]), 'iron_ore')
  }
})
test('Digging, pickup, building, and bar changes roll back atomically on storage errors', () => {
  const { db, w, changes, position } = fixture()
  const cell = [-129, 9, 12]
  w.fail = true
  assert.match(db.dig(cell, ''), /撤回/)
  assert.equal(db.at(cell), 'soil')
  assert.equal(changes.length, 0)
  assert.equal(db.earth().drops.length, 0)
  w.fail = false
  assert.equal(db.dig(cell, ''), '')
  assert.match(db.dig(cell, ''), /已经挖空/)
  assert.deepEqual(changes[0], ['-2,0'])
  assert.equal(db.pickup(), undefined)
  position.set(-128.5, 10, 12.5)
  w.fail = true
  assert.match(db.pickup(), /撤回/)
  assert.equal(w.bag.泥土, undefined)
  assert.equal(db.earth().drops.length, 1)
  w.fail = false
  assert.match(db.pickup(), /泥土/)
  assert.equal(w.bag.泥土, 1)
  assert.equal(db.pickup(), undefined)
  w.fail = true
  assert.match(db.place(cell, 'wood'), /撤回/)
  assert.equal(w.bag.木材, 4)
  assert.equal(db.at(cell), '')
  assert.match(db.assign(0, 'wood'), /撤回/)
  assert.deepEqual(db.earth().slots, defaults)
  w.fail = false
  assert.equal(db.assign(0, 'wood'), '')
  assert.equal(db.place(cell, 'wood'), '')
  assert.equal(w.bag.木材, 3)
  assert.match(db.dig(cell, 'shovel'), /木镐/)
  assert.match(db.place([-128, 11, 12], 'wood'), /紧贴/)
  assert.match(db.place([-128, 42, 12], 'wood'), /高度/)
  assert.match(db.dig([-128, -23, 12], 'pickaxe'), /底部/)
  const restored = fixture(w.last)
  assert.equal(restored.db.at(cell), 'wood')
  assert.equal(restored.db.earth().slots[0], 'wood')
  assert.equal(restored.db.dig([-128, 9, 12], 'pickaxe'), '')
  assert.deepEqual(restored.changes[0].sort(), ['-1,0', '-2,0'])
})
test('All nine building resources use the same stock limits and support checks', () => {
  const { db, w } = fixture()
  for (const [i, [id, [name]]] of Object.entries(blocks).entries()) {
    const cell = [i, 10, -35]
    w.bag[name] = 1
    assert.equal(db.place(cell, id), '')
    assert.equal(db.at(cell), id)
    assert.equal(w.bag[name], undefined)
    assert.match(db.place(cell, id), /占用/)
    assert.equal(db.dig(cell, 'pickaxe'), '')
    assert.equal(db.at(cell), '')
    assert.equal(db.earth().cells[cell], undefined)
  }
  assert.equal(db.earth().drops.length, 9)
  assert.equal(db.tiles.size, 0)
})
test('Unsupported soil waits 2.4 seconds, avoids a player, and retries a failed save', () => {
  const { db, w, position } = fixture()
  const roof = [0, 9, 0],
    cavity = [0, 8, 0]
  assert.equal(db.dig(cavity, 'pickaxe'), '')
  db.settle(2.39)
  assert.equal(db.at(roof), 'soil')
  position.set(0.5, 8.01, 0.5)
  db.settle(0.03)
  assert.equal(db.at(roof), 'soil')
  position.x = 3
  w.fail = true
  assert.match(db.settle(0.5), /撤回/)
  assert.equal(db.at(roof), 'soil')
  w.fail = false
  db.settle(0.5)
  assert.equal(db.at(roof), '')
  assert.equal(db.at(cavity), 'soil')
  assert.equal(db.earth().cells[cavity], undefined)
  assert.equal(db.earth().drops.length, 1)
})
test('Existing profiles import only known cells, drops and nine slots once', () => {
  const row = decodeLegacy('character.space.json', {
    format: 'morph-space',
    version: 3,
    items: {},
    settings: {
      estate_crafting: {
        hotbar: ['torch', 'constructor', {}, 'spade', '', 'wood', 'brick', 'plank', 'fruit'],
        world: {
          cells: {
            '0,9,0': '',
            '0,10,0': 'glass',
            '2,9,3': 'fake',
            '4,1000,4': 'coal',
            '-40000,4,2': 'stone',
            bad: '',
            '5,9,1': '__proto__',
          },
          drops: [
            { x: 1, y: 2, z: 3, item: 'iron_ore', amount: 2, owner: 'private' },
            { x: 1, y: 1, z: 2, item: 'coin', amount: Infinity },
            { x: 0, y: 1, z: 2, item: 'bad', amount: 10 },
          ],
        },
      },
    },
  })
  const profile = { imported: ['space'], importedHome: true, importedHunt: true, importedAtlas: true }
  assert.equal(migrate(profile, [row]), 1)
  const earth = profile.games.princess.earth
  const { db } = fixture(earth)
  assert.deepEqual(db.earth().cells, { '0,9,0': '', '0,10,0': 'glass' })
  assert.deepEqual(db.earth().slots, [
    'torch',
    'pickaxe',
    'axe',
    'spade',
    '',
    'wood',
    'brick',
    'plank',
    'fruit',
  ])
  assert.deepEqual(db.earth().drops, [{ x: 1, y: 2, z: 3, item: 'iron_ore', amount: 2 }])
  earth.drops = []
  assert.equal(migrate(profile, [row]), 0)
  assert.deepEqual(earth.drops, [])
  assert.doesNotMatch(JSON.stringify(profile), /private|owner/)
})
