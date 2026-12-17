import { provisions } from './provisions.js'
export const key = '世界首领宝箱钥匙'
export const kit = '废墟急救包'
export function journal(w, chapters) {
  const state = w.progress
  for (const field of ['hunt', 'boss', 'dungeon', 'step', 'xp', 'crystals']) state[field] ??= 0
  for (const field of ['camps', 'tracks', 'opened', 'collected', 'beasts']) state[field] ??= {}
  state.credits ??= 4
  let alert = '',
    until = -1
  const message = (s) => {
    alert = s
    until = w.elapsed + 2.9
  }
  const level = () => Math.min(20, 1 + Math.floor(Math.sqrt(state.xp / 16)))
  const metric = (name) =>
    name === 'level'
      ? level()
      : typeof state[name] === 'object'
        ? Object.keys(state[name]).length
        : state[name]
  function grant(xp, items = {}) {
    const add = Math.min(Math.max(0, 5776 - state.xp), xp)
    state.xp += add
    for (const [item, n] of Object.entries(items)) {
      const amount = (w.bag[item] || 0) + n
      if (amount > 0) w.bag[item] = amount
      else delete w.bag[item]
    }
    w.reward(add)
    message(
      [
        add ? '狩猎经验 +' + add : '',
        ...Object.entries(items)
          .filter(([, n]) => n > 0)
          .map(([item, n]) => item + ' ×' + n),
      ]
        .filter(Boolean)
        .join('　')
    )
  }
  function claim() {
    const row = chapters[state.step]
    if (!row || metric(row[6]) < row[5]) return
    state.credits += row[8]
    state.crystals += row[9]
    state.step++
    grant(row[7])
    message('已完成「' + row[1] + '」　修习点 +' + row[8] + (row[9] ? '　星晶 +' + row[9] : ''))
  }
  function details(challenges, guide) {
    const actions = level() === 20 && challenges ? [['满级副本', challenges]] : []
    if (w.commissions) actions.push(['冒险委托', w.commissions.panel])
    if (guide) actions.push(['猎场图鉴', guide])
    if (w.photos) actions.push(['野生动物摄影手记', () => w.photos.panel()])
    if (w.bells) actions.push(['钟声接力', w.bells.panel])
    const row = chapters[state.step]
    const lines = [
      ['狩猎等级', 'Lv.' + level() + '　' + state.xp + ' / 5776'],
      ['修习点', state.credits],
      ['星晶', state.crystals],
    ]
    if (!row) return w.panel({ title: '回声的尽头', body: '六章主线已完成。', lines, actions })
    const score = metric(row[6])
    w.panel({
      title: row[2],
      body: row[3],
      lines: [
        [row[4], Math.min(score, row[5]) + ' / ' + row[5]],
        ['奖励', row[7] + ' 经验　' + row[8] + ' 修习点　' + row[9] + ' 星晶'],
        ...lines,
      ],
      actions: score >= row[5] ? [['领取奖励', claim], ...actions] : actions,
    })
  }
  function heal() {
    if (!w.bag[kit]) return message('没有急救包')
    if (w.health >= 100) return message('生命值已满')
    const amount = Math.min(100 - w.health, 45)
    w.health += amount
    grant(0, { [kit]: -1 })
    message('恢复生命 +' + Math.ceil(amount))
  }
  const supplies = provisions(w, grant, message)
  function inventory(craft = false) {
    w.panel({
      title: '旅行背包',
      supplies: { items: w.bag, bar: w.gather?.bar(), heal, craft: craft === true, ...supplies },
    })
  }
  function hint() {
    const job = w.commissions?.hint()
    if (job) return job
    const row = chapters[state.step]
    return row
      ? row[1] +
          '　' +
          (metric(row[6]) >= row[5] ? 'L 领取奖励' : metric(row[6]) + '/' + row[5] + '　L 主线')
      : '主线已完成'
  }
  return {
    grant,
    level,
    claim,
    quick: supplies.quick,
    quickSlots: supplies.quickSlots,
    heal,
    message,
    details,
    inventory,
    hint,
    notice: () => (w.elapsed < until ? alert : ''),
  }
}
