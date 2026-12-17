import recipes from '../../../content/rules/recipes.json' with { type: 'json' }
export function provisions(w, grant, message) {
  const food = { 野果: 20, 麦香面包: 36, 野果蛋派: 65 }
  function quickSlots() {
    const saved = w.progress?.quickItems
    if (
      Array.isArray(saved) &&
      saved.length === 2 &&
      saved[0] !== saved[1] &&
      saved.every((s) => Object.hasOwn(food, s))
    )
      return [...saved]
    const slots = ['野果', '麦香面包']
    if (w.bag.野果蛋派) {
      if (!w.bag.野果) slots[0] = '野果蛋派'
      else if (!w.bag.麦香面包) slots[1] = '野果蛋派'
    }
    return slots
  }
  function assign(index, name) {
    if (![0, 1].includes(index) || !Object.hasOwn(food, name)) return
    const next = quickSlots()
    if (next[1 - index] === name) next[1 - index] = next[index]
    next[index] = name
    const previous = w.progress.quickItems
    w.progress.quickItems = next
    try {
      w.save()
    } catch {
      w.progress.quickItems = previous
      return false
    }
    return true
  }
  function quick(index) {
    const name = quickSlots()[index]
    if (!w.bag[name]) return message('没有' + name + ' · 按 I 更换补给')
    eat(name)
  }
  function eat(name) {
    if (!Object.hasOwn(food, name) || !(w.bag[name] > 0)) return
    const stamina = Math.min(30, 100 - (w.combat?.endurance ?? 100))
    if (w.health >= 100 && !stamina) return message('生命与耐力已满')
    const healed = Math.min(100 - w.health, food[name])
    const count = w.bag[name]
    try {
      grant(0, { [name]: -1 })
    } catch {
      w.bag[name] = count
      return message('未能保存，未使用' + name)
    }
    w.health += healed
    if (stamina) w.combat.endurance += stamina
    message(name + '　生命 +' + Math.ceil(healed) + '　耐力 +' + Math.round(stamina))
  }
  function canMake([, , needs]) {
    return Object.entries(needs).every(([k, n]) => (w.bag[k] || 0) >= n)
  }
  function make(i) {
    const recipe = recipes[i]
    if (!recipe || !canMake(recipe)) return message('材料不足')
    const [name, qty, needs] = recipe
    if ((w.bag[name] || 0) + qty > 1000000) return message('物资已达上限')
    const delta = { [name]: qty }
    for (const [k, n] of Object.entries(needs)) delta[k] = -n
    grant(0, delta)
  }
  return { quick, quickSlots, assign, food, recipes, canMake, make, eat }
}
