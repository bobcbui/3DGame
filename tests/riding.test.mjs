import { settings as princessSettings } from '@niumaverse/games/princess/shared/settings.ts'
import test from 'node:test'
import assert from 'node:assert/strict'
import { Group, PerspectiveCamera } from 'three/webgpu'
import { readFileSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { World } from '@niumaverse/engine/scene/world.js'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { compute } from '@niumaverse/engine/compute/index.js'
import { decodeLegacy, files } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { footOnly, clue } from '@niumaverse/games/princess/client/riding/trail.js'
import { school } from '@niumaverse/games/princess/client/riding/school.js'
import course from '../content/rules/course.json' with { type: 'json' }

function rig(path) {
  const data = gunzipSync(readFileSync('content/rigs/' + path + '.rig'))
  const start = 4 + data.readUInt32LE(0)
  return [JSON.parse(data.toString('utf8', 4, start)), data.subarray(start)]
}
test('all Studio builds fit the six cockpit anchors in world metres', () => {
  const [banks, payload] = rig('seats')
  const anchors = [
    [0.34, 0.52, -0.07],
    [-0.34, 0.52, -0.07],
    [0.44, 0.57, -0.62],
    [-0.44, 0.57, -0.62],
    [0, 1.1, 0.6],
    [-0.52, 1.12, -0.16],
  ]
  assert.equal(Object.keys(banks).length, 20)
  for (const gender of ['male', 'female']) {
    const [studio] = rig(gender)
    for (let i = 0; i < 10; i++) {
      const { names, scale, clips } = banks[gender + '-' + i]
      assert.deepEqual(names, studio.names)
      assert.equal(clips.ride.frames, anchors.length)
      for (const [frame, target] of anchors.entries()) {
        const bone = (name, k) => {
          const index = names.indexOf('J_Bip_' + name)
          assert.ok(index >= 0)
          const offset = clips.ride.data[0] + (frame * names.length + index) * 24
          return payload.readInt16LE(offset + 2 * k) / scale
        }
        const at = (name, k) => bone(name, 9 + k) * studio.bodies[i].scale
        const basis = Math.hypot(...[0, 1, 2].map((k) => bone('C_Hips', k)))
        assert.ok(Math.abs(basis - 1) < 0.001)
        for (let k = 0; k < 3; k++) assert.ok(Math.abs(at('C_Hips', k) - target[k]) < 0.001)
        assert.ok(at('C_Head', 1) - target[1] > 0.4)
        if (frame < 2) assert.ok(at('C_Head', 1) <= 1.141)
        for (const side of ['L', 'R']) {
          assert.ok(Math.abs(at(side + '_Foot', 1) - target[1] + 0.31) < 0.001)
          assert.ok(at(side + '_Hand', 1) > target[1] - 0.14)
        }
      }
    }
  }
})
test('the driver banks fit all twenty bodies to the kart seat and follow both turns', () => {
  const [banks, payload] = rig('driver')
  assert.equal(Object.keys(banks).length, 20)
  for (const sex of ['male', 'female']) {
    const [studio] = rig(sex)
    for (let i = 0; i < 10; i++) {
      const { names, scale, clips } = banks[sex + '-' + i]
      assert.deepEqual(names, studio.names)
      assert.equal(clips.ride.frames, 9)
      const at = (j, part, k) =>
        (payload.readInt16LE(
          clips.ride.data[0] + ((j * names.length + names.indexOf('J_Bip_' + part)) * 12 + 9 + k) * 2
        ) *
          studio.bodies[i].scale) /
        scale
      for (let j = 0; j < 9; j++) {
        assert.ok(Math.abs(at(j, 'C_Hips', 1) - 0.715) < 0.001)
        for (const side of ['L', 'R']) {
          assert.ok(Math.abs(at(j, side + '_Hand', 0)) < 0.25)
          assert.ok(Math.abs(at(j, side + '_Hand', 1) - 0.99) < 0.13)
          assert.ok(Math.abs(at(j, side + '_Foot', 1) - 0.25) < 0.1)
        }
      }
      assert.ok(at(0, 'R_Hand', 1) - at(8, 'R_Hand', 1) > 0.1)
      assert.ok(at(8, 'L_Hand', 1) - at(0, 'L_Hand', 1) > 0.1)
    }
  }
})
const [poses, bytes] = rig('riding')
const grid = await compute(new Response(readFileSync('build/wasm/engine.wasm')))
test('all twenty bodies grip both reins and reach both stirrups throughout nine gait samples', () => {
  for (const sex of ['female', 'male']) {
    const [studio] = rig(sex)
    for (let i = 0; i < 10; i++) {
      const { scale, names, clips } = poses[sex + '-' + i]
      assert.deepEqual(names, studio.names)
      const { frames, data } = clips.ride
      assert.equal(frames, 9)
      for (let j = 0; j < frames; j++) {
        function at(name) {
          const index = names.indexOf('J_Bip_' + name)
          assert.ok(index >= 0)
          return Array.from(
            { length: 3 },
            (_, k) =>
              (bytes.readInt16LE(data[0] + ((j * names.length + index) * 12 + 9 + k) * 2) *
                studio.bodies[i].scale) /
              scale
          )
        }
        assert.ok(Math.abs(at('C_Hips')[1] - 1.796) < 0.012)
        for (const side of ['R', 'L']) {
          const [x, , z] = at(side + '_LowerLeg')
          assert.ok(
            (side === 'R' ? x : -x) > 0.445 && z < -0.11,
            'clear saddle cloth ' + sex + ' ' + i + ' ' + j + ' ' + x + '/' + z
          )
        }
        for (const side of ['L', 'R'])
          for (const [part, x, y, z] of [
            ['Hand', 0.27, 2.018, -0.243],
            ['Foot', 0.435, 1.025, -0.041],
          ]) {
            const a = at(side + '_' + part)
            assert.ok(Math.hypot(a[0] - (side === 'R' ? x : -x), a[1] - y, a[2] - z) < 0.001)
          }
      }
    }
  }
})
test('Zig follows the original road graph from stable to camps, and rejects disconnected routes', () => {
  const roads = poses.roads
  for (const path of course.trails) {
    const [x, z] = path[0]
    const route = grid.roadPath(roads, { x: 14, z: -42 }, { x, z })
    assert.deepEqual(route[0], { x: 14, z: -42 })
    assert.ok(Math.hypot(route.at(-1).x - x, route.at(-1).z - z) < 2)
    for (let i = 1; i < route.length; i++) {
      const id = ({ x, z }) => roads.findIndex(([a, b]) => x === a && z === b)
      assert.ok(roads[id(route[i - 1])].slice(2).includes(id(route[i])))
    }
    assert.equal(clue({ x, z }).point, path[0])
  }
  assert.deepEqual(
    grid.roadPath(
      [
        [0, 0],
        [2, 0],
      ],
      { x: 0, z: 0 },
      { x: 2, z: 0 }
    ),
    []
  )
  assert.ok(footOnly(-174, 122) && footOnly(-128, 194) && !footOnly(14, -42))
})
async function start(t) {
  const physics = await simulation(grid, princessSettings.physics)
  const w = new World(princessSettings, physics, { group: new Group(), pose() {} }, () => {})
  t.after(() => w.destroy())
  w.elevation = () => 0
  w.floor = 0
  w.bounds = [-400, 400, -600, 600]
  w.spawn(14, -40.5)
  w.bag = {}
  w.progress = {}
  w.markers = []
  w.atlas = { camps: [[0, -574]] }
  w.save = () => {}
  w.gather = { aim() {} }
  w.action = (k) => w.rider.action(k)
  w.combat = { reset() {}, steer() {} }
  const empty = new Group()
  const menu = {}
  w.panel = (m) => Object.assign(menu, m)
  const old = grid.survey
  grid.survey = () => [0, -1, 0, 0]
  t.after(() => (grid.survey = old))
  const rider = (w.rider = school(
    w,
    {
      message(s) {
        w.notice = s
      },
    },
    {},
    empty,
    empty,
    empty,
    empty,
    poses,
    empty
  ))
  const camera = new PerspectiveCamera()
  function step(n) {
    for (let i = 0; i < n; i++) w.update(1 / 60, camera)
  }
  step(15)
  function click(label) {
    w.press(label === '开始挑战' ? 'KeyJ' : 'KeyK')
    const option = menu.actions.find(([s]) => s === label)
    assert.ok(option, label)
    option[1]()
  }
  return { w, p: w.player.position, rider, step, click, h: rider.horse.position }
}
test('Rapier horse moves with inertia, clears all three gates, blocks fast dismount and resets on travel', async (t) => {
  const { w, p, h, rider, step } = await start(t)
  w.press('KeyF')
  assert.ok(rider.mounted)
  for (const [x, z] of course.jumps) {
    w.physics.box(x, 0.3, z, 3.45, 0.59, 0.16)
    p.set(x, 0.02, z + 5)
    step(10)
    w.keys.add('KeyW')
    step(35)
    assert.ok(rider.speed > 7)
    w.press('KeyF')
    assert.ok(rider.mounted)
    w.press('Space')
    step(18)
    assert.ok(p.y > 0.9, 'peak ' + p.y)
    assert.ok(p.distanceTo(h) < 0.001)
    step(25)
    w.keys.clear()
    step(23)
    assert.ok(p.z < z - 2 && w.grounded)
  }
  assert.equal(w.progress.riding.jumps, 7)
  w.press('KeyF')
  assert.ok(!rider.mounted && p.distanceTo(h) > 0.98)
  step(10)
  w.press('KeyF')
  assert.ok(rider.mounted)
  w.spawn(-142, 168)
  assert.ok(!rider.mounted)
  assert.ok(h.distanceTo(p) > 100)
})
test('riding school teaches scent in sequence, only accepts a whistle at 5–20 m, and walks back', async (t) => {
  const { w, p, h, rider, step, click } = await start(t)
  click('练习听哨归来')
  w.press('F6')
  step(10)
  assert.equal(w.progress.riding.recall, undefined)
  w.keys.add('KeyS')
  step(100)
  w.keys.clear()
  w.press('F6')
  const origin = h.clone()
  step(10)
  assert.ok(h.distanceTo(origin) > 0.1 && p.distanceTo(h) > 3)
  step(130)
  assert.equal(w.progress.riding.recall, true)
  click('练习辨认兽迹')
  w.press('KeyF')
  assert.ok(rider.mounted)
  const target = (x, z) => {
    w.yaw = Math.atan2(p.x - x, p.z - z)
    w.keys.add('KeyW')
    for (let i = 0; i < 240 && !w.near(x, z, 1); i++) step(1)
    w.keys.clear()
    step(28)
  }
  for (const point of course.practice) target(...point)
  assert.equal(w.progress.riding.scent, true)
})
test('a wall between rider and horse blocks mounting and stops a stalled recall', async (t) => {
  const { w, h, rider, step } = await start(t)
  w.physics.prop(h.x, 1, h.z + 0.76, 20, 2, 0.1)
  w.press('KeyF')
  assert.ok(!rider.mounted)
  w.progress.riding.recall = true
  w.press('F6')
  step(240)
  assert.match(w.notice, /停在障碍物前/)
})
test('safe landing needs room, and a failed feed save leaves the journal unchanged', async (t) => {
  const { w, p, h, rider, step } = await start(t)
  w.press('KeyF')
  step(12)
  for (const yaw of [0.32 + Math.PI / 2, 0.32 - Math.PI / 2, 0.32 + Math.PI]) {
    w.physics.prop(h.x + Math.sin(yaw) * 1.09, 1, h.z + Math.cos(yaw) * 1.09, 0.6, 2, 0.6)
  }
  w.press('KeyF')
  assert.ok(rider.mounted)
  w.spawn(19, -44)
  step(12)
  w.save = () => {
    throw Error('quota')
  }
  w.press('KeyF')
  assert.equal(w.progress.riding.fed, undefined)
  w.save = () => {}
  w.press('KeyF')
  assert.equal(w.progress.riding.fed, true)
})
test('legacy riding courses, blanket and obstacle bitset supplement an existing profile only once', () => {
  const rows = [
    decodeLegacy(files[0], {
      format: 'morph-space',
      version: 3,
      items: { estate_white_crag_saddlecloth: 1 },
      player_id: 'owner',
      settings: {
        courses: {
          records: { 'stable_ford/1/1': { owner: { name: 'private', ms: 345678 }, visitor: { ms: 42 } } },
        },
        tiger_cloth: false,
        riding_lessons: { scent: true, recall: 1, other: 'ignored' },
      },
    }),
    decodeLegacy(files[1], {
      format: 'lakeside_journal',
      version: 1,
      camps: {},
      ridden: true,
      fed: true,
      jumps: 5,
    }),
  ]
  const profile = { imported: ['space', 'estate'], games: { princess: { riding: { jumps: 2 } } } }
  migrate(profile, rows)
  assert.deepEqual(profile.games.princess.riding, {
    best: 345678,
    scent: true,
    tiger: false,
    ridden: true,
    fed: true,
    jumps: 7,
  })
  assert.equal(profile.bag.白虎纹马毯, 1)
  profile.games.princess.riding.tiger = true
  assert.equal(migrate(profile, rows), 0)
  assert.equal(profile.games.princess.riding.tiger, true)
})
test('stable ford requires two jumps, rejects teleporting and retains a faster time', async (t) => {
  const { p, w, rider, step, click } = await start(t)
  w.press('KeyF')
  assert.ok(rider.mounted)
  const race = rider.race
  const move = (x, z, y = 0.02) => {
    const dx = x - p.x,
      dz = z - p.z,
      count = Math.max(1, Math.ceil(Math.hypot(dx, dz) / 12))
    for (let i = 0; i < count; i++) {
      p.x += dx / count
      p.z += dz / count
      p.y = y
      race.step()
    }
  }
  move(14, -49)
  click('开始挑战')
  assert.ok(race.active())
  p.set(14, 0, 11)
  race.step()
  assert.equal(race.active(), false)
  move(14, -49)
  click('开始挑战')
  move(29, -68)
  assert.match(race.hint(), /跳过一号/)
  move(29, -68, 0.8)
  assert.match(race.hint(), /跳过三号/)
  move(28, -106, 0.9)
  assert.match(race.hint(), /风铃营地/)
  move(0, -574)
  assert.match(race.hint(), /石滩浅渡/)
  move(-262, -1640)
  move(0, -574)
  assert.match(race.hint(), /马厩风向旗/)
  move(21, 12)
  assert.ok(!race.active() && w.progress.riding.best > 0)
  w.progress.riding.best = 1
  move(14, -49)
  click('开始挑战')
  move(29, -68, 0.8)
  move(28, -106, 0.9)
  move(0, -574)
  move(-262, -1640)
  move(0, -574)
  move(21, 12)
  assert.equal(w.progress.riding.best, 1)
  move(14, -49)
  click('开始挑战')
  w.spawn(14, -49)
  assert.equal(race.active(), false)
})
