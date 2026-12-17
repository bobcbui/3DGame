import { useState, useEffect } from 'react'
import { actions, type fittingRoom } from '@niumaverse/character/fitting.js'
import type { Camera } from '@niumaverse/character/studio.ts'

export type Stage = ReturnType<typeof fittingRoom>
type Props = { stage: Stage; view: Camera; camera: (v: Camera) => void; busy: boolean }
type Toggle = 'paused' | 'slow' | 'shade' | 'rotate'
const angles: [string, number][] = [
  ['正面', 0],
  ['45°', -Math.PI / 4],
  ['侧面', -Math.PI / 2],
  ['背面', Math.PI],
]
export function PreviewBar({ stage, view, camera, busy }: Props) {
  const [state, change] = useState({
    paused: false,
    slow: false,
    shade: false,
    rotate: false,
    action: actions[0],
  })
  const [message, notice] = useState('')
  const [capturing, capture] = useState(false)
  useEffect(() => stage.subscribe(notice), [stage])
  function toggle(k: Toggle, label: string, title: string) {
    return (
      <button
        title={title}
        aria-pressed={state[k]}
        data-preview={k}
        onClick={() => {
          const next = { [k]: !state[k] }
          stage.set(next)
          change({ ...state, ...next })
        }}
      >
        {label}
      </button>
    )
  }
  async function picture() {
    capture(true)
    try {
      const blob = await stage.snapshot()
      const link = document.createElement('a')
      link.download = 'portrait.png'
      link.href = URL.createObjectURL(blob)
      link.click()
      setTimeout(() => URL.revokeObjectURL(link.href), 10000)
    } catch {
      notice('立绘保存失败')
    } finally {
      capture(false)
    }
  }
  return (
    <>
      <div className="fitting bar">
        <select
          aria-label="动作试穿"
          value={state.action}
          onChange={(e) => {
            const action = e.currentTarget.value
            change({ ...state, action, paused: false, rotate: false })
            stage.set({ action })
            if (action !== actions[0]) camera('full')
          }}
        >
          {actions.map((name) => (
            <option value={name} key={name}>
              {name === actions[0] ? '动作试穿' : name}
            </option>
          ))}
        </select>
        {toggle('paused', state.paused ? '继续' : '暂停', '暂停或继续试穿动作')}
        {toggle('slow', '½ 速', '半速播放')}
        {toggle('shade', '背阴', '切换背阴光照')}
        {toggle('rotate', '旋转', '自动旋转')}
        <button
          className="portrait"
          aria-label="保存透明立绘"
          title="保存透明立绘 PNG"
          disabled={busy || capturing || message === '正在加载动作…'}
          onClick={picture}
        >
          <svg
            viewBox="0 0 24 24"
            width="18"
            height="18"
            fill="none"
            stroke="currentColor"
            strokeWidth="1.7"
            aria-hidden="true"
          >
            <path d="M2 7h5l2-3h6l2 3h5v13H2Z" />
            <circle cx="12" cy="13" r="4" />
          </svg>
        </button>
      </div>
      {message && (
        <small className="fitting-status" role="status">
          {message}
        </small>
      )}
      <div className="fitting views">
        {(['full', 'waist', 'face'] as const).map((v, i) => (
          <button key={v} className={view === v ? 'on' : ''} onClick={() => camera(v)}>
            {['全身', '半身', '近景'][i]}
          </button>
        ))}
        <i />
        {angles.map(([a, angle]) => (
          <button
            key={a}
            onClick={() => {
              stage.set({ angle })
              change({ ...state, rotate: false })
            }}
          >
            {a}
          </button>
        ))}
      </div>
    </>
  )
}
