const { WebSocketServer } = require('ws')
const { deliver, read } = require('./transport/endpoint.cjs')
const { bridgePath, limit } = require('@niumaverse/shared/network/protocol.cjs')

// Web builds use a same-origin loopback gateway. Only explicit hosting opens
// a LAN listener; no asset server or local save files are exposed to guests.
function attachWeb(server, backend, allowedOrigin) {
  const bridge = new WebSocketServer({
    server,
    path: bridgePath,
    maxPayload: limit,
    perMessageDeflate: false,
    verifyClient: ({ req, origin }) =>
      allowedOrigin
        ? origin === allowedOrigin
        : req.socket.remoteAddress === '127.0.0.1' &&
          ['127.0.0.1', 'localhost'].some(
            (host) =>
              origin === 'http://' + host + ':' + server.address().port &&
              req.headers.host === host + ':' + server.address().port
          ),
  })
  bridge.on('connection', (sock) => {
    const link = backend.connect((event) => deliver(sock, event))
    let since = Date.now(),
      messages = 0
    sock.on('message', (raw, binary) => {
      if (Date.now() - since >= 1000) {
        since = Date.now()
        messages = 0
      }
      if (binary || ++messages > 150) return sock.terminate()
      link.write(read(raw))
    })
    sock.on('close', () => link.close())
    sock.on('error', () => link.close())
  })
  return bridge
}
module.exports = { attachWeb }
