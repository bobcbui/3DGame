import data from '../../../../content/rules/visits.json' with { type: 'json' }
export const { jobs, doors, speakers, hosts, names } = data
const known = new Set(jobs.map(([id]) => id))
const addresses = new Set(doors.map(([id]) => id))
const contacts = new Set(speakers.map(([id]) => id))
const seen = (registry, raw) =>
  Object.fromEntries([...registry].filter((key) => raw?.[key] === true).map((key) => [key, true]))
export function oldLedger(raw) {
  const s = raw.settings ?? {}
  const paid = {}
  for (const id of known) if (Object.hasOwn(raw.awards ?? {}, 'commission/' + id)) paid[id] = true
  return {
    paid,
    visited: seen(addresses, s.addresses_visited),
    met: seen(addresses, s.residents_met),
    contacts: seen(contacts, s.town_contacts),
    ...(known.has(s.tracking) && !paid[s.tracking] ? { tracking: s.tracking } : {}),
    ...(typeof raw.player_id === 'string' && Object.hasOwn(raw.last_boss?.players ?? {}, raw.player_id)
      ? { chief: true }
      : {}),
  }
}
export function mergeLedger(state, old) {
  const local = state.commissions ?? {}
  const next = { ...old, ...local }
  for (const key of ['visited', 'met', 'contacts', 'paid']) next[key] = { ...old[key], ...local[key] }
  if (next.paid[next.tracking]) delete next.tracking
  state.commissions = next
}
export function count(state, id) {
  const log = state.commissions ?? {}
  switch (id) {
    case 'ride':
      return Number(!!state.riding?.ridden)
    case 'feed':
      return Number(!!state.riding?.fed)
    case 'practice':
      return [1, 2, 4].filter((b) => state.targets & b).length
    case 'guest':
      return Object.keys(log.visited ?? {}).length
    case 'friends':
      return Object.keys(log.met ?? {}).length
    case 'courier':
      return Object.keys(log.contacts ?? {}).length
    case 'camp':
      return Object.keys(state.camps ?? {}).length
    case 'track':
      return Object.keys(state.tracks ?? {}).length
    case 'collector':
      return Number(!!state.displayed || !!state.home?.some((r) => r.stand === 'trophy'))
    case 'chief':
      return Math.max(state.boss ?? 0, Number(!!log.chief))
    case 'first':
    case 'herds':
    case 'patrol':
      return state.hunt ?? 0
    default:
      return 0
  }
}
export function ledger(w, book, destination, map) {
  const state = w.progress
  const log = (state.commissions ??= {})
  const row = (id) => jobs.find((r) => r[0] === id)
  const ready = ([id, , , goal]) => !log.paid?.[id] && count(state, id) >= goal
  function record(field, id) {
    if (log[field]?.[id]) return true
    const old = log[field]
    log[field] = { ...old, [id]: true }
    try {
      w.save()
      return true
    } catch {
      log[field] = old
      book.message('未能记录拜访，请稍后再试')
      return false
    }
  }
  function claim(id) {
    const job = row(id)
    if (!job || !ready(job)) return false
    const [, name, , , xp, credits] = job
    const before = { xp: state.xp, credits: state.credits }
    const { paid, tracking } = log
    log.paid = { ...paid, [id]: true }
    if (tracking === id) delete log.tracking
    state.credits = Math.min(99999, state.credits + credits)
    try {
      book.grant(xp)
    } catch {
      Object.assign(state, before)
      Object.assign(log, { paid, tracking })
      book.message('奖励未写入，请重新领取')
      return false
    }
    book.message(
      '已领取「' +
        name +
        '」　经验 +' +
        (state.xp - before.xp) +
        '　修习点 +' +
        (state.credits - before.credits)
    )
    return true
  }
  function target() {
    const job = row(log.tracking)
    if (job && !log.paid?.[job[0]] && !ready(job)) return destination(job[0])
  }
  function track(id) {
    const before = log.tracking
    log.tracking = id
    try {
      w.save()
    } catch {
      log.tracking = before
      return book.message('追踪目标保存失败')
    }
    if (id) map.open(target())
  }
  function panel() {
    w.panel({
      title: '冒险委托',
      commissions: {
        level: book.level(),
        xp: state.xp,
        tracking: log.tracking,
        rows: jobs.map(([id, name, goal, total, xp, credits]) => ({
          id,
          name,
          goal,
          total,
          xp,
          credits,
          done: !!log.paid?.[id],
          value: Math.min(total, count(state, id)),
        })),
        claim,
        track,
        refresh: panel,
      },
    })
  }
  function hint() {
    const job = row(log.tracking)
    if (job && !log.paid?.[job[0]] && !ready(job))
      return job[2] + '　' + count(state, job[0]) + '/' + job[3] + '　L 委托'
    const reward = jobs.find(ready)
    return reward ? 'L 领取委托 · ' + reward[1] : ''
  }
  return { claim, record, panel, target, hint, track }
}
