import { useEffect, useRef, useState } from 'react'
type Status = {
  status: 'solo' | 'connecting' | 'host' | 'guest'
  info: string
  links: string[]
  report?: { name: string; players: { name: string; hits: number; runes: number }[] }
  members: { name: string; id: number; seat: string; me: boolean; build?: boolean }[]
}
export type RoomData = {
  online: boolean
  game: string
  limit: number
  snapshot: () => Status
  subscribe: (fn: () => void) => () => void
  start: (address?: string) => void
  leave: () => void
  authorize: (id: number, allowed: boolean) => void
}
export default function Room({ room, close }: { room: RoomData; close: () => void }) {
  const [view, update] = useState(() => room.snapshot())
  const [address, setAddress] = useState(''),
    [choice, select] = useState(0),
    [copied, copy] = useState('')
  const box = useRef<HTMLInputElement>(null)
  useEffect(() => {
    const sync = () => update(room.snapshot())
    sync()
    return room.subscribe(sync)
  }, [room])
  const { status, links, info, members } = view
  const host = status === 'host',
    alone = status === 'solo'
  const link = links[choice] ?? links[0]
  async function share() {
    box.current?.select()
    try {
      await navigator.clipboard.writeText(link)
      copy('已复制地址')
    } catch {
      copy('地址已选中，请按 Ctrl + C 复制')
    }
  }
  return (
    <article id="room" role="dialog" aria-modal="true" aria-label={room.online ? '在线同游' : '局域网同游'}>
      <small>
        {room.game}　 /　{room.online ? '服务器' : '局域网'}
      </small>
      <header>
        <h2>{room.online ? '在线同游' : '局域网同游'}</h2>
        <b>
          {members.length} / {room.limit} 人
        </b>
      </header>
      <p role="status">
        {status === 'connecting'
          ? '正在连接房间…'
          : info ||
            (room.online
              ? '创建房间，或粘贴同一服务器上的邀请口令。'
              : '在同一局域网创建房间，或粘贴好友分享的完整邀请地址。')}
      </p>
      {host && links.length > 1 && (
        <select
          aria-label="分享网络"
          value={choice}
          onChange={(e) => {
            select(+e.target.value)
            copy('')
          }}
        >
          {links.map((l, i) => (
            <option key={l} value={i}>
              {l.startsWith('127.') ? '仅此电脑' : '局域网'}　{l.split('#')[0]}
            </option>
          ))}
        </select>
      )}
      {status !== 'guest' && (
        <div className="invite">
          <input
            aria-label="房间地址"
            placeholder={room.online ? 'room#邀请口令' : 'IP 地址:端口#房间码'}
            spellCheck={false}
            ref={box}
            value={host ? link : address}
            readOnly={!alone}
            onChange={(e) => setAddress(e.target.value.trim())}
            onKeyDown={(e) => {
              if (alone && address && e.key === 'Enter') room.start(address)
            }}
          />
          {host && <button onClick={share}>复制地址</button>}
          {alone && (
            <button disabled={!address} onClick={() => room.start(address)}>
              加入房间
            </button>
          )}
        </div>
      )}
      {host && (
        <small>
          {copied ||
            (room.online
              ? '将口令分享给好友，离开后口令失效'
              : link.startsWith('127.')
                ? '此地址仅限本机测试'
                : '将完整地址分享给同网好友，离开后房间码失效')}
        </small>
      )}
      <ul>
        {members.map((m) => (
          <li key={m.id}>
            <span>
              {m.name}
              {m.me ? '（我）' : ''}
            </span>
            <b>
              {m.seat || '步行'}　{m.id === 1 ? '房主' : m.build ? '共建中' : '队友'}
            </b>
            {host && m.id !== 1 && room.limit === 6 && (
              <button onClick={() => room.authorize(m.id, !m.build)}>
                {m.build ? '撤销共建' : '允许共建'}
              </button>
            )}
          </li>
        ))}
      </ul>
      {view.report && (
        <p>
          最近击败 · {view.report.name}
          <br />
          {view.report.players.map((p) => p.name + '　命中 ' + p.hits + '　符石 ' + p.runes).join(' ／ ')}
        </p>
      )}
      <p>
        {room.limit === 4
          ? '按 F 上车，同一载具可坐两人。驾驶位控制方向，停稳后可下车。'
          : '按 J 参加钟声接力或挑战房主的公开路线。队员能看到房主的布置、铭牌、水族缸和书房照片。获授权后按 F9 共建，摆件用自己的库存，移除后归还原主。野外狩猎时，命中或激活符石的队员各得一份奖励。'}
      </p>
      <footer>
        {alone ? (
          <button
            className="primary"
            onClick={() => {
              select(0)
              copy('')
              room.start()
            }}
          >
            创建房间
          </button>
        ) : (
          <button onClick={() => room.leave()}>{status === 'connecting' ? '取消连接' : '离开房间'}</button>
        )}
        <button onClick={close}>返回游戏</button>
      </footer>
    </article>
  )
}
