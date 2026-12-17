import protocol from '@niumaverse/shared/network/protocol.cjs'
import {
  sessionVersion,
  type Position,
  type Result,
  type Reply,
  type Command,
  type SessionPacket,
} from '@niumaverse/shared/network/session.ts'

type Link = {
  remote?: boolean
  write: (packet: SessionPacket) => void
  listen: (callback: (reply: Reply) => void) => () => void
}
declare global {
  interface Window {
    gameLink?: Link
  }
}

function identity() {
  const key = 'simulation.player.v1'
  let id = localStorage.getItem(key)
  if (!id || !/^[a-f0-9]{32}$/.test(id)) {
    id = Array.from(crypto.getRandomValues(new Uint8Array(16)), (v) =>
      v.toString(16).padStart(2, '0')
    ).join('')
    localStorage.setItem(key, id)
  }
  return id
}

// IPC replies from the previous scene can arrive after the next listener is attached.
let seq = 0
export async function enterSession(game: string) {
  const ipc = window.gameLink
  let socket: WebSocket | undefined, unsubscribe: (() => void) | undefined
  let closed = false,
    last = 0,
    waiting = false
  const pending = new Map<number, (result: Result) => void>()
  function disconnect() {
    if (closed) return
    closed = true
    unsubscribe?.()
    socket?.close()
    for (const finish of pending.values()) finish({ ok: false, reason: 'offline' })
    pending.clear()
  }
  function receive(packet: Reply) {
    if (packet.kind !== 'simulation') return
    if (packet.seq === 0) return disconnect()
    pending.get(packet.seq)?.(packet.result)
  }
  if (ipc) {
    unsubscribe = ipc.listen(receive)
    document.body.dataset.online = String(ipc.remote)
  } else {
    // A static web export can still run without a local server.
    const status = await fetch('/healthz', { signal: AbortSignal.timeout(2000) })
      .then((r) => (r.ok ? r.json() : null))
      .catch(() => null)
    if (status?.compute !== 'wasm') return null
    document.body.dataset.online = String(status.online)
    const url = new URL(protocol.bridgePath, location.href)
    url.protocol = location.protocol === 'https:' ? 'wss:' : 'ws:'
    socket = new WebSocket(url)
    socket.onmessage = (e) => receive(JSON.parse(e.data))
    socket.onclose = disconnect
    await new Promise<void>((resolve, reject) => {
      const timer = setTimeout(() => {
        disconnect()
        reject(Error('连接服务器超时'))
      }, 5000)
      socket!.onopen = () => {
        clearTimeout(timer)
        resolve()
      }
      socket!.onerror = () => {
        clearTimeout(timer)
        reject(Error('连接游戏服务失败'))
      }
    })
  }
  function request(command: Command): Promise<Result> {
    if (closed) return Promise.resolve({ ok: false, reason: 'offline' })
    const packet: SessionPacket = { kind: 'simulation', seq: ++seq, command }
    return new Promise((resolve) => {
      const timer = setTimeout(() => done({ ok: false, reason: 'timeout' }), 5000)
      function done(result: Result) {
        clearTimeout(timer)
        pending.delete(packet.seq)
        resolve(result)
      }
      pending.set(packet.seq, done)
      try {
        if (ipc) ipc.write(packet)
        else if (socket?.readyState === WebSocket.OPEN) socket.send(JSON.stringify(packet))
        else disconnect()
      } catch {
        disconnect()
      }
    })
  }
  const reply = await request({ action: 'enter', game, identity: identity(), version: sessionVersion })
  if (!reply.ok) {
    disconnect()
    throw Error('游戏模拟服务启动失败 ' + reply.reason)
  }
  document.body.dataset.simulation = ipc && !ipc.remote ? 'embedded' : 'server'
  const position = ({ x, y, z }: Position) => ({ x, y, z })
  return {
    update(p: Position) {
      if (closed || waiting || performance.now() - last < 100) return
      last = performance.now()
      waiting = true
      request({ action: 'move', position: position(p) }).finally(() => {
        waiting = false
      })
    },
    defense(command: Extract<Command, { action: 'defense' }>) {
      return request(command)
    },
    async gather(id: string, p: Position) {
      const here = position(p)
      const result = await request({ action: 'move', position: here })
      return result.ok ? request({ action: 'gather', position: here, id }) : result
    },
    close() {
      if (!closed) void request({ action: 'leave' })
      disconnect()
      delete document.body.dataset.simulation
    },
  }
}
