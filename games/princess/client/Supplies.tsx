import { Slots, type Bar } from './quarry/Bar.tsx'
import { useState } from 'react'

type Recipe = [string, number, Record<string, number>]
export type Inventory = {
  bar?: Bar
  craft: boolean
  quickSlots: () => string[]
  assign: (slot: number, name: string) => boolean
  items: Record<string, number>
  recipes: Recipe[]
  food: Record<string, number>
  canMake: (r: Recipe) => boolean
  make: (i: number) => void
  eat: (name: string) => void
  heal: () => void
}
export function Supplies({ bag, close }: { bag: Inventory; close: () => void }) {
  const [tab, show] = useState(bag.craft ? 1 : 0)
  const [slots, refresh] = useState(bag.quickSlots)
  const [error, fail] = useState(false)
  const craft = tab === 1
  return (
    <article id="supplies" role="dialog" aria-label="旅行背包">
      <small>我的空间　/　旅行背包</small>
      <div className="row">
        <div>
          <button className={tab === 0 ? 'on' : ''} onClick={() => show(0)}>
            随身物资
          </button>
          <button className={craft ? 'on' : ''} onClick={() => show(1)}>
            配方
          </button>
          {bag.bar && (
            <button className={tab === 2 ? 'on' : ''} onClick={() => show(2)}>
              快捷栏
            </button>
          )}
        </div>
        <button onClick={close}>返回游戏</button>
      </div>
      {tab === 2 && bag.bar ? (
        <Slots bar={bag.bar} items={bag.items} />
      ) : craft ? (
        <>
          <p>选择可用的配方，消耗对应材料制作物品。</p>
          {bag.recipes.map((r, i) => (
            <button
              key={r[0]}
              className="line"
              disabled={!bag.canMake(r)}
              onClick={() => {
                close()
                bag.make(i)
              }}
            >
              <b>
                {r[0]} ×{r[1]}
              </b>
              <span>
                {Object.entries(r[2])
                  .map(([id, n]) => id + ' ' + (bag.items[id] || 0) + '/' + n)
                  .join('　')}
              </span>
            </button>
          ))}
        </>
      ) : (
        <>
          <div className="line">
            <b>战斗补给</b>
            {slots.map((name, i) => (
              <label key={i}>
                {i ? 'C' : 'X'}　
                <select
                  aria-label={i ? 'C 补给' : 'X 补给'}
                  value={name}
                  onChange={(e) => {
                    fail(!bag.assign(i, e.target.value))
                    refresh(bag.quickSlots())
                  }}
                >
                  {Object.keys(bag.food).map((k) => (
                    <option key={k} value={k}>
                      {k} ×{bag.items[k] || 0}
                    </option>
                  ))}
                </select>
              </label>
            ))}
          </div>
          {error && <p>保存失败，未修改快捷键</p>}
          {Object.keys(bag.items).length === 0 && <p>还没有物资，在野外按 F 采集。</p>}
          {Object.entries(bag.items).map(([k, n]) => (
            <div className="line" key={k}>
              <span>
                {k}　×{n}
              </span>
              {k === '废墟急救包' ? (
                <button
                  onClick={() => {
                    close()
                    bag.heal()
                  }}
                >
                  急救　+45
                </button>
              ) : (
                bag.food[k] && (
                  <button
                    onClick={() => {
                      close()
                      bag.eat(k)
                    }}
                  >
                    食用　+{bag.food[k]}
                  </button>
                )
              )}
            </div>
          ))}
        </>
      )}
    </article>
  )
}
