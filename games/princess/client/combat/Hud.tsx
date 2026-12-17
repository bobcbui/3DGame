import { createRoot } from 'react-dom/client'
import rules from '../../../../content/rules/combat.json'
import { keys } from '../../shared/combat/loadout.mjs'

type Controller = {
  store: { current: () => { equipped: number; order: number[] } }
  available: () => boolean
  press: (code: string) => void
  release: (code: string) => void
  cancel: () => void
  left: (slot: number) => number
  fishing?: { stage: string; remaining: number; tension: number }
  rider: { speed: number; obstacles: number } | null
  companion: string
  chain: number
  automatic: boolean
  movement: string
  food: [string, number][]
  eat: (slot: number) => void
  held?: number
  buffs: Record<string, number>
  preview?: { hits: unknown[]; allowed: boolean }
}
const buffs: Record<string, string> = { guard: '守护', haste: '疾行', resonance: '共鸣' }
export function mountSkills(parent: HTMLElement, game: Controller) {
  const node = document.createElement('div')
  node.id = 'combat'
  parent.append(node)
  const root = createRoot(node)
  let cache = ''
  function draw(t: number, health: number) {
    const riding = game.rider
    const line = game.fishing
    node.hidden = !riding && !line && !game.available()
    if (line) {
      const tension = Math.round(100 * line.tension)
      const progress = Math.round(100 * (1 - line.remaining))
      const warn = line.tension > 0.67
      const key = ['line', line.stage, tension, progress, warn].join('/')
      if (cache === key) return
      cache = key
      const hint =
        line.stage === 'waiting'
          ? '等待浮漂下沉'
          : line.stage === 'bite'
            ? '咬钩了，左键提竿'
            : warn
              ? '松开左键'
              : '按住左键收线'
      root.render(
        <div id="angling" className="skill-info">
          <b>{hint}</b>
          {line.stage === 'reeling' ? (
            <>
              <span>收线 {progress}%</span>
              <i>
                <u style={{ width: progress + '%' }} />
              </i>
              <span>张力 {tension}%</span>
              <i>
                <u style={{ width: tension + '%', background: warn ? '#ff946e' : undefined }} />
              </i>
            </>
          ) : (
            <span>左键提竿　按住收线　张力过高时松开</span>
          )}
          <span>F 收竿</span>
        </div>
      )
      return
    }
    if (riding) {
      const speed = riding.speed.toFixed(1)
      const key = 'ride/' + speed + '/' + riding.obstacles
      if (cache !== key) {
        cache = key
        root.render(
          <div className="skill-info" id="saddle">
            <b>栗子　{speed} 米/秒</b>
            <i>
              <u style={{ width: Math.min(100, (100 * riding.speed) / 16.5) + '%' }} />
            </i>
            <span>障碍 {riding.obstacles} / 3　 Shift 加速　 空格跳跃　 K 马术课　 F 下马</span>
          </div>
        )
      }
      return
    }
    if (node.hidden) return
    const { equipped, order } = game.store.current()
    const cd = order.map((id) => Math.ceil(game.left(id) * 10) / 10)
    const effects = Object.keys(buffs)
      .filter((id) => game.buffs[id] > t)
      .map((id) => buffs[id] + ' ' + Math.ceil(game.buffs[id] - t) + 's')
      .join('　')
    const active = game.preview
      ? game.preview.allowed
        ? '命中范围内 ' + game.preview.hits.length + ' 个目标　松开释放　右键取消'
        : '落点被遮挡'
      : game.automatic
        ? '自动攻击　E 停止'
        : game.chain
          ? '连击 ' + game.chain + ' / 3'
          : ''
    const food = game.food
    const key = [
      game.movement,
      food,
      equipped,
      order,
      cd,
      effects,
      health,
      active,
      game.held,
      game.companion,
    ].join('/')
    if (cache === key) return
    cache = key
    root.render(
      <>
        <div className="skill-tip">
          {game.companion && <span className="follower">{game.companion}　</span>}
          {game.movement}　{active}　{effects}
        </div>
        <div className="skill-info">
          <b>Q　{rules.titles[equipped]}</b>
          <div className="skill-health">
            <svg viewBox="0 0 20 20" width="15" height="15" aria-hidden="true">
              <path
                fill="currentColor"
                d="M10 18 2.4 10.3C-2 5.5 4.5-1 9 3.6l1 1 1-1c4.5-4.6 11 1.9 6.6 6.7Z"
              />
            </svg>
            <span>
              生命 {health}
              <small> / 100</small>
            </span>
            <progress aria-label="生命" max={100} value={health} />
          </div>
          {food.map(([name, count], i) => (
            <button
              key={i}
              className="quick-food"
              title={name + ' · 按 I 配置'}
              onClick={(e) => {
                e.currentTarget.blur()
                game.eat(i)
              }}
            >
              {i ? 'C' : 'X'} {name} ×{count}
            </button>
          ))}
        </div>
        <div className="skill-row">
          {order.map((id, i) => {
            const s = rules.skills[equipped][id]
            const code = (i < 3 ? 'Key' : 'Digit') + keys[i]
            return (
              <button
                type="button"
                title={keys[i] + '　' + s.name + '　冷却 ' + s.time + ' 秒'}
                aria-label={s.name}
                onPointerDown={(e) => {
                  if (e.button !== 0 || !e.isPrimary) return
                  e.preventDefault()
                  e.currentTarget.setPointerCapture(e.pointerId)
                  game.press(code)
                }}
                onPointerUp={(e) => {
                  if (e.button === 0 && e.isPrimary) game.release(code)
                }}
                onPointerCancel={game.cancel}
                onClick={(e) => {
                  if (!e.detail) {
                    game.press(code)
                    game.release(code)
                  }
                }}
                key={i}
                data-active={game.held === id || (!i && game.automatic)}
                data-ready={!cd[i]}
              >
                <img src={'./data/icons/skills/' + s.icon} alt="" />
                <kbd>{keys[i]}</kbd>
                <span>{s.name}</span>
                {!!cd[i] && <b>{cd[i] >= 1 ? Math.ceil(cd[i]) : cd[i].toFixed(1)}</b>}
              </button>
            )
          })}
        </div>
      </>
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
