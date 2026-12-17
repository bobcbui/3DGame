import test from 'node:test'
import assert from 'node:assert/strict'
import { exhibits } from '@niumaverse/games/princess/client/home/exhibits.ts'
import { validPrint } from '@niumaverse/games/princess/shared/wildlife/album.mjs'

// Only the envelope and transfer are tested here. smoke-lan takes a real
// photograph and checks the browser decoder and the study's textured frame.
function envelope(n) {
  const header = Buffer.from([255, 216, 255, 192, 0, 8, 8, 1, 32, 2, 0, 1, 255, 218, 0, 2])
  const jpeg = Buffer.concat([header, Buffer.alloc(n, 7), Buffer.from([255, 217])]).toString('base64')
  assert.ok(validPrint(jpeg))
  return jpeg
}
function house() {
  const packets = []
  let time = 1000
  const world = {
    progress: {
      photos: {
        frame: { subject: 'drink', jpeg: envelope(140000), at: [2, 3], photographer: 'old' },
        album: { bask: { private: 'album' } },
      },
      fishing: {
        shown: { species: 0, length: 31.1, site: 'test', time: 1, catcher: '海风' },
        log: { 0: { private: 'log' } },
      },
    },
  }
  const client = {
    progress: {
      fishing: { shown: { species: 1, length: 49 } },
      photos: { frame: { subject: 'greet', jpeg: 'own' } },
    },
    angling: {
      display(row) {
        client.tank = row
      },
    },
    photos: {
      show(row) {
        client.wall = row
      },
    },
  }
  const owner = exhibits(world, {
    self: 1,
    hosting: true,
    broadcast: (msg) => packets.push(structuredClone(msg)),
  })
  const visitor = exhibits(
    client,
    { self: 2, hosting: false, request: (m) => owner.request(2, m) },
    () => time
  )
  function receive() {
    visitor.sync()
    assert.ok(packets.length)
    const doc = packets.shift()
    assert.ok(Buffer.byteLength(JSON.stringify(doc)) < 64000)
    visitor.apply(doc)
    return doc
  }
  return {
    packets,
    world,
    owner,
    visitor,
    client,
    receive,
    wait() {
      time += 1600
    },
  }
}
test('only the host display crosses the bridge and leaving restores the personal exhibits', () => {
  const { world, client, visitor, receive, packets } = house()
  const saved = structuredClone(client.progress)
  const first = receive()
  assert.doesNotMatch(JSON.stringify(first), /old|photographer|private|album|log|time/)
  assert.equal(client.tank.site, '游艇码头')
  assert.equal(client.tank.catcher, '海风')
  const seen = []
  const off = visitor.subscribe((row) => seen.push(row))
  for (let i = 0; i < 6; i++) {
    assert.equal(client.wall, undefined)
    const doc = receive()
    assert.equal(doc.offset, 32768 * i)
  }
  assert.equal(seen.length, 2)
  assert.equal(client.wall.jpeg, world.progress.photos.frame.jpeg)
  assert.equal(client.wall.at, undefined)
  visitor.sync()
  assert.equal(packets.length, 0)
  off()
  visitor.dispose()
  assert.deepEqual(client.progress, saved)
  assert.deepEqual(client.wall, saved.photos.frame)
  assert.deepEqual(client.tank, saved.fishing.shown)
})
test('a second display supersedes an incomplete photo, retrying dropped pages and ignoring stale replies', () => {
  const { world, owner, visitor, client, receive, packets, wait } = house()
  receive()
  const stale = receive()
  world.progress.photos.frame = { subject: 'bask', jpeg: envelope(27000) }
  world.progress.fishing.shown = { species: 1, length: 58.5 }
  owner.publish()
  visitor.apply(packets.shift())
  visitor.apply(stale)
  assert.equal(client.tank.length, 58.5)
  visitor.sync()
  const lost = packets.shift()
  assert.equal(lost.offset, 0)
  visitor.apply({ ...lost, to: 3 })
  visitor.apply({ ...lost, offset: 128 })
  visitor.apply({ ...lost, data: '!'.repeat(32768) })
  visitor.sync()
  assert.equal(packets.length, 0)
  wait()
  assert.deepEqual(receive(), lost)
  assert.equal(client.wall, undefined)
  receive()
  assert.equal(client.wall.jpeg, world.progress.photos.frame.jpeg)
  world.progress.photos = {}
  world.progress.fishing = {}
  owner.publish()
  visitor.apply(packets.shift())
  assert.equal(client.wall, undefined)
  assert.equal(client.tank, undefined)
})
test('malformed species, picture declarations, and invalid JPEG data are never displayed', () => {
  const { visitor, client } = house()
  const msg = { exhibit: 'listing', version: 1, size: 4, subject: 'greet', fish: null }
  for (const bad of [
    { size: 190001 },
    { size: -1 },
    { subject: 'unknown' },
    { fish: { species: 8, length: 28 } },
    { fish: { species: 0, length: 70 } },
  ]) {
    visitor.apply({ ...msg, ...bad })
    assert.equal(client.tank, undefined)
  }
  visitor.apply(msg)
  visitor.apply({ exhibit: 'page', version: 1, offset: 0, data: 'AAAA', to: 2 })
  assert.equal(client.wall, undefined)
})
