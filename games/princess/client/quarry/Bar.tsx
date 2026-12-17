import { createRoot } from 'react-dom/client'
import { useState } from 'react'
import { options } from '../../shared/quarry/items.mjs'

type Stock = Record<string, number>
const labels: Record<string, string> = options
export type Bar = { slots: string[]; active: number; assign: (i: number, id: string) => string }
export function Slots({ bar, items }: { bar: Bar; items: Stock }) {
  const [current, select] = useState(bar.active)
  const [slots, change] = useState(bar.slots)
  const [note, notify] = useState('')
  function assign(id: string) {
    const error = bar.assign(current, id)
    if (!error) change(slots.map((v, i) => (i === current ? id : v)))
    notify(error || '已将' + labels[id] + '放到第 ' + (current + 1) + ' 格')
  }
  return (
    <section id="assign">
      <p>选择一个格子，再从下方指定物品。按 F8 进入采建模式，用数字键或滚轮切换。</p>
      <div className="tool-slots">
        {slots.map((id, i) => (
          <button key={i} aria-pressed={i === current} onClick={() => select(i)}>
            <small>{i + 1}</small>
            {labels[id]}
          </button>
        ))}
      </div>
      <p role="status">
        {note || '徒手可以挖泥土，岩层和矿物需要木镐。右键可以放置建材、种树或食用食物。'}
      </p>
      <div className="tool-choices">
        {Object.entries(labels)
          .filter(([id, name]) => !id || items[name] || slots.includes(id))
          .map(([id, name]) => (
            <button key={id} disabled={!!id && !items[name]} data-material={id} onClick={() => assign(id)}>
              {name} <small>{id ? '× ' + (items[name] || 0) : '清空'}</small>
            </button>
          ))}
      </div>
    </section>
  )
}
export function mountBar(hud: HTMLElement) {
  const host = document.createElement('div')
  host.id = 'gather'
  host.hidden = true
  hud.appendChild(host)
  const root = createRoot(host)
  let last = ''
  return {
    draw(active: boolean, bar: Bar, items: Stock) {
      host.hidden = !active
      if (!active) return
      const names = bar.slots.map((id) => labels[id])
      const key = bar.active + '|' + names.map((n) => n + ':' + items[n]).join(',')
      if (key === last) return
      last = key
      root.render(
        <>
          <div className="gather-keys">
            左键　采集　　右键　放置 / 使用　　F　拾取　　I　配置　　T　脱困　　F8　退出
          </div>
          <div className="tool-slots" aria-label="采建快捷栏">
            {names.map((name, i) => (
              <div key={i} data-selected={i === bar.active} data-empty={!!bar.slots[i] && !items[name]}>
                <small>{i + 1}</small>
                <b>{name}</b>
                <span>{bar.slots[i] ? '× ' + (items[name] || 0) : '∞'}</span>
              </div>
            ))}
          </div>
        </>
      )
    },
    dispose() {
      root.unmount()
      host.remove()
    },
  }
}
