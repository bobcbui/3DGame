// The same local endpoint serves the sandboxed desktop and the web launcher.
// The host owns membership. Never accept a peer number supplied by a guest.
const { WebSocket, WebSocketServer } = require('ws')
const { networkInterfaces } = require('node:os')
const { randomBytes } = require('node:crypto')
const { isIPv4 } = require('node:net')
const { rooms: games } = require('@niumaverse/games/server.ts')
const version = 4
const { limit, maxBuffered } = require('@niumaverse/shared/network/protocol.cjs')
const privateIP = (ip) =>
  isIPv4(ip) && /^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|169\.254\.)/.test(ip)
function parseAddress(text) {
  const m =
    typeof text === 'string' && /^(\d{1,3}(?:\.\d{1,3}){3}):(\d{1,5})#([\da-f]{16})$/i.exec(text.trim())
  if (!m || !privateIP(m[1]) || +m[2] < 1 || +m[2] > 65535) return
  return { ip: m[1], port: +m[2], code: m[3].toLowerCase() }
}
function addresses() {
  return Object.values(networkInterfaces())
    .flat()
    .filter((n) => !n.internal && privateIP(n.address))
    .map((n) => n.address)
}
function profile(value) {
  if (!value || !['male', 'female'].includes(value.gender) || JSON.stringify(value).length > 8192) return
  return value
}
function read(data) {
  if (data.length > limit) return
  try {
    return JSON.parse(data.toString())
  } catch {}
}
function deliver(socket, event) {
  if (socket.readyState === WebSocket.OPEN && socket.bufferedAmount < maxBuffered)
    socket.send(JSON.stringify(event))
}
/** @param {(event: any) => void} emit
 * @param {{local?: boolean,port?: number}} options */
