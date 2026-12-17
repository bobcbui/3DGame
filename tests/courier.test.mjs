import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { Group, Scene } from 'three/webgpu'
import { files, decodeLegacy } from '@niumaverse/games/princess/shared/legacy.mjs'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { stewardProfile } from '@niumaverse/games/princess/client/courier/scenery.js'
import {
  freshness,
  damage,
  onGravel,
  supplies,
  oldOrders,
  pickup,
} from '@niumaverse/games/princess/shared/courier/orders.mjs'
import { garage } from '@niumaverse/games/princess/client/garage/garage.js'
import { delivery } from '@niumaverse/games/princess/client/courier/delivery.js'

test('the steward uses the original three studio pieces without altering the player presets', () => {
  const db = JSON.parse(readFileSync('content/tables/catalog.json'))
  const initial = structuredClone(db.male.default)
  const c = stewardProfile(db)
  assert.equal(c.name, '管家安德')
  assert.equal(c.gender, 'male')
  assert.equal(c.body_height, 58)
  for (const [slot, id] of Object.entries(c.wardrobe)) assert.equal(db.male.pieces[id][0], slot)
  assert.deepEqual(c.wardrobe, { top: 'night_jacket', pants: 'cargo', shoes: 'ink_shoes' })
  assert.deepEqual(db.male.default, initial)
})
test('flowers age in wall time, with the original kit thresholds', () => {
  assert.equal(freshness(5, 5), 100)
  assert.equal(freshness(5, 215), 50)
  assert.equal(freshness(5, 425), 0)
  assert.equal(freshness(5, 900), 0)
  assert.deepEqual([100, 80, 79.99, 45, 44.99, 0.01, 0].map(supplies), [3, 3, 2, 2, 1, 1, 0])
})
test('gravel rattles porcelain above 6.5 m/s, sudden deceleration damages it on either road', () => {
  assert.ok(onGravel(-15, 31))
  assert.ok(onGravel(-19, 21))
  assert.ok(!onGravel(-45, 41))
  assert.equal(damage(6.5, 6.5, 1, true), 0)
  assert.equal(damage(13, 13, 1, false), 0)
  for (const hz of [30, 60, 120]) {
    let total = 0
    for (let i = 0; i < hz; i++) total += damage(-16.5, -16.5, 1 / hz, true)
    assert.ok(Math.abs(total - 6.5) < 1e-6)
    total = 0
    for (let i = 0; i < hz; i++)
      total += damage(30 - (23 * (i + 1)) / hz, 30 - (23 * i) / hz, 1 / hz, false)
    assert.ok(Math.abs(total - 12) < 1e-6)
  }
})
test('legacy courier records merge once, omitting previous vehicles, private ids and already paid orders', () => {
  const settings = {
    steward_order: {
      kind: 'china',
      id: 'private',
      stage: 'loaded',
      loan: true,
      previous: 'sprint',
      condition: 61,
      started: 2,
    },
    courier_records: {
      china: { count: 2, quality: 80, kits: 3, actor: 'private' },
      flowers: { count: -1 },
    },
  }
  const row = decodeLegacy(files[0], { format: 'morph-space', version: 3, items: {}, settings })
  const profile = { imported: ['space'] }
  migrate(profile, [row])
  const data = profile.games.princess.courier
  assert.deepEqual(data, {
    order: { kind: 'china', stage: 'pickup', started: 0, condition: 61 },
    records: { china: { count: 2, quality: 80, kits: 3 } },
  })
  data.order = undefined
  migrate(profile, [row])
  assert.equal(data.order, undefined)
  assert.equal(oldOrders(settings, { 'courier/private': true }).order, undefined)
  assert.equal(oldOrders({ steward_order: { ...settings.steward_order, kind: '__proto__' } }), undefined)
  const loaded = oldOrders({ steward_order: { ...settings.steward_order, kind: 'flowers' } })
  assert.equal(loaded.order.started, 2)
})
function setup(order) {
  let time = 500
  const w = {
    scene: new Scene(),
    player: new Group(),
    rider: { horse: new Group(), mounted: true },
    progress: { courier: { order, records: {} } },
    buildings: [],
    ticks: [],
    clean: [],
    bag: {},
    vehicles: [],
    elevation: () => 3,
    avatar: { pose() {} },
    physics: { vehicle() {}, prop() {}, removeVehicle() {} },
    atlas: { camps: [[], [-380, -1510]] },
    save() {},
    near(x, z, r) {
      return Math.hypot(x - this.player.position.x, z - this.player.position.z) <= r
    },
  }
  w.player.position.set(14, 3, -42)
  const car = new Group()
  w.garage = garage(w, { message() {} }, {}, car, new Group())
  const courier = delivery(w, { message() {} }, {}, [new Group(), new Group(), car], () => time)
  return {
    w,
    courier,
    tick(at) {
      time = at
      for (const f of w.ticks) f(1, 1 / 30)
    },
  }
}
test('reloaded flowers keep their age and wilt without paying, while the porcelain crate returns to pickup', () => {
  const flower = setup({ kind: 'flowers', stage: 'loaded', condition: 100, started: 100 })
  flower.tick(519)
  assert.equal(flower.w.progress.courier.order.stage, 'loaded')
  flower.tick(520)
  assert.equal(flower.w.progress.courier.order, undefined)
  assert.deepEqual(flower.w.bag, {})
  const china = setup({ kind: 'china', stage: 'loaded', condition: 47, started: 100 })
  assert.deepEqual(china.w.progress.courier.order, {
    kind: 'china',
    stage: 'pickup',
    condition: 47,
    started: 0,
  })
  assert.equal(china.w.vehicles.length, 1)
})
test('teleporting with cargo cannot award a delivery, including when storage is full', () => {
  const { w, tick } = setup({ kind: 'flowers', stage: 'loaded', condition: 100, started: 400 })
  assert.ok(w.near(...pickup.flowers, 2))
  w.save = () => {
    throw Error('quota')
  }
  w.player.position.set(-380, 0, -1510)
  tick(501)
  assert.equal(w.progress.courier.order.stage, 'pickup')
  assert.deepEqual(w.bag, {})
})
