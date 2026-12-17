import { kit, key } from './journal.js'

const materials = [
  ['野兽利齿', '柔韧兽皮'],
  ['元素鳞片', '灵溪鱼鳍'],
  ['元素鳞片', '首领核心'],
  ['风羽', '首领核心'],
]
const specimens = ['草原角鹿双角', '溪蛇蜕鳞', '赤岩晶簇', '古岩核心']
export const region = (z) => (z < -4060 ? 3 : z < -2500 ? 2 : z < -1250 ? 1 : 0)

export function loot(w, book, { boss, kind, level, home }) {
  const area = region(home.z)
  const state = w.progress
  const items = { [kit]: 1, [materials[area][(kind + level) % 2]]: boss ? 2 : 1 }
  if (kind === [0, 2, 3, 6][area]) items[specimens[area]] = 1
  state.beasts[kind] = (state.beasts[kind] ?? 0) + 1
  state.hunt++
  if (boss) {
    state.boss++
    items[key] = 1
    if (kind === 7) {
      if (!w.bag.白虎纹马毯) items.白虎纹马毯 = 1
    } else if ([43, 44, 45].includes(kind)) {
      state.credits = Math.min(99999, state.credits + 3 + area)
    } else if (!state.crystalReward && !w.bag.晶纹卡宾枪) {
      items.晶纹卡宾枪 = 1
      state.crystalReward = true
    }
  }
  book.grant(level * 3 + (boss ? 60 : 12), items)
}
