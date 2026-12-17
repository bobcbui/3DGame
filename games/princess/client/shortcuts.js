import { mountCorners } from './CornerHud.tsx'
import { inHall } from '../shared/home/catalog.mjs'
import { pets } from '../shared/combat/loadout.mjs'
import { encode, readRecord, storeKey } from '@niumaverse/character/record.js'

export function mode(w) {
  if (w.placing) return 'build'
  if (w.angling.active) return 'fish'
  if (w.transit.active) return 'boat'
  if (w.visits.inside) return 'room'
  if (w.vault) return 'vault'
  if (w.ride) return 'drive'
  if (w.rider.mounted) return 'horse'
  if (w.swim) return 'swim'
  if (w.gather.active) return 'gather'
  const { x, z } = w.player.position
  return inHall(x, z, true) ? 'castle' : 'walk'
}

const help = {
  title: '游戏帮助',
  body: '从风铃草原出发，按 M 选择猎区。靠近营地按 F 交互，击败野怪后自动获得经验和奖励。达到狩猎 Lv.20 后可挑战副本。',
  lines: [
    ['移动', 'WASD 或方向键 · Shift 奔跑 · 空格跳跃'],
    ['视角', '拖动鼠标转向 · 滚轮缩放 · F7 切换视角'],
    ['快捷菜单', '单击选择目标 · 右键或双击攻击 · Alt 暂停操控'],
    ['战斗', 'E 普攻 · Tab / Shift+Tab 选敌 · Esc 解除锁定'],
    ['身法', 'V 或双击方向键闪避 · B 蹲下 · 8 或 NumLock 自动奔跑'],
    ['技能', 'R / T / 1–5 施放 · H 配置 · 右键取消预览'],
    ['补给', 'X / C 使用补给 · I 配置 · Q 换武器 · Z 收放'],
    ['成长', 'L 主线与委托 · O 属性 · 装备更换套装和配饰'],
    ['庄园', 'F9 布置 · F8 采建 · 0 种树 · U 配方 · J 活动'],
    ['探索', '9 垂钓 · F4 摄影 · 6 追踪 · K 马术课'],
    ['同游', 'P / Y 加入同游 · G 或 Shift+7 标记 · 7 选中标记猎物'],
    ['设置', 'F11 调整键位和灵敏度 · PageUp / PageDown 缩放'],
    ['返回', 'Home 营地 · End 城堡 · Esc 暂停'],
  ],
}

function equipment(w) {
  w.panel({
    title: '装备',
    equipment: {
      db: w.studio,
      character: structuredClone(w.avatar.look),
      owned: w.owned,
      async equip(look) {
        const applied = await w.avatar.dress(look.wardrobe, (next) => {
          const record = readRecord(w.studio, JSON.parse(localStorage.getItem(storeKey)))
          record.gender = next.gender
          record.appearances[next.gender] = next
          localStorage.setItem(storeKey, JSON.stringify(encode(record)))
          w.savedAppearance = record
        })
        if (applied) w.net?.outfit()
        return applied
      },
    },
  })
}

export function corners(w, hud) {
  const bar = mountCorners(hud, (id) => {
    if (id === 'help') w.help()
    else if (id === 'wardrobe') equipment(w)
    else if (id === 'map') w.press('KeyM')
    else if (id === 'quest' || id === 'bag') w.openBook(id)
    else w.combat.store.open(id)
  })
  w.help = () =>
    w.panel({
      ...help,
      body: w.controls.describe(help.body),
      lines: help.lines.map(([title, line]) => [title, w.controls.describe(line)]),
    })
  w.ticks.push(() => {
    const { pet, assist } = w.combat.store.current()
    const active = pets.find((p) => p.id === pet)
    bar.draw(
      mode(w),
      active ? active.name + ' · ' + (assist ? '自动协战' : '仅跟随') : '',
      w.controls.bindings
    )
  })
  w.clean.push(bar.dispose)
}
