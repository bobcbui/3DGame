import { test } from 'node:test'
import assert from 'node:assert/strict'
import { once } from 'node:events'
import { spawn } from 'node:child_process'
import { cpSync, mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { WebSocket } from 'ws'
import { games } from '@niumaverse/games/server.ts'
import { sessionVersion } from '@niumaverse/shared/network/session.ts'
import hunt from '../content/tables/hunt.json' with { type: 'json' }
import { spatialKernel } from '@niumaverse/engine/compute/bindings/spatial.js'

test('server and browser load the same kernel, with independent memory and bounded AOI results', async () => {
  const wasm = readFileSync('build/wasm/engine.wasm')
  assert.deepEqual(readFileSync('build/server/engine.wasm'), wasm)
  const module = await WebAssembly.compile(wasm)
  const a = await spatialKernel(module),
    b = await spatialKernel(module)
  assert.notEqual(a.scratch.buffer, b.scratch.buffer)
  const points = hunt.beasts.flatMap(([, x, z]) => [x, z])
  a.loadPoints(points)
  for (const [, x, z] of hunt.beasts) {
    const ids = hunt.beasts.flatMap(([, u, v], i) => (Math.hypot(x - u, z - v) <= 180 ? [i] : []))
    assert.equal(a.nearbyCount(x, z, 180), ids.length)
    assert.deepEqual(Array.from(a.nearby(x, z, 180).sort()), ids)
  }
  assert.throws(() => a.loadPoints([1]))
  assert.throws(() => a.nearby(0, 0, -1))
  assert.equal(b.nearbyCount(0, 0, 50000), 0)
  assert.equal(b.scratch[1], 0)
})

async function launch(t, online = false) {
  const cwd = mkdtempSync(join(tmpdir(), 'niumaverse-test-'))
  cpSync('build/server', cwd, { recursive: true })
  const sockets = []
  const env = {
    ...process.env,
    PORT: '0',
    HOST: '127.0.0.1',
    NIUMA_WORKERS: '2',
    NIUMA_DB: join(cwd, 'state.sqlite'),
    WEB_ROOT: '',
    PUBLIC_ORIGIN: online ? 'https://example.invalid' : '',
  }
  const server = spawn(process.execPath, ['server.cjs'], {
    cwd,
    env,
    windowsHide: true,
    stdio: ['ignore', 'pipe', 'pipe'],
  })
  let error = ''
  server.stderr.on('data', (s) => {
    error += s
  })
  const stopped = once(server, 'exit')
  t.after(async () => {
    for (const s of sockets) s.terminate()
    if (server.exitCode === null) server.kill()
    await stopped
    rmSync(cwd, { recursive: true, force: true, maxRetries: 4 })
  })
  const text = await Promise.race([
    once(server.stdout, 'data').then(([s]) => String(s)),
    stopped.then(() => null),
  ])
  assert.ok(text, error)
  const url = text.trim()
  assert.equal((await (await fetch(url + '/healthz')).json()).compute, 'wasm')
  assert.equal((await fetch(url + '/engine.wasm')).status, 404)
  assert.equal((await fetch(url + '/state.sqlite')).status, 404)
  return async (origin = env.PUBLIC_ORIGIN || url) => {
    const sock = new WebSocket(url.replace('http:', 'ws:') + '/local-room', { origin })
    await once(sock, 'open')
    sockets.push(sock)
    let seq = 0
    return async (command) => {
      const event = once(sock, 'message')
      sock.send(JSON.stringify({ kind: 'simulation', command, seq: ++seq }))
      const [bytes] = await event
      const reply = JSON.parse(String(bytes))
      assert.equal(reply.seq, seq)
      return reply.result
    }
  }
}
test(
  'standalone build runs outside the repository and persists atomic harvest cooldowns across workers',
  { timeout: 30000 },
  async (t) => {
    const connect = await launch(t)
    await assert.rejects(connect('https://other.invalid'), /40[13]/)
    const a = await connect(),
      b = await connect()
    const enter = { action: 'enter', game: 'princess', identity: '1'.repeat(32), version: sessionVersion }
    assert.equal((await a({ ...enter, game: 'invalid' })).ok, false)
    assert.equal((await a({ ...enter, version: 0 })).ok, false)
    for (const game of Object.keys(games)) assert.equal((await a({ ...enter, game })).ok, true)
    await a({ ...enter, game: 'defense' })
    assert.equal((await a({ action: 'move', position: { x: 18, y: 0, z: 18 } })).reason, 'collision')
    const buy = await a({ action: 'defense', op: 'build', pad: 0, choice: 'arc', gold: 99999 })
    assert.equal(buy.defense.state.gold, 186)
    assert.equal(buy.defense.state.pads[0].tier, 1)
    assert.equal((await a({ action: 'defense', op: 'build', pad: 90, choice: 'arc' })).ok, false)
    await a({ action: 'defense', op: 'start' })
    const poll = { action: 'defense', op: 'poll', rate: 2 }
    await a(poll)
    await new Promise((resolve) => setTimeout(resolve, 270))
    const paused = await a({ action: 'defense', op: 'pause' })
    assert.ok(paused.defense.state.units[0].distance > 0)
    const again = await a(poll)
    assert.deepEqual(again.defense.state, paused.defense.state)
    const [id, x, z, item, count] = hunt.resources[0]
    const position = { x, y: 0, z }
    const take = { action: 'gather', position, id, item: 'wrong', count: 999999 }
    for (const client of [a, b]) {
      assert.equal((await client(enter)).ok, true)
      assert.equal((await client(take)).ok, false)
      assert.equal((await client({ action: 'move', position: { x: 999999, y: 0, z: 1 } })).ok, false)
      const r = await client({ action: 'move', position })
      assert.ok(r.ok && Number.isFinite(r.ground))
      assert.equal((await client({ ...take, id: 'not-a-site' })).ok, false)
    }
    const results = await Promise.all([a(take), b(take)])
    assert.equal(results.filter((r) => r.ok).length, 1)
    const reward = results.find((r) => r.ok).reward
    assert.equal(reward.item, item)
    assert.equal(reward.count, count)
    assert.equal(results.find((r) => !r.ok).reason, 'cooldown')
    assert.equal((await a({ action: 'leave' })).ok, true)
    assert.equal((await a(take)).ok, false)
    const c = await connect()
    await c(enter)
    await c({ action: 'move', position })
    assert.equal((await c(take)).reason, 'cooldown')
  }
)
