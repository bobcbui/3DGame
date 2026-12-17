import rules from '../../../../content/rules/combat.json' with { type: 'json' }

export const pets = [
  {
    id: 'star_moth',
    kind: 21,
    name: '星斑蛾',
    skill: '星粉闪耀',
    damage: 22,
    interval: 2.1,
    tint: '#dec3ff',
  },
  {
    id: 'river_kingfisher',
    kind: 54,
    name: '碧羽翠鸟',
    skill: '飞羽连袭',
    damage: 12,
    interval: 1.25,
    tint: '#82ebd7',
  },
]
export const petDamage = (pet, rank) => Math.round(pet.damage * (1 + 0.03 * (rank - 1)))
export const keys = ['E', 'R', 'T', '1', '2', '3', '4', '5']
export const support = (slot) => slot >= 5 && slot < 10
export const slots = ['ring', 'top', 'pants']
export const maxRank = 5,
  maxStars = 10
export function normalize(saved = {}) {
  const bar = saved.estate_combat_bar
  const valid =
    Array.isArray(bar) &&
    bar.length === keys.length &&
    new Set(bar).size === bar.length &&
    bar[0] === 0 &&
    bar.every((n) => Number.isInteger(n) && n >= 0 && n < 13)
  const gear = {}
  for (const slot of slots) {
    const id = saved.estate_combat_gear?.[slot]
    if (rules.options[slot].includes(id)) gear[slot] = id
  }
  const value = (n, min, max) => (Number.isSafeInteger(n) ? Math.max(min, Math.min(max, n)) : min)
  const equipped = saved.estate_weapon
  return {
    pet: pets.find((p) => p.id === saved.estate_companion)?.id ?? '',
    assist: saved.estate_pet_auto !== false,
    equipped: [0, 1, 2].includes(equipped) ? equipped : 0,
    order: [...(valid ? bar : rules.order)],
    gear,
    arms: rules.ids.map((id) => {
      const key = saved['gear_finish_' + id]
      return {
        level: value(saved['gear_level_' + id], 1, maxRank),
        stars: value(saved['refinement_' + id], 0, maxStars),
        finish: typeof key === 'string' && Object.hasOwn(rules.finishes, key) ? key : 'original',
      }
    }),
  }
}
export function attributes(gear) {
  const stats = { ...rules.base }
  for (const key of slots) {
    const id = gear[key]
    if (!rules.options[key].includes(id)) continue
    for (const [stat, value] of Object.entries(rules.items[id].bonus)) stats[stat] += value
  }
  return stats
}
export function scaled(base, rank, arm, bonus = 0) {
  const level = Math.round(base * (1 + 0.1 * (arm.level - 1)))
  const multiplier = (1 + 0.03 * (rank - 1)) * (1 + 0.12 * (rank === 20 ? arm.stars : 0))
  return Math.round((Math.round(level * multiplier) * (100 + bonus)) / 100)
}
export function armory(w, book) {
  const state = w.progress
  state.combat ??= normalize({ gear_level_sword: state.swordRank })
  const owns = (key) => {
    const reward = rules.finishes[key]?.[1]
    return reward === '' || !!w.owned?.includes(reward)
  }
  for (const arm of state.combat.arms) if (!owns(arm.finish)) arm.finish = 'original'
  let stats = attributes(state.combat.gear)
  let trial = null
  function borrow(id) {
    trial = id
    w.combat?.switched()
  }
  function change(kind, value, key) {
    if (kind === 'equip' && trial !== null) borrow(null)
    const prev = state.combat
    const next = structuredClone(prev)
    const arm = next.arms[next.equipped]
    let credits = state.credits,
      crystals = state.crystals
    switch (kind) {
      case 'equip':
        if (![0, 1, 2].includes(value)) return '未知装备'
        if (value === next.equipped) return ''
        next.equipped = value
        break
      case 'switch': {
        if (
          !Number.isInteger(key) ||
          key <= 0 ||
          key >= keys.length ||
          !Number.isInteger(value) ||
          value < 1 ||
          value > 12
        )
          return '普攻固定在 E 键'
        const old = next.order.indexOf(value)
        if (old >= 0) next.order[old] = next.order[key]
        next.order[key] = value
        break
      }
      case 'gear':
        if (!slots.includes(key) || (value !== '' && !rules.options[key].includes(value)))
          return '装备部位不匹配'
        if (value) next.gear[key] = value
        else delete next.gear[key]
        break
      case 'level':
        if (arm.level >= maxRank || credits < 2 * arm.level) return '等级已满或修习点不足'
        credits -= 2 * arm.level++
        break
      case 'stars':
        if (book.level() !== 20 || arm.stars >= maxStars || crystals < 2 + arm.stars)
          return '需要满级、足够星晶及剩余精炼次数'
        crystals -= 2 + arm.stars++
        break
      case 'pet':
        if (value !== '' && !pets.some((p) => p.id === value)) return '未知伙伴'
        next.pet = value
        break
      case 'assist':
        next.assist = value === 1
        break
      case 'finish':
        if (!Object.hasOwn(rules.finishes, value) || !owns(value)) return '尚未解锁该外观'
        arm.finish = value
        break
      default:
        return '未知更改'
    }
    const before = { combat: prev, credits: state.credits, crystals: state.crystals }
    Object.assign(state, { combat: next, credits, crystals })
    try {
      w.save()
    } catch {
      Object.assign(state, before)
      return '保存失败，本次变更已撤销'
    }
    stats = attributes(next.gear)
    if (next.pet !== prev.pet || next.assist !== prev.assist) w.pet?.refresh()
    if (next.equipped !== prev.equipped) w.combat?.switched()
    return ''
  }
  const current = () => (trial === null ? state.combat : { ...state.combat, equipped: trial })
  const damage = (base) => scaled(base, book.level(), current().arms[current().equipped], stats.damage_pct)
  function view() {
    const { equipped, order, gear, arms } = current()
    const rank = book.level()
    const arm = arms[equipped]
    return {
      rank,
      pet: state.combat.pet,
      assist: state.combat.assist,
      xp: state.xp,
      credits: state.credits,
      crystals: state.crystals,
      stats,
      hp: Math.ceil(w.health),
      endurance: Math.round(w.combat.endurance),
      equipped,
      order,
      gear,
      arm,
      power: scaled(100, rank, arm),
      damage: rules.skills[equipped].map((s) => damage(s.base)),
      available: Object.keys(rules.finishes).filter(owns),
    }
  }
  function open(page) {
    if (trial !== null) borrow(null)
    w.panel({ title: '角色属性', loadout: { page, view, change } })
  }
  return {
    change,
    borrow,
    borrowing: () => trial !== null,
    current,
    damage,
    view,
    open,
    get stats() {
      return stats
    },
  }
}
