import protocol from '@niumaverse/shared/network/protocol.cjs'

export function connect(hello, receive) {
  let closed = false,
    unsubscribe,
    ws
  function stop() {
    if (closed) return
    closed = true
    if (ws) ws.close()
    else {
      unsubscribe?.()
      window.roomLink.write({ kind: 'close' })
    }
  }
  function incoming(event) {
    if (closed) return
    if (event.kind === 'end') stop()
    receive(event)
  }
  if (window.roomLink) {
    unsubscribe = window.roomLink.listen(incoming)
    window.roomLink.write(hello)
  } else {
    const address = new URL(protocol.bridgePath, location.href)
    address.protocol = location.protocol === 'https:' ? 'wss:' : 'ws:'
    ws = new WebSocket(address)
    ws.onopen = () => ws.send(JSON.stringify(hello))
    ws.onmessage = (e) => {
      try {
        incoming(JSON.parse(e.data))
      } catch {
        incoming({ kind: 'end', reason: '房间消息无法读取' })
      }
    }
    ws.onclose = () =>
      incoming({ kind: 'end', reason: '联机服务未连接。请用配套网页启动器或桌面版打开游戏。' })
  }
  return {
    stop,
    send(msg) {
      if (closed) return
      if (!ws) window.roomLink.write(msg)
      else if (ws.readyState === 1 && ws.bufferedAmount < protocol.maxBuffered) ws.send(JSON.stringify(msg))
    },
  }
}
