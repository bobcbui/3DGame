import { createRoot } from 'react-dom/client'

type Camera = { active: boolean; current: string; prompt: () => string }
export function mountViewfinder(hud: HTMLElement, photos: Camera) {
  const node = document.createElement('div')
  node.id = 'viewfinder'
  node.hidden = true
  hud.append(node)
  const root = createRoot(node)
  let last = ''
  function draw() {
    node.hidden = !photos.active
    if (node.hidden) return
    const ready = !!photos.current
    const hint = photos.prompt()
    const key = ready + hint
    if (last === key) return
    last = key
    root.render(
      <div className={ready ? 'focus ready' : 'focus'}>
        <div className="camera-note">
          <i /> 野外观察　 /　 43°
        </div>
        <div className="guides">
          <span>＋</span>
        </div>
        <b>{hint}</b>
        <small>左键 拍摄　　L 手记　　F4 收起</small>
      </div>
    )
  }
  return {
    draw,
    dispose() {
      root.unmount()
      node.remove()
    },
  }
}
