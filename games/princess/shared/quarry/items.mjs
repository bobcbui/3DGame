export const blocks = {
  soil: ['泥土', 0xb77c57],
  stone: ['石块', 0x8896a6],
  coal: ['煤块', 0x424458],
  iron_ore: ['铁矿石', 0xaa604c],
  wood: ['木材', 0x945f39],
  plank: ['木板', 0xdeaa74],
  brick: ['石砖', 0xb7bbc8],
  glass: ['琉璃', 0x62d5ee],
  torch: ['火把', 0xffbf50],
}
export const supplies = {
  ...Object.fromEntries(Object.entries(blocks).map(([id, [name]]) => [id, name])),
  fruit: '野果',
  sapling: '树苗',
  herb: '野生草药',
  fire_block: '火元素块',
  water_block: '水元素块',
  wind_block: '风元素块',
  earth_block: '土元素块',
  ice_block: '冰元素块',
  bow: '星弓',
  arrow: '光矢',
  knife: '短刀',
  spade: '园艺铲',
  shovel: '铁锹',
  pickaxe: '木镐',
  axe: '斧头',
  coin: '港币',
  seed: '麦种',
  grain: '小麦',
  hen: '母鸡',
  egg: '鸡蛋',
  flour: '面粉',
  bread: '麦香面包',
  pie: '野果蛋派',
}
export const options = { ...supplies, '': '徒手' }
export const defaults = ['', 'pickaxe', 'axe', 'shovel', 'spade', 'soil', 'wood', 'torch', 'fruit']
const inside = (x, y, z) => x >= -38303 && x < 19297 && z >= -21031 && z < 17369 && y >= -160 && y <= 1800
export function legacyEarth(stash) {
  const world = stash?.world
  const cells = {},
    drops = []
  for (const [key, id] of Object.entries(world?.cells ?? {})) {
    if (
      typeof id !== 'string' ||
      (id !== '' && !Object.hasOwn(blocks, id)) ||
      !/^(-?\d{1,5},){2}-?\d{1,5}$/.test(key)
    )
      continue
    const xyz = key.split(',').map(Number)
    if (inside(...xyz)) cells[xyz.join(',')] = id
  }
  if (Array.isArray(world?.drops))
    for (const drop of world.drops) {
      if (!drop) continue
      const { item, amount, x, y, z } = drop
      if (
        typeof item === 'string' &&
        Object.hasOwn(supplies, item) &&
        Number.isSafeInteger(amount) &&
        amount > 0 &&
        amount <= 1000000 &&
        [x, y, z].every(Number.isFinite) &&
        inside(x, y, z)
      )
        drops.push({ item, amount, x, y, z })
    }
  const slots = stash?.hotbar
  if (!Object.keys(cells).length && !drops.length && !Array.isArray(slots)) return
  return {
    cells,
    drops,
    slots: defaults.map((id, i) =>
      Array.isArray(slots) &&
      slots.length === 9 &&
      typeof slots[i] === 'string' &&
      Object.hasOwn(options, slots[i])
        ? slots[i]
        : id
    ),
  }
}
