import test from 'node:test'
import assert from 'node:assert/strict'
import { waypoints } from '@niumaverse/games/princess/client/party.js'
import course from '../content/rules/course.json' with { type: 'json' }

function setup() {
  const [x, z] = course.trails[0][0]
  const me = { name: '东', ready: true, mode: 'walk', target: { x, z } }
  const peer = { ...me, name: '西', target: { x: x + 1, z: z + 1 } }
  const members = new Map([
    [1, me],
    [3, peer],
  ])
  const animal = { name: '角鹿', health: 2, uid: '5/3', obj: { visible: true, position: { x: x + 14, z } } }
  const w = { bounds: [-38303, 19297, -21031, 17369], player: { position: { x, z } }, enemies: [animal] }
  let now = 0,
    packet
  const guest = waypoints(w, { members, limit: 6, hosting: false }, () => now)
  const room = {
    members,
    limit: 6,
    hosting: true,
    connected: true,
    broadcast(msg) {
      packet = structuredClone(msg)
      guest.apply(packet.marks)
    },
    request(msg) {
      host.accept(1, msg.mark)
    },
  }
  const host = waypoints(w, room, () => now)
  return {
    x,
    z,
    host,
    guest,
    w,
    animal,
    peer,
    packet: () => packet,
    step(t) {
      now += t
      host.sync()
    },
  }
}
test('marks use host identity, bounds, one per player and expire after 45 seconds', () => {
  const { host, guest, peer, step, x, z } = setup()
  host.accept(3, { kind: 'point', x, z, title: 'xxx', name: 'xxx' })
  assert.equal(guest.list()[0].name, '西 · 集合点')
  host.accept(3, { kind: 'point', x: x + 1, z })
  assert.equal(guest.list().length, 1)
  for (const v of [null, NaN, Infinity, 20000]) host.accept(3, { kind: 'point', x: v, z })
  assert.equal(guest.list()[0].x, x + 1)
  peer.mode = 'private'
  host.accept(3, { kind: 'point', x: 0, z: 0 })
  assert.equal(guest.list()[0].x, x + 1)
  host.action('KeyG')
  assert.equal(guest.list()[1].name, '东 · ' + course.clues[0][0])
  host.drop(3)
  assert.equal(guest.list().length, 1)
  step(44999)
  assert.equal(guest.list().length, 1)
  step(1)
  assert.deepEqual(guest.list(), [])
  assert.deepEqual(host.list(), [])
})
test('host tracks a nearby animal, rejects remote or invalid selections and prunes a defeated one', () => {
  const { w, animal, x, z, guest, host, step, peer } = setup()
  w.target = animal
  host.action('KeyG')
  assert.equal(guest.list()[0].name, '东 · 角鹿')
  animal.obj.position.x = x + 22
  step(230)
  assert.equal(guest.list()[0].x, x + 22)
  peer.target.x += 130
  host.accept(3, { kind: 'prey', uid: animal.uid, x, z })
  host.accept(3, { kind: 'trail', x, z })
  guest.apply([[8, 1, 0, 'invalid', 14000]])
  assert.equal(guest.list().length, 1)
  animal.health = 0
  step(210)
  assert.deepEqual(guest.list(), [])
})
