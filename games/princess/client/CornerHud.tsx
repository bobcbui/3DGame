import { describe } from './bindings.mjs'
import { createRoot } from 'react-dom/client'

// Keep the estate's original 28-unit icon grid and key order.
const paths = {
  map: 'M4 7 10.5 5 17.5 8 24 5.5V21L17.5 23 10.5 20 4 22.5Z M10.5 5.5V19.5 M17.5 8.5V22.5 M20.7 11 23 13.3 20.7 15.6 18.4 13.3Z',
  quest: 'M7 4H20L23 7V22H7L5 20V6Z M8 4.5V21.5 M12 9H19 M12 13H17 M16.5 18H20.5V25L18.5 23.4 16.5 25Z',
  bag: 'M10 9 7 14 6 20 9 23H19L22 20 21 14 18 9 19.5 5 14 6 8.5 5 10 9 M9 10H19 M14 10 12 14 14 16 16 14',
  wardrobe:
    'M10 7V5Q10 3 14 3T18 5V7 M6 23V12Q6 7 11 7H17Q22 7 22 12V23Q22 25 19 25H9Q6 25 6 23Z M10 21V16H18V21Z M12 11H16',
  skills: 'M14 4 24 14 14 24 4 14Z M14 8 15.7 12.3 20 14 15.7 15.7 14 20 12.3 15.7 8 14 12.3 12.3Z',
  attributes: 'M14 4 23 8 21 18 14 24 7 18 5 8Z M14 9V18 M9.5 13.5H18.5',
  help: 'M24 14A10 10 0 1 0 4 14A10 10 0 1 0 24 14 M10 10Q10.8 6.9 14 7.3T18 10Q18 12 15 14L14 16.1 M14 19.5V20.1',
}
const buttons = [
  ['map', '地图', 'M'],
  ['quest', '手记', 'L'],
  ['bag', '背包', 'I'],
  ['wardrobe', '装备', ''],
  ['skills', '技能', 'H'],
  ['attributes', '属性', 'O'],
  ['pets', '宠物', ''],
  ['help', '帮助', '-'],
] as const
export type Page = (typeof buttons)[number][0]
const tips = {
  walk: [
    'WASD 移动 · E 普攻 · Tab 锁定目标',
    'V 或双击方向键闪避 · R/T/1–5 技能',
    'Q 换武器 · X/C 补给 · B 蹲下 · 8 自动跑',
    '拖动鼠标转向 · 滚轮缩放 · F11 设置',
  ],
  castle: ['按 M 打开地图并选择猎区', 'F 开门或交互 · WASD 移动', '击败野怪可获得经验和奖励'],
  swim: [
    'WASD 游泳 · 按住 Shift 加速',
    '松开方向键原地浮水',
    '靠近浅岸自动站起',
    '右键拖动转向 · 滚轮缩放',
  ],
  drive: ['W 前进 · S 倒车 · A/D 转向', '空格刹车 · F 下车 · 鼠标转向'],
  horse: ['WASD 骑行 · Shift 加速', '空格跳跃 · F 下马', 'K 马术课 · J 计时挑战'],
  room: ['WASD 移动 · F 交谈或开门', 'L 冒险委托 · M 地图', 'End 回到门外'],
  boat: ['鼠标转动镜头 · 滚轮缩放', 'F 直接抵达 · Esc 暂停'],
  fish: ['浮漂下沉后，按左键提竿', '按住左键收线，张力过高时松开', '按 F 收竿'],
  build: ['移动或转动视角选择位置', 'Q / R 旋转 · − / + 调整距离', 'F 确认 · Esc 取消'],
  gather: [
    '点击场景转向 · Alt 释放鼠标',
    '左键采掘 · 右键放置',
    '滚轮或 1–9 切换工具',
    'F 拾取 · F8 退出采建',
  ],
  vault: ['Tab 锁定 · 双击方向键闪避', 'E 普攻 · R/T/1–5 技能 · X/C 补给', 'L 退出副本'],
}
type Mode = keyof typeof tips
function Icon({ id }: { id: Page }) {
  if (id === 'pets')
    return (
      <svg viewBox="0 0 48 48" aria-hidden="true" fill="#99efde">
        <ellipse cx="8" cy="20" rx="5" ry="6" />
        <ellipse cx="18" cy="11" rx="5" ry="7" />
        <ellipse cx="30" cy="11" rx="5" ry="7" />
        <ellipse cx="40" cy="20" rx="5" ry="6" />
        <path d="M9 34Q10 30 18 23Q24 17 30 23Q38 30 39 34Q42 45 30 42Q24 39 18 42Q6 45 9 34Z" />
      </svg>
    )
  return (
    <svg
      viewBox="0 0 28 28"
      aria-hidden="true"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      <path d={paths[id]} />
    </svg>
  )
}
export function mountCorners(hud: HTMLElement, open: (id: Page) => void) {
  const panel = document.createElement('div')
  panel.id = 'estate-hud'
  const stats = hud.querySelector<HTMLElement>('.stats')!
  const anchor = stats.nextSibling
  hud.querySelector('.title')!.append(stats)
  hud.append(panel)
  const root = createRoot(panel)
  let last = '',
    lastKeys: Record<string, string> | undefined
  function draw(mode: Mode, pet: string, keys: Record<string, string>) {
    const next = mode + '/' + pet
    if (next === last && lastKeys === keys) return
    lastKeys = keys
    last = next
    const locked = mode === 'build' || mode === 'fish' || mode === 'boat'
    root.render(
      <>
        <aside id="GameplayTips" aria-label="游戏提示">
          <h3>
            <Icon id="help" />
            游戏提示
          </h3>
          {tips[mode].map((line) => (
            <div key={line}>{describe(keys, line)}</div>
          ))}
        </aside>
        <div role="group" id="QuickMenu" aria-label="快捷菜单">
          {buttons.map(([id, name, binding]) => {
            const hotkey = describe(keys, binding)
            const disabled =
              id !== 'help' && (locked || (mode === 'vault' && (id === 'map' || id === 'quest')))
            return (
              <button
                key={id}
                type="button"
                data-page={id}
                aria-label={name}
                disabled={disabled}
                data-active={id === 'pets' && !!pet}
                title={
                  disabled
                    ? '当前状态下暂不可用'
                    : id === 'pets' && pet
                      ? pet
                      : name + (hotkey ? ' · ' + hotkey : '')
                }
                onClick={(event) => {
                  event.currentTarget.blur()
                  open(id)
                }}
              >
                <Icon id={id} />
                <span>{name}</span>
                {hotkey && <kbd>{hotkey}</kbd>}
              </button>
            )
          })}
        </div>
      </>
    )
  }
  function dispose() {
    root.unmount()
    panel.remove()
    hud.insertBefore(stats, anchor)
  }
  return { draw, dispose }
}
