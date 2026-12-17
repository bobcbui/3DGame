import test from 'node:test'
import assert from 'node:assert/strict'
import { Group, Vector3 } from 'three/webgpu'
import { courseRun } from '@niumaverse/games/princess/client/riding/race.js'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'

const route = {
  mode: 0,
  name: '桥头折返',
  revision: 1,
  gates: [
    [0, 0],
    [0, 9],
    [0, 0],
  ],
}
const draft = { ...route, id: 'family', revision: 3, sealed: true }
function importBook(extra = {}) {
  return decodeLegacy(files[0], {
    format: 'morph-space',
    version: 3,
    items: {},
    player_id: 'owner',
    settings: {
      courses: {
        routes: {
          family: [route, { ...route, revision: 2, mode: 2 }],
          invalid: [
            {
              ...route,
              gates: [
                [1, 0],
                [1, Infinity],
              ],
            },
            { ...route, revision: 2, jumps: [5] },
            { ...route, revision: 3, mode: 3 },
          ],
        },
        records: {
          'family/1/0': { visitor: { ms: 10 }, owner: { ms: 6000, name: 'private' } },
          'family/2/2': { visitor: { ms: 10 } },
        },
      },
      course_draft: draft,
      ...extra,
    },
  })
}
test('old route series keep only personal bests and a sealed successor, once per profile', () => {
  const row = importBook()
  assert.equal(row.routes.length, 3)
  assert.equal(row.routes[0].trial, true)
  assert.equal(row.routes[1].best, 6000)
  assert.equal(row.routes[2].best, undefined)
  assert.doesNotMatch(JSON.stringify(row.routes), /private|owner|visitor|family/)
  for (const change of [{ sealed: false }, { revision: 4 }, { gates: [] }, { id: null }]) {
    assert.equal(importBook({ course_draft: { ...draft, ...change } }).routes.length, 2)
  }
  const profile = {
    imported: ['space'],
    importedRiding: { space: true },
    games: { princess: { riding: { best: 17000 } } },
  }
  assert.ok(migrate(profile, [row]))
  const data = profile.games.princess.riding
  assert.equal(data.best, 17000)
  data.routes.shift()
  data.routes[0].best = 4000
  assert.equal(migrate(profile, [row]), 0)
  assert.equal(data.routes.length, 2)
  assert.equal(data.routes[0].best, 4000)
})
function setup() {
  let menu,
    now = 0
  const p = new Vector3()
  const data = { best: 4, routes: importBook().routes }
  const world = {
    player: { position: p },
    rider: { mounted: false },
    progress: { riding: data },
    atlas: { camps: [[0, -574]] },
    scene: new Group(),
    elevation: () => 0,
    near: (x, z, r) => Math.hypot(p.x - x, p.z - z) < r,
    panel: (m) => {
      menu = m
    },
  }
  const run = courseRun(
    world,
    { message() {} },
    new Group(),
    (patch) => {
      if (world.full) return false
      Object.assign(data, patch)
      return true
    },
    () => now
  )
  function click(text) {
    const choice = menu.actions.find(([s]) => s.includes(text))
    assert.ok(choice, text)
    choice[1]()
  }
  function select(i) {
    run.panel()
    click('切换路线与版本')
    click(i + '　')
  }
  function step(z) {
    now += 300
    p.z = z
    run.step()
  }
  return { world, data, run, select, click, step }
}
test('a trial survives failed save, then becomes a normal revision with its own time', () => {
  const { world, data, run, select, click, step } = setup()
  select(2)
  click('开始试跑')
  world.full = true
  step(9)
  assert.match(run.hint(), /2 \/ 2/)
  step(0)
  assert.equal(data.routes[0].trial, true)
  world.full = false
  run.panel()
  click('开始试跑')
  step(9)
  step(0)
  assert.equal(data.routes[0].best, 600)
  assert.equal(data.routes[0].trial, false)
  assert.equal(data.routes[1].best, 6000)
  assert.equal(data.best, 4)
})
test('car routes require continuous driving and clearing a draft leaves saved versions intact', () => {
  const { world, data, run, select, click, step } = setup()
  select(2)
  click('清除旧试跑')
  click('确认清除')
  assert.equal(data.routes.length, 2)
  select(3)
  assert.equal(run.canStart(), false)
  world.ride = {}
  run.panel()
  click('开始挑战')
  step(9)
  world.ride = null
  step(0)
  assert.equal(run.active(), false)
  assert.equal(data.routes[1].best, undefined)
  world.ride = {}
  run.panel()
  click('开始挑战')
  step(9)
  step(0)
  assert.equal(data.routes[1].best, 600)
  assert.equal(data.routes[0].best, 6000)
})
