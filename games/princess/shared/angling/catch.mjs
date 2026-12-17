export const species = ['金鳍湖鲫', '红斑溪鳟']
export const sites = ['游艇码头', '河谷石桥']
const limits = [
  [16, 32],
  [36, 70],
]
const round = (n) => Math.round(n * 10) / 10

// Keep only locally useful measurements. Old multiplayer names are private.
export function importCatch(settings) {
  const log = {}
  function fish(row) {
    const i = row?.species
    if (i !== 0 && i !== 1) return
    const [min, max] = limits[i]
    if (!Number.isFinite(row.length) || row.length < min || row.length > max) return
    return { species: i, length: round(row.length), site: sites[i] }
  }
  for (const i of [0, 1]) {
    const r = settings.fishing_log?.[i]
    const best = fish(r?.best)
    if (best?.species !== i || !Number.isSafeInteger(r.count) || r.count < 1 || r.count > 1e7) continue
    const last = fish(r.last)
    log[i] = { count: r.count, best, last: last?.species === i && last.length <= best.length ? last : best }
  }
  const shown = fish(settings.aquarium_fish)
  if (Object.keys(log).length || shown) return { log, shown }
}

export function record(previous, i, random = Math.random) {
  const [min, max] = limits[i]
  const last = { species: i, length: round(min + random() * (max - min)), site: sites[i], time: Date.now() }
  const old = previous?.log?.[i]
  const best = old?.best?.length >= last.length ? old.best : last
  return {
    log: { ...previous?.log, [i]: { count: (old?.count ?? 0) + 1, best, last } },
    shown: previous?.shown ?? last,
  }
}

export function cast(random = Math.random) {
  const phase = random() * Math.PI * 2
  let time = 1.2 + 1.6 * random(),
    elapsed = 0
  const state = {
    stage: 'waiting',
    tension: 0.32,
    remaining: 1,
    get seconds() {
      return Math.max(0, Math.ceil(time))
    },
    press,
    step,
  }
  function press() {
    if (state.stage !== 'bite') return
    state.stage = 'reeling'
    time = 28
  }
  function step(dt, holding) {
    time -= dt
    if (state.stage === 'waiting' && time <= 0) {
      state.stage = 'bite'
      time = 2.7
    } else if (state.stage === 'bite' && time <= 0) state.stage = 'miss'
    else if (state.stage === 'reeling') {
      elapsed += dt
      const pull = 0.5 + 0.5 * Math.sin(elapsed * 1.6 + phase)
      state.tension = Math.max(
        0,
        Math.min(1, state.tension + dt * (holding ? 0.095 + 0.51 * pull : -(0.28 + 0.15 * (1 - pull))))
      )
      state.remaining = Math.max(0, Math.min(1, state.remaining + dt * (holding ? -0.21 : 0.035)))
      if (state.tension >= 0.99 || time <= 0) state.stage = 'lost'
      else if (state.remaining <= 0.001) state.stage = 'caught'
    }
    return state.stage
  }
  return state
}
