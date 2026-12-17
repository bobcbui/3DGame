import test from 'node:test'
import assert from 'node:assert/strict'
import { authority } from '@niumaverse/games/princess/client/home/authority.ts'
import { sharing } from '@niumaverse/games/princess/client/home/sharing.js'
import { estateStore } from '@niumaverse/games/princess/client/home/inventory.js'
import { pack, unpack, key } from '@niumaverse/games/princess/client/home/layout.ts'
import { loans } from '@niumaverse/games/princess/client/home/loans.ts'

const sofa = { id: 'estate_sage_settee', upper: false, x: -122, z: 197, yaw: 0 }
const actor = () => ({ ready: true, mode: 'walk', target: { x: -122, y: 16.59, z: 194 } })
const world = () => ({
  progress: { home: [] },
  bag: { 鼠尾草布沙发: 1 },
  save() {},
  elevation: () => 10,
  physics: { vacant: () => true },
})
const copy = (m) => JSON.parse(JSON.stringify(m))
const noop = () => {}
function network(h = world(), g = world()) {
  let now = 0,
    layout = []
  const incoming = [],
    outgoing = [],
    messages = []
  const members = new Map([[2, actor()]])
  const host = sharing(
    h,
    {
      hosting: true,
      members,
      changed: noop,
      direct(id, payload) {
        assert.equal(id, 2)
        outgoing.push(copy(payload))
      },
    },
    { bodies: () => [], accept: () => host.publish(), restore: noop },
    () => now
  )
  const guest = sharing(
    g,
    {
      hosting: false,
      self: 2,
      changed: noop,
      notify: noop,
      request(payload) {
        incoming.push(copy(payload))
      },
    },
    {
      show(r) {
        layout = r
      },
      rows: () => layout,
      changed: noop,
      message: (text) => messages.push(text),
      restore() {
        layout = g.progress.home
      },
    },
    () => now
  )
  function deliver() {
    for (let i = 0; i < 12; i++) {
      if (!incoming.length && !outgoing.length) return
      while (incoming.length) host.request(2, incoming.shift())
      while (outgoing.length) guest.apply(outgoing.shift())
    }
    assert.fail('unexpected request loop')
  }
  function tick() {
    now += 1000
    host.sync()
    guest.sync()
    deliver()
  }
  host.joined(2)
  return {
    guest,
    host,
    incoming,
    outgoing,
    messages,
    tick,
    deliver,
    rows: () => layout,
    allow() {
      host.authorize(2, true)
      deliver()
    },
  }
}

test('a lost approval replays after both clients restart, without double charging or exposing ownership', () => {
  const h = world(),
    g = world()
  g.progress.home = [{ ...sofa, x: -119 }]
  const a = network(h, g)
  a.deliver()
  assert.match(a.guest.place(sofa), /房主/)
  assert.equal(Object.keys(g.progress.workshops ?? {}).length, 0)
  a.allow()
  a.guest.place(sofa)
  const site = h.progress.homestead
  const pending = g.progress.workshops[site].pending
  assert.equal(g.bag.鼠尾草布沙发, undefined)
  a.host.request(2, a.incoming.shift())
  assert.equal(h.progress.home[0].owner, pending.owner)
  assert.equal(h.progress.home[0].loan, pending.op)
  assert.ok(!JSON.stringify(a.outgoing).includes(pending.owner))
  a.host.dropped(2)
  a.guest.dispose()
  assert.equal(a.rows(), g.progress.home)
  const restarted = network(h, g)
  restarted.deliver()
  assert.equal(restarted.guest.live(), false)
  assert.equal(g.progress.workshops[site].pending, undefined)
  assert.equal(g.progress.workshops[site].loans[pending.op], sofa.id)
  assert.equal(h.progress.home.length, 1)
  assert.equal(g.progress.home[0].x, -119)
  assert.equal(g.bag.鼠尾草布沙发, undefined)
  assert.equal(restarted.rows()[0].owner, undefined)
  // The host removes the guest's furniture offline. The first refund
  // acknowledgement is lost, so the room offers the same item again.
  const store = estateStore(h, noop)
  assert.equal(store.remove(h.progress.home[0]), '')
  assert.equal(h.bag.鼠尾草布沙发, 1)
  const back = network(h, g)
  back.guest.apply(back.outgoing.shift())
  back.host.request(2, back.incoming.shift())
  back.guest.apply(back.outgoing.shift())
  back.incoming.length = 0
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.ok(h.progress.returns[pending.op])
  back.tick()
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.deepEqual(h.progress.returns, {})
})

