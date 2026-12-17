const { utilityProcess } = require('electron')
const { join } = require('node:path')
const { limit } = require('@niumaverse/shared/network/protocol.cjs')

// Only the sandbox bridge runs in the renderer. The child owns sockets, workers and persistence.
function backend(app, win) {
  const entry = join(__dirname, app.isPackaged ? 'server' : '../../../build/server', 'embedded.cjs')
  const database = join(app.getPath('userData'), 'single-player.sqlite')
  let generation = 0,
    child,
    ready = false,
    pending = [],
    closing = false
  function send(msg) {
    if (!win.isDestroyed())
      win.webContents.send(msg.kind === 'simulation' ? 'game:event' : 'room:event', msg)
  }
  function start() {
    child = utilityProcess.fork(entry, [database], { serviceName: 'Niumaverse game server' })
    child.on('message', (event) => {
      if (event.type === 'ready') {
        ready = true
        for (const packet of pending) child.postMessage(packet)
        pending = []
      } else if (event.type === 'packet' && event.generation === generation) send(event.msg)
    })
    child.on('exit', (code) => {
      child = null
      ready = false
      pending = []
      if (closing) return
      console.error('Backend exited', code)
      send({ kind: 'end', reason: '游戏服务已断开' })
      send({ kind: 'simulation', seq: 0, result: { ok: false, reason: 'stopped' } })
    })
  }
  const remote = process.env.NIUMA_SERVER
    ? require('./remote.cjs').remoteServer(process.env.NIUMA_SERVER, send)
    : null
  if (!remote) start()
  function disconnect() {
    if (remote) return remote.disconnect()
    generation++
    pending = []
    if (ready) child.postMessage({ type: 'close' })
  }
  function write(event, msg) {
    if (
      win.isDestroyed() ||
      event.sender !== win.webContents ||
      event.senderFrame !== win.webContents.mainFrame ||
      !event.senderFrame.url.startsWith('niumaverse://game/') ||
      !msg ||
      !['host', 'join', 'close', 'pose', 'state', 'request', 'outfit', 'simulation'].includes(msg.kind)
    )
      return
    try {
      if (Buffer.byteLength(JSON.stringify(msg)) > limit) return
    } catch {
      return
    }
    if (remote) return remote.write(msg)
    if (!child && !closing) start()
    const packet = { type: 'packet', generation, msg }
    if (ready) child.postMessage(packet)
    else if (pending.length < 32) pending.push(packet)
  }
  function close() {
    closing = true
    disconnect()
    if (!child) return
    const proc = child
    proc.postMessage({ type: 'stop' })
    const timer = setTimeout(() => proc.kill(), 3000)
    proc.once('exit', () => clearTimeout(timer))
  }
  return { write, disconnect, close }
}
module.exports = { backend }
