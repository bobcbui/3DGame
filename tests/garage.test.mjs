import test from 'node:test'
import assert from 'node:assert/strict'
import { Group, Scene } from 'three/webgpu'
import { files, decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { gates, recorder, playback, oldGarage } from '@niumaverse/games/princess/shared/garage/records.mjs'
import { race } from '@niumaverse/games/princess/client/garage/circuit.js'

test('per-car settings and laps migrate once, without importing arbitrary fields or invalid paths', () => {
  const last = {
    time: 80000,
    sectors: [30000, 35000, 15000],
    path: [
      [0, -42, 3, -63, 0],
      [80000, -42, 3, -63, 0.3],
    ],
    player_id: 'private',
  }
  const settings = {
    vehicle: 'sprint',
    show_ghost: false,
    vehicle_paints: { touring: '#ff9933', sprint: '#647bb5', other: '#badbad' },
    vehicle_laps: { sprint: { last }, rose: { best: { time: 42, sectors: [1, 2, 3] } }, other: { last } },
    best_lap: 79500,
  }
  const row = decodeLegacy(files[0], {
    format: 'morph-space',
    version: 3,
    items: { racing_sprint_kart: 1 },
    settings,
  })
  const profile = { games: { princess: { garage: { paints: { touring: '#539baa' } } } } }
  migrate(profile, [row])
  const data = profile.games.princess.garage
  assert.equal(profile.bag.海岬竞速卡丁车, 1)
  assert.equal(data.selected, 'sprint')
  assert.equal(data.ghost, false)
  assert.equal(data.best, 79500)
  assert.deepEqual(data.paints, { touring: '#539baa', sprint: '#647bb5' })
  assert.deepEqual(Object.keys(data.laps), ['sprint'])
  assert.deepEqual(data.laps.sprint.last.path, last.path)
  assert.equal(JSON.stringify(data).includes('private'), false)
  data.ghost = true
  migrate(profile, [row])
  assert.equal(profile.games.princess.garage.ghost, true)
  last.path[1][0] = -50
  assert.equal(oldGarage(settings).laps.sprint.last.path, undefined)
  assert.equal(oldGarage({ vehicle: '__proto__' }), undefined)
})
test('long laps use bounded samples, retain the exact finish and interpolate through the shortest angle', () => {
  const record = recorder(),
    car = new Group()
  for (let i = 0; i < 18000; i++) record.sample(i * 100, car.position, 0)
  const { path } = record.finish(1800000, car.position, 0)
  assert.ok(path.length <= 4800)
  assert.equal(path[0][0], 0)
  assert.equal(path.at(-1)[0], 1800000)
  const replay = playback(
    [
      [0, 0, 0, 0, 3.1],
      [100, 10, 0, 0, -3.1],
    ],
    car
  )
  replay(50)
  assert.equal(car.position.x, 5)
  assert.ok(Math.abs(car.rotation.y - Math.PI) < 1e-4)
  replay(101)
  assert.equal(car.visible, false)
})
test('lakeside checks ordered gates, shows only the previous lap, keeps best and cancels on dismount', () => {
  const w = {
    scene: new Scene(),
    player: new Group(),
    ride: new Group(),
    elapsed: 0,
    elevation: () => 3,
    progress: {},
    rider: { race: { active: () => false } },
    ticks: [],
    clean: [],
    near(x, z, d) {
      return Math.hypot(x - this.player.position.x, z - this.player.position.z) <= d
    },
  }
  let ms = 0,
    saves = 0
  const messages = []
  const motor = { id: 'rose' }
  const lap = race(
    w,
    { message: (v) => messages.push(v) },
    motor,
    (data) => {
      w.progress.garage = data
      saves++
      return true
    },
    () => ms
  )
  function pass(i, dt = 1000) {
    ms += dt
    w.player.position.set(gates[i][0], 3, gates[i][1])
    w.ticks[0]()
  }
  pass(0)
  pass(3)
  pass(4)
  pass(5)
  assert.equal(saves, 0)
  assert.match(lap.hint(), /检查点 1/)
  for (let i = 1; i <= 5; i++) pass(i)
  const best = w.progress.garage.laps.rose.best
  assert.deepEqual(best, { time: 8000, sectors: [5000, 2000, 1000] })
  pass(0)
  assert.equal(saves, 1)
  pass(3)
  pass(0)
  const ghost = () => w.scene.getObjectByName('上一圈影子车')
  assert.ok(ghost()?.visible)
  for (let i = 1; i <= 5; i++) pass(i, 2000)
  assert.equal(ghost(), undefined)
  assert.equal(saves, 2)
  assert.equal(w.progress.garage.laps.rose.last.time, 10000)
  assert.deepEqual(w.progress.garage.laps.rose.best, best)
  assert.ok(messages.some((v) => v.includes('较上圈快')))
  assert.ok(messages.some((v) => v.includes('较上圈慢')))
  pass(3)
  pass(0)
  pass(1)
  w.ride = null
  pass(2)
  assert.equal(ghost(), undefined)
  assert.equal(lap.hint(), '')
  assert.equal(saves, 2)
  w.progress.garage.ghost = false
  w.ride = new Group()
  pass(0)
  assert.equal(ghost(), undefined)
  motor.id = 'sprint'
  lap.clear()
  pass(0)
  for (let i = 1; i <= 5; i++) pass(i)
  assert.equal(w.progress.garage.laps.sprint.best.time, 5000)
  assert.equal(w.progress.garage.best, 5000)
  assert.equal(w.progress.garage.laps.rose.best.time, 8000)
})