test('co-build rejects incorrect floor, forged height, implausible reach and occupied positions', () => {
  const h = world(),
    g = world()
  const room = network(h, g)
  room.allow()
  for (const item of [
    { ...sofa, upper: true },
    { ...sofa, x: -115, z: 207 },
  ]) {
    room.guest.place(item)
    room.deliver()
    assert.equal(g.bag.鼠尾草布沙发, 1)
    assert.equal(h.progress.home.length, 0)
  }
  h.physics.vacant = () => false
  room.guest.place(sofa)
  room.deliver()
  assert.match(room.messages.at(-1), /占用/)
  h.physics.vacant = () => true
  room.guest.place(sofa)
  const q = room.incoming[0].build.order
  Object.assign(q.row, { y: 800, stand: 'trophy', owner: key(), ready: 12345 })
  room.deliver()
  const row = h.progress.home[0]
  assert.ok(Math.abs(row.y - 16.575) < 0.001)
  assert.equal(row.owner, q.owner)
  assert.equal(row.stand, undefined)
  assert.equal(row.ready, undefined)
  room.guest.remove(room.rows()[0])
  room.deliver()
  room.tick()
  assert.equal(h.progress.home.length, 0)
  assert.equal(g.bag.鼠尾草布沙发, undefined)
  room.guest.undo()
  room.deliver()
  assert.equal(h.progress.home.length, 1)
  assert.deepEqual(h.progress.returns, {})
  room.guest.remove(room.rows()[0])
  room.deliver()
  room.host.authorize(2, false)
  room.tick()
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.deepEqual(h.progress.returns, {})
  assert.equal(room.guest.live(), false)
})

test('revocation and newer layouts invalidate pending edits, including lost snapshots', () => {
  const h = world(),
    g = world()
  const net = network(h, g)
  net.allow()
  net.guest.place(sofa)
  net.host.authorize(2, false)
  net.outgoing.length = 0
  net.deliver()
  net.tick()
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.equal(h.progress.home.length, 0)
  assert.equal(net.guest.live(), false)
  net.allow()
  h.progress.home = [sofa]
  net.host.publish()
  net.deliver()
  net.guest.remove(net.rows()[0])
  h.progress.home = [{ ...sofa, x: -123 }]
  net.host.publish()
  net.deliver()
  assert.equal(h.progress.home[0].x, -123)
  assert.equal(h.bag.鼠尾草布沙发, 1)
})

test('one-level trials detect competing editors and preserve independent placements', () => {
  const h = world()
  h.progress.home = [sofa]
  const edit = authority(h, () => '', noop)
  const owners = [key(), key()]
  function act(peer, action, row, index = 0) {
    return edit.apply(
      peer,
      actor(),
      { action, op: key(), owner: owners[peer], available: 1, row, index },
      true,
      true
    ).reason
  }
  assert.equal(act(0, 'move', { ...sofa, x: -123 }), '')
  assert.equal(act(1, 'place', { ...sofa, x: -117 }), '')
  assert.equal(act(0, 'undo'), '')
  assert.equal(h.progress.home[0].x, -122)
  assert.equal(h.progress.home[1].x, -117)
  assert.equal(act(0, 'move', { ...sofa, x: -124 }), '')
  assert.equal(act(1, 'move', { ...sofa, x: -125 }), '')
  assert.match(act(0, 'undo'), /已变更/)
  assert.equal(h.progress.home[0].x, -125)
})

test('write failures roll back reservations, edits, and refunds without losing retry data', () => {
  const h = world(),
    g = world()
  const fail = () => {
    throw Error('disk full')
  }
  const net = network(h, g)
  net.allow()
  g.save = fail
  assert.match(net.guest.place(sofa), /写入失败/)
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.equal(net.incoming.length, 0)
  g.save = noop
  h.save = fail
  net.guest.place(sofa)
  net.deliver()
  assert.equal(h.progress.home.length, 0)
  assert.equal(g.bag.鼠尾草布沙发, 1)
  h.save = noop
  net.guest.place(sofa)
  g.save = fail
  net.deliver()
  assert.equal(h.progress.home.length, 1)
  const book = loans(g, h.progress.homestead)
  assert.ok(book.read().pending)
  g.save = noop
  net.tick()
  assert.equal(book.read().pending, undefined)
  assert.equal(h.progress.home.length, 1)
  net.guest.undo()
  net.deliver()
  g.save = fail
  net.tick()
  assert.equal(g.bag.鼠尾草布沙发, undefined)
  assert.equal(Object.keys(h.progress.returns).length, 1)
  g.save = noop
  net.tick()
  assert.equal(g.bag.鼠尾草布沙发, 1)
  assert.deepEqual(h.progress.returns, {})
})

test('bounded snapshot size, farm state, specimen label filtering and invalid frames', () => {
  const rows = Array.from({ length: 200 }, () => ({
    ...sofa,
    id: 'estate_antler_trophy',
    plaque: '🐟'.repeat(24),
    x: -129.52712345678912,
    z: 201.21122334455665,
    y: 16.575000000000003,
    yaw: -1.78929384098132,
    pattern: 2,
    owner: key(),
    loan: key(),
  }))
  rows[0] = { id: 'coop', x: -140, y: 5, z: 87, yaw: 1, ready: 6000, hen: true }
  const data = pack(rows)
  assert.ok(Buffer.byteLength(JSON.stringify(data)) < 64000)
  assert.equal(unpack(data)[0].hen, true)
  assert.equal(unpack(data)[1].pattern, 2)
  assert.equal(unpack([...data, data[0]]), undefined)
  for (const bad of [
    { id: '__proto__' },
    { y: NaN },
    { stand: 'unknown' },
    { x: Infinity },
    { upper: true, x: 150 },
  ])
    assert.equal(unpack(pack([{ ...sofa, ...bad }])), undefined)
})
