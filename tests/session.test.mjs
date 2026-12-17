import test from 'node:test'
import assert from 'node:assert/strict'
import { enterSession } from '@niumaverse/networking/session.ts'

test('desktop ignores delayed IPC from the previous game and settles pending calls on disconnect', async (t) => {
  let listener
  const sent = []
  const link = {
    listen(fn) {
      listener = fn
      return () => {
        listener = undefined
      }
    },
    write(packet) {
      sent.push(packet)
    },
  }
  const respond = (packet, result) => listener({ kind: 'simulation', seq: packet.seq, result })
  const dataset = {}
  const globals = {
    window: { gameLink: link },
    localStorage: { getItem: () => 'a'.repeat(32) },
    document: { body: { dataset } },
  }
  for (const [name, value] of Object.entries(globals)) {
    const old = Object.getOwnPropertyDescriptor(globalThis, name)
    Object.defineProperty(globalThis, name, { value, configurable: true })
    t.after(() => {
      if (old) Object.defineProperty(globalThis, name, old)
      else delete globalThis[name]
    })
  }
  const first = enterSession('princess')
  respond(sent[0], { ok: true })
  const game = await first
  game.close()
  assert.equal(listener, undefined)
  assert.equal(sent[1].command.action, 'leave')
  const second = enterSession('defense')
  respond(sent[0], { ok: false, reason: 'old' })
  respond(sent[2], { ok: true })
  const match = await second
  assert.equal(dataset.simulation, 'embedded')
  const request = match.defense({ action: 'defense', op: 'start' })
  respond(sent[1], { ok: true })
  respond({ seq: 0 }, { ok: false, reason: 'offline' })
  assert.deepEqual(await request, { ok: false, reason: 'offline' })
  match.close()
  assert.equal(listener, undefined)
  assert.equal(dataset.simulation, undefined)
})
