import { useState } from 'react'
type Job = {
  id: string
  name: string
  goal: string
  total: number
  value: number
  xp: number
  credits: number
  done: boolean
}
export type CommissionData = {
  level: number
  xp: number
  tracking?: string
  rows: Job[]
  claim: (id: string) => boolean
  track: (id?: string) => void
  refresh: () => void
}
const status = (job: Job) => (job.done ? 2 : job.value === job.total ? 0 : 1)
export default function Commissions({ data, close }: { data: CommissionData; close: () => void }) {
  const [filter, set] = useState(-1)
  const { rows, level, tracking } = data
  const count = (n: number) => rows.filter((j) => status(j) === n).length
  const display = rows
    .filter((j) => filter === -1 || status(j) === filter)
    .sort((a, b) => status(a) - status(b) || Number(b.id === tracking) - Number(a.id === tracking))
  return (
    <article role="dialog" aria-label="冒险委托" id="commissions">
      <header>
        <div>
          <small>我的空间　/　冒险手记</small>
          <h2>
            冒险委托　
            <em>
              {count(2)} / {rows.length}
            </em>
          </h2>
        </div>
        <span>
          Lv.{level}　{level === 20 ? '已满级' : data.xp + ' / 5776'}
        </span>
        <button onClick={close}>返回游戏</button>
      </header>
      <nav>
        {['全部', '可领取', '进行中', '已领取'].map((label, i) => (
          <button key={label} aria-pressed={filter === i - 1} onClick={() => set(i - 1)}>
            {label}　{i === 0 ? rows.length : count(i - 1)}
          </button>
        ))}
      </nav>
      <section>
        {display.map((j) => {
          const ready = status(j) === 0
          const current = j.id === tracking
          const action = ready ? '领取' : current ? '重新定位' : '追踪'
          return (
            <div key={j.id} className={j.done ? 'paid' : current ? 'tracked' : ''}>
              <div>
                <strong>{j.name}</strong>
                <span>{j.goal}</span>
                <small>
                  {j.done ? '已领取' : (level < 20 ? '经验 +' + j.xp + '　' : '') + '修习点 +' + j.credits}
                </small>
              </div>
              <b>
                {j.value} / {j.total}
              </b>
              {j.done ? (
                <span>✓ 已完成</span>
              ) : (
                <button
                  className={ready ? 'primary' : ''}
                  aria-label={action + j.name}
                  onClick={() => {
                    close()
                    if (ready) {
                      if (data.claim(j.id)) data.refresh()
                    } else data.track(j.id)
                  }}
                >
                  {action}
                </button>
              )}
            </div>
          )
        })}
        {!display.length && <p>此分类暂无委托</p>}
      </section>
      <footer>
        探索时自动记录进度，追踪后可在地图查看目的地。
        {tracking && (
          <button
            onClick={() => {
              close()
              data.track()
            }}
          >
            停止追踪
          </button>
        )}
      </footer>
    </article>
  )
}
