import { useState } from 'react'
import { choose, selected } from '@niumaverse/character/record.js'
import { tile, type Character, type Studio } from '@niumaverse/character/studio.ts'

export type EquipmentData = {
  db: Studio
  character: Character
  owned: string[]
  equip: (look: Character) => Promise<boolean>
}
const tabs = { outfits: '套装', hat: '帽子', glasses: '眼镜', backpack: '背饰' }
type Slot = keyof typeof tabs
export default function Equipment({ data, close }: { data: EquipmentData; close: () => void }) {
  const { db, character, owned } = data
  const [slot, select] = useState<Slot>('outfits')
  const [look, set] = useState(character)
  const [busy, wait] = useState(false)
  const [message, report] = useState('')
  const cfg = db[look.gender]
  const index = selected(cfg, look, 'outfits')
  async function wear(value: number | string, label: string) {
    const next = structuredClone(look)
    if (slot === 'outfits') choose(cfg, next, slot, value)
    else if (typeof value === 'string') {
      if (value) next.wardrobe[slot] = value
      else delete next.wardrobe[slot]
    }
    wait(true)
    try {
      if (await data.equip(next)) {
        set(next)
        report(value === '' ? '已卸下' + tabs[slot] : '已装备　' + label)
      }
    } catch {
      report('更换失败，保留原来的装备')
    } finally {
      wait(false)
    }
  }
  return (
    <article id="estate-equipment" role="dialog" aria-label="装备">
      <header>
        <strong>装备</strong>
        <small>{look.name}</small>
        <button disabled={busy} onClick={close}>
          返回游戏
        </button>
      </header>
      <div className="dress-layout">
        <nav>
          {(Object.keys(tabs) as Slot[]).map((k) => (
            <button key={k} className={slot === k ? 'on' : ''} onClick={() => select(k)}>
              <b>{tabs[k]}</b>
              <span>
                {k === 'outfits'
                  ? (cfg.outfits[index]?.[0] ?? '当前搭配')
                  : (cfg.extras[k].find(([id]) => id === look.wardrobe[k])?.[1] ?? '未佩戴')}
              </span>
            </button>
          ))}
        </nav>
        <div className="dress-options">
          {slot === 'outfits' ? (
            cfg.outfits.map(([label], i) => (
              <button key={i} disabled={busy} aria-pressed={i === index} onClick={() => wear(i, label)}>
                <i style={tile(db, look.gender, 'outfits', i)} />
                {label}
              </button>
            ))
          ) : (
            <>
              <button disabled={busy} aria-pressed={!look.wardrobe[slot]} onClick={() => wear('', '')}>
                <i>―</i>不佩戴
              </button>
              {cfg.extras[slot]
                .filter(([id]) => owned.includes(id) || look.wardrobe[slot] === id)
                .map(([id, label, img]) => (
                  <button
                    key={id}
                    disabled={busy}
                    aria-pressed={look.wardrobe[slot] === id}
                    onClick={() => wear(id, label)}
                  >
                    <i style={{ backgroundImage: 'url(./data/textures/characters/' + img + ')' }} />
                    {label}
                  </button>
                ))}
            </>
          )}
        </div>
      </div>
      <footer role="status">
        {busy ? '正在更换…' : message || '选择套装或已解锁的配饰，穿戴后自动保存到大厅。'}
      </footer>
    </article>
  )
}
