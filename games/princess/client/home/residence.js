import { avatar } from '@niumaverse/character/avatar.js'
import { choose, tryPiece } from '@niumaverse/character/record.js'
import { castleY } from '../../shared/home/catalog.mjs'

async function staff(w, index, x, z) {
  const gender = index === 1 ? 'male' : 'female'
  const cfg = w.studio[gender],
    c = structuredClone(cfg.default)
  choose(cfg, c, 'builds', [3, 6, 2][index])
  choose(cfg, c, 'hair', [5, 9, 12][index])
  tryPiece(cfg, c, ['cream_knit', 'night_jacket', 'mint_jacket'][index])
  const npc = await avatar(w.studio, c, w.physics.compute)
  npc.group.name = ['林岚', '柏恩', '苏荷'][index]
  npc.group.position.set(x, castleY + 0.02, z)
  npc.group.rotation.y = index === 0 ? Math.PI / 2 : -Math.PI / 2
  return npc
}
export function courtyard(w, book, site, market) {
  const forge = () => w.combat.store.open('armory')
  const rest = () => {
    w.health = 100
    book.message('已恢复全部生命')
  }
  const rooms = [
    ['餐厅', -114.4, 222.7, rest],
    ['铁匠铺', -141.6, 219.9, forge],
    ['水果店', -141.6, 228, market],
  ]
  let ended = false
  const workers = []
  for (const [i, [name, x, z, act]] of rooms.entries()) {
    const sign = () => 'F　' + ['林岚 · 在餐厅用餐', '柏恩 · 强化装备', '苏荷 · 水果店'][i]
    site(x, z, name, '城堡', sign, act)
    const spot = w.markers.at(-1)
    spot.offset = 0
    spot.yaw = i === 0 ? -Math.PI / 2 : Math.PI / 2
    if (w.studio)
      staff(w, i, i === 0 ? -111.38 : -144.62, z)
        .then((npc) => {
          if (ended) return npc.dispose()
          workers.push(npc)
          w.scene.add(npc.group)
        })
        .catch((err) => console.error('店员加载失败', err))
  }
  w.ticks.push((_time, dt) => {
    for (const npc of workers) {
      npc.group.visible = w.player.position.distanceToSquared(npc.group.position) < 45 * 45
      if (npc.group.visible) npc.pose(dt, 0)
    }
  })
  w.clean.push(() => {
    ended = true
    for (const npc of workers) npc.dispose()
  })
  site(-140, 197.8, '卧室', '城堡', () => 'F　休息恢复生命', rest)
  for (const [name, x, z, yaw] of [
    ['一楼客厅', -128, 191.5, Math.PI],
    ['内庭公园', -128, 218.3, Math.PI],
    ['装备收藏馆', 36, 1, 0],
    ['湖畔草地', -153, 175, 0],
    ['城门果林', -142, 177.5, Math.PI],
  ]) {
    w.markers.push({ x, z, yaw, name, category: '城堡', offset: 0 })
  }
}
