import { test } from 'node:test'
import assert from 'node:assert/strict'
import gateway from '@niumaverse/backend/transport/endpoint.cjs'
const { endpoint, parseAddress } = gateway
const look = { gender: 'female', name: '晚星', wardrobe: {}, body_proportions: 5 }
function link(t) {
  const queue = []
  const client = endpoint((ev) => queue.push(ev), { local: true, port: 0 })
  t.after(() => client.close())
  return {
    ...client,
    async read(kind) {
      for (let i = 0; i < 150; i++) {
        const ix = queue.findIndex((e) => e.kind === kind)
        if (ix !== -1) return queue.splice(ix, 1)[0]
        await new Promise((r) => setTimeout(r, 8))
      }
      assert.fail('missing ' + kind + ' / ' + JSON.stringify(queue))
    },
  }
}
test('LAN invites accept only literal private endpoints and the full code', () => {
  const suffix = ':29762#0123456789abcdef'
  for (const ip of ['localhost', '172.32.0.1', '0.0.0.0', '8.8.8.8', '1.1.1.1@127.0.0.1', '10.256.3.2'])
    assert.equal(parseAddress(ip + suffix), undefined)
  for (const ip of ['127.0.0.1', '10.0.3.2', '172.16.23.180', '192.168.0.2'])
    assert.equal(parseAddress(ip + suffix).ip, ip)
  assert.equal(parseAddress('127.0.0.1:29763'), undefined)
})
test('estate equipment updates reach current and newly joined players with the sender identity', async (t) => {
  const host = link(t)
  const game = 'princess'
  host.write({ kind: 'host', game, look })
  const address = (await host.read('welcome')).links[0]
  const guest = link(t)
  guest.write({ kind: 'join', game, look, address })
  const { peer } = await guest.read('welcome')
  const wardrobe = { backpack: 'pack' }
  guest.write({ kind: 'outfit', peer: 1, wardrobe })
  assert.deepEqual(await host.read('outfit'), { kind: 'outfit', peer, wardrobe })
  const visitor = link(t)
  visitor.write({ kind: 'join', game, look, address })
  const roster = new Map((await visitor.read('welcome')).roster)
  assert.deepEqual(roster.get(peer), { ...look, wardrobe })
  assert.deepEqual(roster.get(1), look)
  host.write({ kind: 'outfit', wardrobe })
  assert.deepEqual(await guest.read('outfit'), { kind: 'outfit', peer: 1, wardrobe })
})
const game = 'princess',
  cap = 6
test(game + ' authenticates, caps membership, stamps identity and frees slots', async (t) => {
  const host = link(t)
  host.write({ kind: 'host', game, look })
  const {
    links: [address],
  } = await host.read('welcome')
  const join = (gameId = game, invite = address, ticket) => {
    const guest = link(t)
    guest.write({ kind: 'join', game: gameId, look, address: invite, ticket })
    return guest
  }
  for (const bad of [
    join('unknown'),
    join('tanks'),
    join(game, address.slice(0, -1) + (address.endsWith('0') ? '1' : '0')),
  ])
    assert.ok((await bad.read('end')).reason)
  let guest, ticket
  for (let i = 2; i <= cap; i++) {
    guest = join()
    const welcome = await guest.read('welcome')
    assert.equal(welcome.roster.length, i)
    ticket = welcome.ticket
    assert.match(ticket, /^[a-f0-9]{32}$/)
    assert.ok(!JSON.stringify(welcome.roster).includes(ticket))
    const add = await host.read('add')
    assert.equal(add.peer, i)
    assert.ok(!JSON.stringify(add).includes(ticket))
  }
  assert.match((await join().read('end')).reason, /已满/)
  guest.write({ kind: 'state', value: 'invalid' })
  guest.write({ kind: 'request', peer: 1, value: 'seat' })
  assert.deepEqual(await host.read('request'), { kind: 'request', peer: cap, value: 'seat' })
  host.write({ kind: 'state', value: 'host' })
  assert.equal((await guest.read('state')).value, 'host')
  guest.close()
  assert.equal((await host.read('drop')).peer, cap)
  const returning = join(game, address, ticket)
  assert.equal((await returning.read('welcome')).peer, cap)
  assert.equal((await host.read('add')).peer, cap)
  returning.close()
  assert.equal((await host.read('drop')).peer, cap)
  const back = join()
  assert.equal((await back.read('welcome')).peer, cap + 1)
  host.close()
  assert.match((await back.read('end')).reason, /断开/)
})
