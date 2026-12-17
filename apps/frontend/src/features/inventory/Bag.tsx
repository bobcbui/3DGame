import { useState } from 'react'
import { sources, finishes } from '@niumaverse/games/princess/shared/legacy.mjs'
import { catalog } from '@niumaverse/games/registry.ts'
import type { Studio, Sex } from '@niumaverse/character/studio.ts'
import type { Profile } from '../profile/profile.ts'

const labels: Record<string, string> = {
  hat: '帽子',
  glasses: '眼镜',
  backpack: '背饰',
  top: '上衣',
  pants: '裤子',
  shoes: '鞋子',
}
export function Bag({
  profile,
  cfg,
  tryOn,
}: {
  profile: Profile
  cfg: Studio[Sex]
  tryOn: (id: string) => void
}) {
  const [tab, select] = useState('装扮')
  const [selected, pick] = useState('')
  const all = Object.entries(cfg.extras).flatMap(([slot, entries]) =>
    entries.map(([id, title, icon]) => ({ id, title, icon, slot }))
  )
  for (const [id, [slot, title, icon]] of Object.entries(cfg.pieces)) all.push({ id, slot, title, icon })
  const entries = all.filter((item) => profile.owned.includes(item.id) === (tab === '装扮'))
  const piece = entries.find((item) => item.id === selected) ?? entries[0]
  const paint = Object.entries(finishes).filter(([id]) => profile.owned.includes(id))
  const bag = Object.entries(profile.bag ?? {}).filter(([, n]) => n > 0)
  const look = piece && cfg.outfits.find(([, data]) => data[piece.slot as keyof typeof data] === piece.id)
  return (
    <section className="bag">
      <div className="tools">
        {['装扮', '待收集', '物资', '探索记录'].map((label) => (
          <button key={label} className={tab === label ? 'on' : ''} onClick={() => select(label)}>
            {label}
          </button>
        ))}
      </div>
      {tab === '物资' ? (
        <>
          <h3>旅行背包　/　{bag.length} 种</h3>
          <div className="inventory">
            {bag.map(([name, n]) => (
              <div key={name}>
                {name}　× {n}
              </div>
            ))}
          </div>
          {!!paint.length && (
            <>
              <h3>庄园涂装</h3>
              <div className="inventory">
                {paint.map(([id, title]) => (
                  <div key={id}>{title}</div>
                ))}
              </div>
            </>
          )}
          {!bag.length && <p>探索游戏获得的物品会存放在这里。</p>}
        </>
      ) : tab === '探索记录' ? (
        <>
          <h3>探索经验　/　{profile.xp}</h3>
          {catalog.map(({ id, name }) => (
            <p key={id}>
              {name}　　{Number(profile[id] || 0)} 经验
            </p>
          ))}
          <p>汐港废墟　　已守住 {profile.games?.shooter?.best ?? 0} 波</p>
          <p>钢铁峡谷　　{profile.games?.tanks?.wins ?? 0} 胜</p>
        </>
      ) : piece ? (
        <>
          <div className="detail">
            <div>
              <h3>
                {piece.title}　·　{labels[piece.slot]}
              </h3>
              <small>{sources[piece.id as keyof typeof sources] ?? '初始装扮'}</small>
            </div>
            {tab === '装扮' && (
              <button className="primary" id="try-on" onClick={() => tryOn(piece.id)}>
                {look ? '试穿「' + look[0] + '」' : '试穿'}
              </button>
            )}
          </div>
          <div className="options">
            {entries.map(({ id, title, icon }) => (
              <button
                key={id}
                data-piece={id}
                className={id === piece.id ? 'pick' : ''}
                onClick={() => pick(id)}
              >
                <div style={{ backgroundImage: 'url(./data/textures/characters/' + icon + ')' }} />
                {title}
              </button>
            ))}
          </div>
        </>
      ) : (
        <p>已收集全部装扮。</p>
      )}
    </section>
  )
}
