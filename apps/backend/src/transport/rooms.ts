import { endpoint } from './endpoint.cjs'
import { randomBytes } from 'node:crypto'

// A dedicated service owns the invitation table. The only dial targets are
// ephemeral loopback listeners created by this process, never a browser-supplied IP.
export function roomDirectory(online: boolean) {
  const invites = new Map<string, string>()
  return function connect(send: (event: unknown) => void) {
    if (!online) return endpoint(send)
    let invitation: string | undefined
    const retire = () => {
      if (invitation) invites.delete(invitation)
    }
    const room = endpoint(
      (event: any) => {
        if (event.kind === 'welcome' && event.peer === 1) {
          invitation = 'room#' + randomBytes(16).toString('hex')
          invites.set(invitation, event.links[0])
          send({ ...event, links: [invitation] })
        } else {
          if (event.kind === 'end') retire()
          send(event)
        }
      },
      { local: true, port: 0 }
    )
    return {
      write(msg: any) {
        if (msg.kind === 'join') {
          const address = invites.get(msg.address)
          if (!address) {
            send({ kind: 'end', reason: '在线房间不存在或邀请已失效' })
            return
          }
          room.write({ ...msg, address })
        } else room.write(msg)
      },
      close() {
        retire()
        room.close()
      },
    }
  }
}
