import assert from 'node:assert/strict'
import test from 'node:test'
import { Group, Vector3 } from 'three/webgpu'
import { courseRun } from '@niumaverse/games/princess/client/riding/race.js'
import { podium } from '@niumaverse/games/princess/client/riding/competition.ts'

const sample = {
  name: '桥头往返',
  mode: 0,
  revision: 1,
  gates: [
    [0, 0],
    [0, 9],
    [0, 0],
  ],
  jumps: [],
}
const trial = { ...sample, name: '未公开', trial: true, revision: 3 }
const drive = { ...sample, mode: 2, revision: 2 }
function setup() {
  let now = 0
  const all = [],
    packets = []
  const members = new Map()
  for (let id = 1; id <= 3; id++) {
    const pos = new Vector3()
    const member = { name: '选手' + id, mode: 'walk', ready: true, target: pos }
    members.set(id, member)
    const data = {
      routes: structuredClone(id === 1 ? [trial, sample, drive] : [{ ...sample, name: '私人路线' }]),
    }
    const actor = { id, data, pos, member }
    const w = {
      player: { position: pos },
      scene: new Group(),
      rider: { mounted: false },
      progress: { riding: data },
      elevation: () => 0,
      atlas: { camps: [[0, -574]] },
      panel(menu) {
        actor.menu = menu
      },
    }
    const book = {
      message(text) {
        actor.message = text
      },
    }
    const race = courseRun(
      w,
      book,
      new Group(),
      (patch) => {
        if (actor.full) return false
        Object.assign(data, patch)
        return true
      },
      () => now
    )
    const room = {
      self: id,
      members,
      hosting: id === 1,
      request(msg) {
        all[0].net.request(id, structuredClone(msg))
      },
      broadcast(msg) {
        packets.push(structuredClone(msg))
        for (const other of all.slice(1)) other.net.apply(structuredClone(msg))
      },
    }
    function click(label) {
      const choice = actor.menu.actions.find(([text]) => text.includes(label))
      assert.ok(choice, label)
      choice[1]()
    }
    function pick(i) {
      race.panel()
      click('切换路线与版本')
      click(i + '　')
    }
    function step(z, dt = 400, y = 0) {
      now += dt
      pos.set(0, y, z)
      if (id !== 1) all[0].net.pose(id)
      race.step()
    }
    const net = race.online(room)
    Object.assign(actor, { net, race, w, room, click, pick, step })
    all.push(actor)
  }
  for (const a of all.slice(1)) for (let i = 0; i < 3; i++) a.net.sync()
  const [host, guest, other] = all
  return { host, guest, other, packets }
}
test('room slots hide untested drafts, retain revision identity when published and restore the private library', () => {
  const { host, guest, packets } = setup()
  assert.equal(guest.race.count(), 2)
  assert.doesNotMatch(JSON.stringify(packets), /未公开|私人路线/)
  guest.pick(2)
  guest.click('开始挑战')
  guest.step(9)
  assert.match(guest.race.hint(), /2 \/ 2/)
  host.pick(2)
  host.click('开始试跑')
  host.step(9)
  host.step(0)
  assert.equal(guest.race.count(), 3)
  assert.equal(guest.net.entries[3].name, '未公开')
  assert.equal(guest.net.entries[3].top[0].name, '选手1')
  guest.step(0)
  assert.equal(host.data.routes[1].scores[0].ms, 1600)
  assert.equal(host.data.routes[0].best, 800)
  assert.equal(host.data.routes[2].scores, undefined)
  assert.equal(guest.data.routes[0].best, undefined)
  assert.ok(!JSON.stringify(packets).includes(guest.data.runner))
  guest.net.dispose()
  guest.pick(2)
  assert.match(guest.menu.body, /私人路线/)
})
test('concurrent runs use host timing, keep one fastest time per runner and refresh an open panel', () => {
  const { host, guest, other } = setup()
  host.pick(3)
  const board = host.menu.leaderboard
  let updates = 0
  const off = board.subscribe(() => updates++)
  for (const runner of [guest, other]) {
    runner.pick(2)
    runner.click('开始挑战')
  }
  guest.step(9)
  other.step(9)
  guest.step(0)
  other.step(0)
  assert.deepEqual(board.read(), [
    { name: '选手2', ms: 1200 },
    { name: '选手3', ms: 1600 },
  ])
  assert.equal(updates, 2)
  off()
  for (const ms of [800, 200]) {
    guest.pick(2)
    guest.click('开始挑战')
    guest.step(9, ms)
    guest.step(0, ms)
  }
  assert.deepEqual(board.read(), [
    { name: '选手2', ms: 400 },
    { name: '选手3', ms: 1600 },
  ])
  assert.equal(updates, 2)
  assert.deepEqual(other.net.entries[1].top, board.read())
  const rows = podium(
    { scores: Array.from({ length: 9 }, (_, i) => ({ name: 'r' + i, ms: 1000 - i })), best: 140 },
    '房主'
  )
  assert.equal(rows.length, 8)
  assert.deepEqual(rows[0], { name: '房主', ms: 140 })
})
test('a guest cannot provide a time, spoof a mode or start, skip a gate, teleport or finish after leaving', () => {
  const { host, guest } = setup()
  const request = { course: 'start', runner: '4'.repeat(32), slot: 1 }
  for (const msg of [
    { ...request, course: 'finish', ms: 1 },
    { ...request, runner: '__proto__' },
    { ...request, slot: 3 },
  ]) {
    host.net.request(2, msg)
    guest.step(9)
    guest.step(0)
  }
  guest.pos.z = 6.01
  host.net.request(2, request)
  guest.step(9)
  guest.step(0)
  host.net.request(2, { ...request, slot: 2, mode: 2 })
  guest.step(9)
  guest.step(0)
  for (const reason of ['mode', 'jump', 'cancel', 'drop']) {
    host.net.request(2, request)
    guest.step(0)
    if (reason === 'mode') {
      guest.member.mode = 'horse'
      guest.step(9)
      guest.member.mode = 'walk'
    } else if (reason === 'jump') guest.step(28)
    else if (reason === 'drop') host.net.leave(2)
    else host.net.request(2, { course: 'cancel' })
    guest.step(9)
    guest.step(0)
  }
  for (const r of host.data.routes) assert.equal(r.scores, undefined)
})
test('horse checkpoints require clearance, guest results roll back on failed host save and survive a retry', () => {
  const { host, guest } = setup()
  const row = host.data.routes[1]
  row.mode = 1
  row.jumps = [1]
  host.net.update(2)
  guest.member.mode = 'horse'
  guest.w.rider.mounted = true
  for (const fail of [true, false]) {
    host.full = fail
    guest.pick(2)
    guest.click('开始挑战')
    guest.step(9, 400, 0.31)
    assert.match(guest.race.hint(), /1 \/ 2/)
    guest.step(9, 400, 0.32)
    assert.match(guest.race.hint(), /2 \/ 2/)
    guest.step(0)
    assert.equal(guest.race.active(), false)
    if (fail) {
      assert.match(guest.message, /保存失败/)
      assert.equal(guest.net.entries[1].top.length, 0)
    }
  }
  assert.equal(host.data.routes[1].scores[0].ms, 1200)
})
test('a dropped draft never shifts a guest into a different race and corrupt book rows are ignored', () => {
  const { host, guest } = setup()
  guest.pick(2)
  guest.click('开始挑战')
  host.pick(2)
  host.click('清除旧试跑')
  host.click('确认清除')
  guest.step(9)
  guest.step(0)
  assert.equal(host.data.routes[0].scores[0].name, '选手2')
  const before = structuredClone(guest.net.entries)
  for (const row of [
    {
      ...sample,
      gates: [
        [0, 0],
        [0, Infinity],
      ],
    },
    { ...sample, mode: 7 },
    { ...sample, jumps: [10] },
  ]) {
    guest.net.apply({ course: 'entry', slot: 1, count: 3, row, top: [] })
  }
  assert.deepEqual(guest.net.entries, before)
})
