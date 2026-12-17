import rules from '../../../content/rules/waves.json' with { type: 'json' }
const {
  TRAPS,
  ENEMIES,
  WAVES,
  RELAY_HEALTH,
  RELAY_STEPS,
  PATH,
  PADS,
  START_GOLD,
  DRAW_PRICE,
  ENERGY_LIMIT,
} = rules
const lengths = [0]
for (let i = 1; i < PATH.length; i++) {
  const [x, z] = PATH[i - 1],
    [u, v] = PATH[i]
  lengths.push(lengths.at(-1) + Math.hypot(x - u, z - v))
}
export function sample(distance) {
  for (let i = 1; i < PATH.length; i++)
    if (distance <= lengths[i]) {
      const [x, z] = PATH[i - 1],
        [u, v] = PATH[i],
        k = (distance - lengths[i - 1]) / (lengths[i] - lengths[i - 1])
      return [x + (u - x) * k, z + (v - z) * k]
    }
  return PATH.at(-1)
}
export function battle(random = Math.random) {
  const state = {
    gold: START_GOLD,
    energy: 0,
    wave: 1,
    relay: 0,
    hp: RELAY_STEPS.map(() => RELAY_HEALTH),
    pads: PADS.map(() => null),
    units: [],
    phase: 'ready',
    kills: 0,
  }
  const deck = []
  let serial = 0
  let spawn = 0,
    remaining = 0
  function draw() {
    if (!deck.length) {
      deck.push(...Object.keys(TRAPS))
      for (let i = deck.length - 1; i > 0; i--) {
        const n = Math.floor(random() * (i + 1))
        ;[deck[n], deck[i]] = [deck[i], deck[n]]
      }
    }
    if (!state.pads.some(Boolean) && deck.at(-1) === 'frost' && deck.length > 1) return deck.shift()
    return deck.pop()
  }
  function build(i, choice = 'draw') {
    if (!PADS[i] || !['ready', 'wave'].includes(state.phase)) return false
    const pad = state.pads[i]
    if (choice === 'sell' && pad) {
      state.gold += Math.round(pad.paid * 0.6)
      state.pads[i] = null
      return true
    }
    if (pad) {
      const price = pad.tier === 1 ? 80 : 125
      if (pad.tier >= 3 || state.gold < price) return false
      state.gold -= price
      pad.tier++
      pad.paid += price
      return true
    }
    const price = choice === 'draw' ? DRAW_PRICE : TRAPS[choice]?.cost
    if (!price || state.gold < price) return false
    let tier = 1
    if (choice === 'draw') {
      if (state.energy >= ENERGY_LIMIT) {
        tier = 2
        state.energy = 0
      } else state.energy = Math.min(ENERGY_LIMIT, state.energy + 3 + Math.floor(random() * 4))
      choice = draw()
    }
    state.gold -= price
    state.pads[i] = { kind: choice, tier, paid: price, wait: 0 }
    return true
  }
  function start() {
    if (state.phase !== 'ready') return
    state.phase = 'wave'
    spawn = 0.26
    remaining = 0
  }
  function targets(x, z, r) {
    return state.units
      .filter((u) => u.hp > 0 && Math.hypot(u.x - x, u.z - z) <= r)
      .sort((a, b) => b.distance - a.distance)
  }
  /** @param {number} dt
   * @param {(pad:number,unit:{x:number,z:number},color:number)=>void} [shot] */
  function tick(dt, shot = () => {}) {
    if (state.phase !== 'wave') return
    const sequence = WAVES[state.wave - 1]
    spawn -= dt
    if (spawn <= 0 && remaining < sequence.length) {
      const kind = sequence[remaining++]
      const spec = ENEMIES[kind]
      state.units.push({
        id: ++serial,
        kind,
        hp: Math.round(spec.hp * (1 + 0.105 * (state.wave - 1))),
        distance: 0,
        x: PATH[0][0],
        z: PATH[0][1],
        slow: 0,
      })
      spawn = Math.max(0.52, 1.02 - 0.09 * state.wave)
    }
    for (const unit of state.units) {
      unit.slow = Math.max(0, unit.slow - dt)
      const spec = ENEMIES[unit.kind]
      unit.distance += dt * spec.speed * (unit.slow > 0 ? 0.53 : 1)
      ;[unit.x, unit.z] = sample(unit.distance)
      if (unit.distance >= lengths[RELAY_STEPS[state.relay]]) {
        unit.hp = 0
        state.hp[state.relay] = Math.max(0, state.hp[state.relay] - spec.breach)
        if (!state.hp[state.relay] && ++state.relay === RELAY_STEPS.length) {
          state.phase = 'lost'
          return
        }
      }
    }
    state.pads.forEach((pad, i) => {
      if (!pad || (pad.wait -= dt) > 0) return
      const { kind, tier } = pad
      const spec = TRAPS[kind]
      let list = targets(...PADS[i], spec.reach + (tier - 1) * 0.68)
      if (!list.length) return
      pad.wait = spec.delay * 0.9 ** (tier - 1)
      shot(i, list[0], spec.color)
      if (kind === 'blast') list = targets(list[0].x, list[0].z, 2.75)
      if (kind === 'arc' || kind === 'bolt') list = list.slice(0, kind === 'arc' ? 3 : 1)
      list.forEach((u, j) => {
        if (kind === 'frost') u.slow = 1.25 + 0.2 * tier
        const e = ENEMIES[u.kind]
        u.hp -= Math.round(spec.damage * (1 + 0.56 * (tier - 1)) * (kind === 'arc' ? 0.76 ** j : e.armor))
        if (u.hp <= 0) {
          state.kills++
          state.gold += e.reward
        }
      })
    })
    state.units = state.units.filter((u) => u.hp > 0)
    if (remaining === sequence.length && !state.units.length) {
      if (state.wave === WAVES.length) state.phase = 'won'
      else {
        state.gold += 103 + state.wave * 27
        state.wave++
        state.phase = 'ready'
      }
    }
  }
  return { state, build, tick, start }
}
