import { createMatch } from '@niumaverse/games/defense/server/match.ts'
import { initPhysics } from '@niumaverse/engine/physics/static.ts'
import { collisions } from './collision.ts'
import { parentPort, workerData } from 'node:worker_threads'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { gunzipSync } from 'node:zlib'
import { spatialKernel } from '@niumaverse/engine/compute/bindings/spatial.js'
import { sampleHeight } from '@niumaverse/engine/terrain/height.js'
import { fixedStep } from '@niumaverse/engine/simulation/step.ts'
import { games, isGame } from '@niumaverse/games/server.ts'
import { gather, mapPoints } from '@niumaverse/games/princess/server/resources.ts'
import {
  validPosition,
  sessionVersion,
  type Command,
  type Position,
  type Result,
} from '@niumaverse/shared/network/session.ts'
import { rewardStore } from '../database/rewards.ts'

type Player = {
  match?: ReturnType<typeof createMatch>
  identity: string
  game: keyof typeof games
  position?: Position
}
const players = new Map<number, Player>()
const port = parentPort!
async function start() {
  await initPhysics()
  const physics = collisions(workerData.dir)
  const kernel = await spatialKernel(workerData.module)
  const rewards = rewardStore(workerData.database)
  let loaded = false
  function loadTerrain() {
    if (loaded) return
    const buf = gunzipSync(readFileSync(join(workerData.resources, 'data', 'terrain', 'survey.gzdata')))
    const start = 4 + buf.readUInt32LE(0)
    const { tiles } = JSON.parse(buf.toString('utf8', 4, start))
    kernel.loadSurvey(buf.subarray(start), tiles)
    kernel.loadPoints(mapPoints)
    loaded = true
  }
  function handle(key: number, c: Command): Result {
    if (c.action === 'leave') {
      players.delete(key)
      return { ok: true }
    }
    if (c.action === 'enter') {
      if (
        !isGame(c.game) ||
        c.version !== sessionVersion ||
        typeof c.identity !== 'string' ||
        !/^[a-f0-9]{32}$/.test(c.identity)
      )
        return { ok: false, reason: 'session' }
      if (c.game === 'princess') loadTerrain()
      physics.scene(c.game)
      players.set(key, {
        match: c.game === 'defense' ? createMatch() : undefined,
        identity: c.identity,
        game: c.game,
      })
      return { ok: true }
    }
    const p = players.get(key)
    if (c.action === 'defense') return p?.match?.command(c) ?? { ok: false, reason: 'game' }
    if (!p || !validPosition(c.position)) return { ok: false, reason: 'position' }
    const { x, y, z } = c.position
    const [x0, x1, z0, z1] = games[p.game].bounds
    if (x < x0 || x > x1 || z < z0 || z > z1) return { ok: false, reason: 'bounds' }
    if (physics.scene(p.game).blocked(x, y, z))
      return { ok: false, reason: 'collision', position: p.position }
    if (c.action === 'move') {
      p.position = { x, y, z }
      return {
        ok: true,
        position: p.position,
        nearby: p.game === 'princess' ? kernel.nearbyCount(x, z, 180) : undefined,
        ground: p.game === 'princess' ? sampleHeight(kernel, x, z, 4) : undefined,
      }
    }
    if (
      c.action !== 'gather' ||
      p.game !== 'princess' ||
      !p.position ||
      Math.hypot(x - p.position.x, z - p.position.z) > 3
    )
      return { ok: false, reason: 'position' }
    const site = gather(kernel, x, z, c.id)
    if (!site) return { ok: false, reason: 'range' }
    const now = Date.now()
    const reward = { item: site.item, count: site.count, xp: site.xp, until: now + site.cooldown }
    return rewards.grant(p.identity, c.id, reward, now)
      ? { ok: true, reward }
      : { ok: false, reason: 'cooldown' }
  }
  type Request = { key: number; ticket: number; command: Command }
  let pending: Request[] = []
  const clock = fixedStep(30, (dt) => {
    for (const player of players.values()) player.match?.advance(dt)
    const batch = pending
    pending = []
    for (const { key, ticket, command } of batch) {
      try {
        port.postMessage({ ticket, result: handle(key, command) })
      } catch (error) {
        console.error(error)
        port.postMessage({ ticket, result: { ok: false, reason: 'server' } })
      }
    }
  })
  port.on('message', (msg: Request | null) => {
    if (msg === null) {
      clearInterval(clock)
      physics.dispose()
      rewards.close()
      port.close()
      return
    }
    pending.push(msg)
  })
  port.postMessage({ ready: true })
}
start().catch((error) => {
  console.error(error)
  process.exit(1)
})
