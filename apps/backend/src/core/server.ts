import { simulationPool } from '../workers/pool.ts'
import { roomDirectory } from '../transport/rooms.ts'
import { type SessionPacket, type Command } from '@niumaverse/shared/network/session.ts'
import { mkdirSync } from 'node:fs'
import { dirname } from 'node:path'

const actions: Command['action'][] = ['enter', 'move', 'gather', 'defense', 'leave']

type Options = { dir: string; resources?: string; database: string; workers?: number; online?: boolean }
type Send = (event: unknown) => void
type Link = { write: (msg: any) => void; close: () => void }
export async function createGameServer({
  dir,
  resources = dir,
  database,
  workers = 1,
  online = false,
}: Options) {
  mkdirSync(dirname(database), { recursive: true })
  const pool = await simulationPool(dir, resources, database, workers)
  const clients = new Set<Link>()
  const openRoom = roomDirectory(online)
  let serial = 0
  function connect(send: Send) {
    const key = ++serial
    let open = true,
      room: Link | undefined,
      outstanding = 0
    function simulate({ seq, command }: SessionPacket) {
      if (!Number.isSafeInteger(seq) || !command || typeof command !== 'object' || outstanding >= 32) return
      if (!actions.includes(command.action)) return
      outstanding++
      pool.run(key, command).then((result) => {
        outstanding--
        if (open) send({ kind: 'simulation', seq, result })
      })
    }
    const link: Link = {
      write(msg) {
        if (!open || !msg) return
        if (msg.kind === 'simulation') return simulate(msg)
        if (msg.kind === 'close') {
          room?.close()
          room = undefined
          return
        }
        if (msg.kind === 'host' || msg.kind === 'join') {
          room?.close()
          room = openRoom(send)
        }
        room?.write(msg)
      },
      close() {
        if (!open) return
        open = false
        clients.delete(link)
        room?.close()
        void pool.run(key, { action: 'leave' })
      },
    }
    clients.add(link)
    return link
  }
  return {
    connect,
    async close() {
      for (const client of clients) client.close()
      await pool.close()
    },
  }
}
