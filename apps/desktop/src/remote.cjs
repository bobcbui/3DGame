const { WebSocket } = require('ws')
const { limit, bridgePath, maxBuffered } = require('@niumaverse/shared/network/protocol.cjs')

// Operator configuration only. No URL or origin comes from the renderer.
function remoteServer(origin, send) {
  const url = new URL(origin)
  if (
    url.origin !== origin ||
    (url.protocol !== 'https:' &&
      !['http://localhost', 'http://127.0.0.1'].includes(url.protocol + '//' + url.hostname))
  )
    throw Error('Invalid NIUMA_SERVER origin')
  url.protocol = url.protocol === 'https:' ? 'wss:' : 'ws:'
  url.pathname = bridgePath
  let socket
  function disconnect() {
    const previous = socket
    socket = undefined
    previous?.terminate()
  }
  function write(msg) {
    if (!socket) {
      const link = (socket = new WebSocket(url, {
        origin,
        handshakeTimeout: 5000,
        maxPayload: limit,
        perMessageDeflate: false,
      }))
      link.on('message', (raw) => {
        if (socket !== link) return
        try {
          send(JSON.parse(raw.toString()))
        } catch {
          link.terminate()
        }
      })
      link.on('close', () => {
        if (socket !== link) return
        socket = undefined
        send({ kind: 'end', reason: '在线服务已断开' })
        send({ kind: 'simulation', seq: 0, result: { ok: false, reason: 'offline' } })
      })
      link.on('error', () => link.terminate())
    }
    const link = socket
    const post = () => {
      if (link === socket && link.readyState === WebSocket.OPEN && link.bufferedAmount < maxBuffered)
        link.send(JSON.stringify(msg))
    }
    if (link.readyState === WebSocket.CONNECTING) link.once('open', post)
    else post()
  }
  return { write, disconnect }
}
module.exports = { remoteServer }
