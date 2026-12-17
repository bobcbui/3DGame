import { useState, useSyncExternalStore } from 'react'
type Choice = { id: string; name: string; note: string; disabled: boolean; act: () => void }
type Local = {
  disabled: boolean
  name: string
  position: string
  move: boolean
  plaque?: string
  act: (action: string, value?: string) => void
}
export type House = {
  subscribe: (cb: () => void) => () => void
  version: () => number
  read: () => Layout
}
type Layout = {
  guest: boolean
  note: string
  finish: (() => void) | null
  count: number
  limit: number
  furnishings: Choice[]
  parts: Choice[]
  local: Local[]
  undo: (() => void) | null
}
export type Shop = {
  bag: Record<string, number>
  buy: Record<string, number>
  sell: Record<string, number>
  trade: (id: string, buying: boolean) => string
  taste: () => void
}
function ObjectRow({ row, close }: { row: Local; close: () => void }) {
  const [text, set] = useState(row.plaque ?? '')
  function act(action: string) {
    close()
    row.act(action, text)
  }
  return (
    <div className="local-row">
      <div>
        <b>{row.name}</b>
        <small>{row.position}</small>
      </div>
      {!row.disabled && row.plaque !== undefined && (
        <>
          <input
            maxLength={24}
            value={text}
            aria-label="展品铭牌"
            placeholder="展品铭牌"
            onChange={(e) => set(e.target.value)}
          />
          <button onClick={() => act('rename')}>题字</button>
        </>
      )}
      {!row.disabled && row.move && <button onClick={() => act('move')}>移动</button>}
      {!row.disabled && <button onClick={() => act('remove')}>{row.move ? '收回' : '拆除'}</button>}
    </div>
  )
}
export function Home({ data: source, close }: { data: House; close: () => void }) {
  useSyncExternalStore(source.subscribe, source.version)
  const data = source.read()
  const [tab, select] = useState(0)
  return (
    <article id="home" role="dialog" aria-label="家园布置">
      <header>
        <strong>家园布置</strong>
        <small>
          已放置　{data.count} / {data.limit}
        </small>
        <button onClick={close}>返回游戏</button>
      </header>
      {data.note && <p role="status">{data.note}</p>}
      <nav>
        {['摆件', '房屋与农场', '附近物品'].map((label, i) => (
          <button key={i} className={tab === i ? 'on' : ''} onClick={() => select(i)}>
            {label}
          </button>
        ))}
      </nav>
      <p>
        {
          [
            '选择摆件后在场景中走动定位。青绿色表示可放置，红色表示位置受限。',
            data.guest
              ? '房屋和农场由房主管理。'
              : '用旅行背包里的木板拼建。先铺地板，再对准地板装墙、门窗或屋顶。菜畦和鸡舍可独立放置。',
            data.guest
              ? '可在本层移动家具或为展品题字。结束试摆后，移除的摆件将退还原主。'
              : '靠近后可以管理本层物品。拆除构件会归还木板，收回摆件会放回背包。',
          ][tab]
        }
      </p>
      {tab === 2 ? (
        <div className="locals">
          {data.local.length ? (
            data.local.map((r, i) => <ObjectRow row={r} key={i} close={close} />)
          ) : (
            <p>附近没有已放置的物品</p>
          )}
        </div>
      ) : (
        <div className="blueprints">
          {(tab === 0 ? data.furnishings : data.parts).map((o) => (
            <button
              key={o.id}
              data-piece-id={o.id}
              disabled={o.disabled}
              onClick={() => {
                close()
                o.act()
              }}
            >
              <b>{o.name}</b>
              <small>{o.note}</small>
            </button>
          ))}
        </div>
      )}
      <footer>
        <span>Q / R 旋转　F 放置　Esc 取消</span>
        {data.finish && (
          <button
            onClick={() => {
              close()
              data.finish?.()
            }}
          >
            结束试摆
          </button>
        )}
        <button
          disabled={!data.undo}
          onClick={() => {
            close()
            data.undo?.()
          }}
        >
          撤销布置
        </button>
      </footer>
    </article>
  )
}
export function Market({ shop, close }: { shop: Shop; close: () => void }) {
  const [buying, buy] = useState(true)
  const [notice, report] = useState('')
  const [, render] = useState(0)
  const coins = shop.bag.港币 ?? 0
  return (
    <article id="market" role="dialog" aria-label="水果店">
      <header>
        <strong>苏荷 · 水果店</strong>
        <small>港币　{coins}</small>
        <button onClick={close}>返回游戏</button>
      </header>
      <nav>
        {['购买', '出售'].map((label, i) => (
          <button
            key={label}
            className={buying === (i === 0) ? 'on' : ''}
            onClick={() => {
              buy(i === 0)
              report('')
            }}
          >
            {label}
          </button>
        ))}
      </nav>
      <p>菜畦播种后可收获小麦，鸡舍内的母鸡吃下小麦后会产蛋。</p>
      <div className="blueprints">
        {Object.entries(buying ? shop.buy : shop.sell).map(([key, n]) => (
          <button
            key={key}
            disabled={buying ? coins < n : !shop.bag[key]}
            onClick={() => {
              report(shop.trade(key, buying) || (buying ? '已购买' : '已出售') + key + ' ×1')
              render((i) => i + 1)
            }}
          >
            <b>
              {key}　{n} 港币
            </b>
            <small>持有　{shop.bag[key] ?? 0}</small>
          </button>
        ))}
      </div>
      <footer>
        <span role="status">{notice || '可以出售木材或农产品换取港币'}</span>
        <button
          onClick={() => {
            close()
            shop.taste()
          }}
        >
          试吃苹果
        </button>
      </footer>
    </article>
  )
}
