import { useEffect, useState } from 'react'
import { actions, bind, label } from './bindings.mjs'
type Prefs = { keys: Record<string, string>; sensitivity: number }
export type ControlData = Prefs & { save: (p: Prefs) => void }
export default function Controls({ data, close }: { data: ControlData; close: () => void }) {
  const [prefs, set] = useState<Prefs>({ keys: data.keys, sensitivity: data.sensitivity })
  const [waiting, listen] = useState('')
  const [notice, report] = useState('')
  function change(p: Prefs) {
    try {
      data.save(p)
      set(p)
      report('已保存')
    } catch {
      report('保存失败，仍使用之前的设置')
    }
  }
  useEffect(() => {
    if (!waiting) return
    function key(e: KeyboardEvent) {
      e.preventDefault()
      e.stopImmediatePropagation()
      if (e.repeat) return
      if (e.code === 'Escape') {
        listen('')
        report('')
        return
      }
      try {
        change({ ...prefs, keys: bind(prefs.keys, waiting, e.code) })
        listen('')
      } catch (err) {
        report((err as Error).message)
      }
    }
    window.addEventListener('keydown', key, true)
    return () => window.removeEventListener('keydown', key, true)
  }, [waiting, prefs])
  return (
    <article id="estate-controls" role="dialog" aria-label="操作设置">
      <div className="row">
        <h2>操作设置</h2>
        <button onClick={close}>返回游戏</button>
      </div>
      <label className="line">
        鼠标灵敏度　{prefs.sensitivity.toFixed(2)}
        <input
          aria-label="鼠标灵敏度"
          type="range"
          min="0.35"
          max="2"
          step="0.05"
          value={prefs.sensitivity}
          onChange={(e) => change({ ...prefs, sensitivity: +e.target.value })}
        />
      </label>
      <div className="estate-bindings">
        {actions.map(([code, title]) => (
          <button
            key={code}
            onClick={() => {
              listen(code)
              report('请按新键，Esc 取消')
            }}
          >
            {title}　<b>{waiting === code ? '…' : label(prefs.keys[code] ?? code)}</b>
          </button>
        ))}
      </div>
      <p role="status">
        {notice || '点击操作后按新键，可使用空闲标点或数字小键盘。方向键始终可用于移动。'}
      </p>
      <button
        onClick={() => {
          listen('')
          change({ keys: {}, sensitivity: 1 })
        }}
      >
        恢复默认
      </button>
    </article>
  )
}
