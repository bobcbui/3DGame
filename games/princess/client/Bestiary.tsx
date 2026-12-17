import { useEffect, useRef, useState } from 'react'

type Entry = { kind: number; name: string; caption: string; move: string; tier: number; open: () => void }
type Viewer = { stop: () => void; play: (i: number) => void; turn: (delta: number) => void }
export type Guide = {
  pages: Entry[][]
  start: number
  counts: Record<number, number>
  preview: (kind: number, element: HTMLElement, ready: (status: string) => void) => Viewer
}
const areas = ['风铃草原', '深林河谷', '赤岩峡谷', '群峰巢穴', '满级副本']
const grades = ['普通', '精英', '首领']
function Viewer({ guide, entry, close }: { guide: Guide; entry: Entry; close: () => void }) {
  const box = useRef<HTMLDivElement>(null)
  const view = useRef<Viewer | null>(null)
  const [action, play] = useState(0)
  const [status, report] = useState('正在加载…')
  const { kind } = entry
  useEffect(() => {
    const stage = guide.preview(kind, box.current!, report)
    view.current = stage
    return () => stage.stop()
  }, [kind, guide])
  return (
    <div className="specimen">
      <div
        className="turntable"
        ref={box}
        data-ready={!status}
        onPointerDown={(e) => e.currentTarget.setPointerCapture(e.pointerId)}
        onPointerMove={(e) => {
          if (e.currentTarget.hasPointerCapture(e.pointerId)) view.current?.turn(e.movementX)
        }}
      >
        {status}
      </div>
      <div className="playback">
        {['静立', '移动', '出招'].map((label, i) => (
          <button
            key={label}
            className={i === action ? 'on' : ''}
            onClick={() => {
              play(i)
              view.current?.play(i)
            }}
          >
            {label}
          </button>
        ))}
      </div>
      <h2>
        {entry.name}　<small>{grades[entry.tier]}</small>
      </h2>
      <p>
        招式　{entry.move}　·　已讨伐 {guide.counts[kind] ?? 0} 次
      </p>
      <button
        className="primary"
        onClick={() => {
          close()
          entry.open()
        }}
      >
        {entry.caption.startsWith('Lv.') || kind === 6 ? '查看出没地点' : '前往副本选择'}
      </button>
    </div>
  )
}
export default function Bestiary({ guide, close }: { guide: Guide; close: () => void }) {
  const [area, change] = useState(guide.start)
  const [chosen, pick] = useState(guide.pages[area][0])
  const n = Object.values(guide.counts).filter((v) => v > 0).length
  return (
    <section role="dialog" aria-label="猎场图鉴" id="bestiary">
      <header>
        <strong>猎场图鉴</strong>
        <small>已讨伐　{n} / 84 种</small>
        <button onClick={close}>返回游戏　Esc</button>
      </header>
      <Viewer guide={guide} entry={chosen} key={chosen.kind} close={close} />
      <div className="directory">
        <nav>
          {areas.map((name, i) => (
            <button
              key={name}
              className={i === area ? 'on' : ''}
              onClick={() => {
                change(i)
                pick(guide.pages[i][0])
              }}
            >
              {name}
            </button>
          ))}
        </nav>
        <div className="entries" key={area}>
          {guide.pages[area].map((row) => (
            <button
              key={row.kind}
              data-kind={row.kind}
              className={chosen === row ? 'on' : ''}
              onClick={() => pick(row)}
            >
              <i
                style={{
                  backgroundImage: 'url(./data/textures/portraits/portraits.webp)',
                  backgroundPosition:
                    (row.kind % 6) * 20 + '% ' + (Math.floor(row.kind / 6) * 100) / 13 + '%',
                }}
              />
              <span>
                <b>{row.name}</b>
                <small>
                  {grades[row.tier]}　{row.caption}
                </small>
              </span>
            </button>
          ))}
        </div>
      </div>
    </section>
  )
}