function endpoint(emit, { local = process.env.NIUMA_LOOPBACK === '1', port } = {}) {
  let server,
    client,
    timeout,
    heartbeat,
    game,
    ended = false,
    serial = 1
  const members = new Map()
  // Resume credentials never enter the roster and expire with this room.
  const tickets = new Map()
  function close(reason) {
    if (ended) return
    ended = true
    clearTimeout(timeout)
    clearInterval(heartbeat)
    client?.terminate()
    if (server) {
      for (const sock of server.clients) sock.terminate()
      server.close()
    }
    members.clear()
    if (reason) emit({ kind: 'end', reason })
  }
  function opened() {
    if (heartbeat) return
    clearTimeout(timeout)
    heartbeat = setInterval(() => {
      for (const sock of server?.clients ?? [client]) {
        if (sock.readyState !== WebSocket.OPEN) continue
        if (sock.stale) sock.terminate()
        else {
          sock.stale = true
          sock.ping()
        }
      }
    }, 5000)
    heartbeat.unref()
  }
  function broadcast(data, except) {
    for (const [id, m] of members) if (id !== except && m.socket) deliver(m.socket, data)
  }
  function outfit(peer, wardrobe) {
    const member = members.get(peer)
    if (
      game !== 'princess' ||
      !member ||
      !wardrobe ||
      typeof wardrobe !== 'object' ||
      JSON.stringify(wardrobe).length > 512
    )
      return
    member.look = { ...member.look, wardrobe }
    const event = { kind: 'outfit', peer, wardrobe }
    broadcast(event, peer)
    if (peer !== 1) emit(event)
  }
  function connect(sock, code) {
    if (server.clients.size > games[game].capacity + 4) return sock.terminate()
    let peer = 0,
      window = Date.now(),
      messages = 0
    const pending = setTimeout(() => sock.terminate(), 12000)
    sock.on('pong', () => {
      sock.stale = false
    })
    sock.on('error', () => sock.terminate())
    sock.on('close', () => {
      clearTimeout(pending)
      if (!peer || ended) return
      members.delete(peer)
      const leave = { kind: 'drop', peer }
      broadcast(leave)
      emit(leave)
    })
    sock.on('message', (raw, binary) => {
      if (Date.now() - window > 1000) {
        window = Date.now()
        messages = 0
      }
      const msg = read(raw)
      if (binary || ++messages > 100 || !msg || ended) return sock.terminate()
      if (!peer) {
        if (
          msg.kind !== 'hello' ||
          msg.version !== version ||
          msg.game !== game ||
          msg.code !== code ||
          !profile(msg.look)
        )
          return sock.close(4001, 'invalid')
        if (members.size >= games[game].capacity) return sock.close(4002, 'full')
        clearTimeout(pending)
        const prior = typeof msg.ticket === 'string' && tickets.get(msg.ticket)
        const returning = prior && !members.has(prior)
        peer = returning ? prior : ++serial
        const ticket = returning ? msg.ticket : randomBytes(16).toString('hex')
        tickets.set(ticket, peer)
        if (tickets.size > 128) tickets.delete(tickets.keys().next().value)
        const add = { kind: 'add', peer, look: msg.look }
        broadcast(add)
        members.set(peer, { socket: sock, look: msg.look })
        deliver(sock, {
          kind: 'welcome',
          peer,
          ticket,
          roster: [...members].map(([id, m]) => [id, m.look]),
        })
        emit(add)
        return
      }
      if (msg.kind === 'outfit') return outfit(peer, msg.wardrobe)
      if (msg.kind === 'pose' && raw.length < 512) {
        const frame = { kind: 'pose', peer, value: msg.value }
        emit(frame)
        broadcast(frame, peer)
      } else if (msg.kind === 'request' && raw.length < 1024) {
        emit({ kind: 'request', peer, value: msg.value })
      }
    })
  }
  function open(msg) {
    if (ended || server || client || !Object.hasOwn(games, msg.game) || !profile(msg.look))
      return close('房间信息不完整')
    game = msg.game
    timeout = setTimeout(() => close('连接超时，请核对房间地址'), 12000)
    if (msg.kind === 'host') {
      const code = randomBytes(8).toString('hex')
      server = new WebSocketServer({
        host: local ? '127.0.0.1' : '0.0.0.0',
        port: port ?? games[game].port,
        path: '/room',
        maxPayload: limit,
        perMessageDeflate: false,
        verifyClient: ({ req }) => privateIP(req.socket.remoteAddress) && !req.headers.origin,
      })
      server.on('error', () => close('房间无法启动，端口可能已被占用'))
      server.on('connection', (sock) => connect(sock, code))
      server.on('listening', () => {
        if (ended) return
        opened()
        members.set(1, { look: msg.look })
        const ips = local ? [] : addresses()
        const links = [...ips, '127.0.0.1'].map((ip) => ip + ':' + server.address().port + '#' + code)
        emit({ kind: 'welcome', peer: 1, roster: [[1, msg.look]], links })
      })
    } else {
      const address = parseAddress(msg.address)
      if (!address) return close('请输入完整的局域网邀请地址，包含端口和房间码')
      client = new WebSocket('ws://' + address.ip + ':' + address.port + '/room', {
        handshakeTimeout: 12000,
        maxPayload: limit,
        perMessageDeflate: false,
      })
      client.on('open', () =>
        deliver(client, {
          kind: 'hello',
          game,
          version,
          code: address.code,
          look: msg.look,
          ticket: msg.ticket,
        })
      )
      client.on('pong', () => {
        client.stale = false
      })
      client.on('message', (raw) => {
        const action = read(raw)
        if (!action || !['welcome', 'add', 'drop', 'pose', 'state', 'outfit'].includes(action.kind))
          return close('房间数据无效')
        if (action.kind === 'welcome') {
          if (
            heartbeat ||
            !Number.isInteger(action.peer) ||
            action.peer < 2 ||
            !Array.isArray(action.roster) ||
            action.roster.length > games[game].capacity
          )
            return close('房间成员无效')
          opened()
        }
        emit(action)
      })
      client.on('close', (status) =>
        close(status === 4002 ? '房间已满' : status === 4001 ? '游戏或房间码不匹配' : '与房主的连接已断开')
      )
      client.on('error', () => close('连接失败，请核对房间地址和网络'))
    }
  }
  function write(msg) {
    if (ended || !msg) return
    if (msg.kind === 'close') return close()
    if (['host', 'join'].includes(msg.kind)) return open(msg)
    if (!heartbeat) return
    if (server && msg.kind === 'outfit') return outfit(1, msg.wardrobe)
    if (client && ['pose', 'request', 'outfit'].includes(msg.kind)) deliver(client, msg)
    if (server && msg.kind === 'state' && msg.to !== undefined) {
      const sock = members.get(msg.to)?.socket
      if (sock) deliver(sock, { kind: 'state', peer: 1, value: msg.value })
      return
    }
    if (server && ['pose', 'state'].includes(msg.kind))
      broadcast({ kind: msg.kind, peer: 1, value: msg.value })
  }
  return { write, close }
}

module.exports = { endpoint, parseAddress, deliver, read }
