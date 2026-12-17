// Port of the district encounter table and six-second intermission.
const traits = {
  runner: ['疾奔感染者', 58, 4.15, 8, 1.35, 0.94, 0x82917a, 0x536b62, 0xd27c5c, 60],
  stone: ['装甲感染者', 150, 2.68, 15, 2, 1.12, 0x7b8270, 0x626c68, 0xd2ad67, 90],
  shaman: ['喷吐感染者', 94, 2.54, 13, 11, 1, 0x9b925e, 0x4d5d54, 0xa7d17a, 90],
  brute: ['重型感染者', 280, 2.18, 22, 2.45, 1.28, 0x887663, 0x654a4c, 0xe38d62, 120],
  sentinel: ['畸变巨尸', 680, 2.42, 24, 2.7, 1.72, 0x8b866a, 0x514f60, 0xd68d82, 300],
  titan: ['汐港巨型感染体', 1640, 2.04, 32, 3.2, 2.24, 0x8e7f68, 0x55434b, 0xf08c62, 600],
}
export function stats(kind, wave) {
  const [title, hp, speed, harm, reach, scale, skin, cloth, accent, points] = traits[kind]
  const boss = kind === 'sentinel' || kind === 'titan'
  const rank = boss ? 0 : Math.max(wave - 1, 0)
  const health = hp + rank * (kind === 'runner' ? 3 : 4)
  return {
    kind,
    title,
    health,
    maximum: health,
    speed: speed + Math.min(0.72, rank * 0.042),
    harm: harm + Math.floor(rank * 0.3),
    reach,
    scale,
    skin,
    cloth,
    accent,
    points,
    boss,
    phase: 1,
  }
}
export function waveKind(wave, index, random = Math.random) {
  if (!index && wave === 10) return 'sentinel'
  if (!index && wave === 20) return 'titan'
  if (wave >= 5 && random() < 0.1) return 'brute'
  if (wave >= 3 && random() < 0.2) return 'shaman'
  return wave > 1 && (index + wave) % Math.max(3, 6 - Math.floor(wave / 6)) === 0 ? 'stone' : 'runner'
}
export const waveCount = (wave) => 6 + wave * 2
export function phaseChange(foe) {
  if (!foe.boss || foe.health <= 0 || foe.phase >= 4 || foe.health / foe.maximum > 1 - foe.phase * 0.25)
    return 0
  foe.phase++
  if (foe.phase === 4) {
    foe.speed *= 1.5
    foe.harm = Math.round(foe.harm * 1.3)
    return 5
  }
  return 3
}
export function clearWave(w, wave) {
  const p = w.progress
  p.best = Math.max(p.best ?? 0, wave)
  const awards = (p.awards ??= [])
  const once = (key, items) => {
    if (awards.includes(key)) return
    awards.push(key)
    for (const [item, n] of Object.entries(items)) w.bag[item] = (w.bag[item] ?? 0) + n
  }
  if ([1, 5, 10, 15].includes(wave)) once('ruin_wave_' + wave, { 废墟急救包: 3, 六角庭灯: 1 })
  if ([5, 10].includes(wave))
    once('ruin_permit_' + wave, { [wave === 5 ? '轻机枪携行证' : '便携加特林携行证']: 1 })
  if (wave === 20) w.unlock('weapon_skin_ruins')
  w.health = Math.min(100, w.health + 20)
  w.save()
}
export function roundTimer() {
  const state = { wave: 0, rest: 6, spawned: 0, next: 0 }
  function start() {
    if (!state.rest) return
    state.wave++
    state.rest = 0
    state.spawned = 0
    state.next = 0.2
  }
  function tick(dt, living, ambient, spawn, clear) {
    if (state.rest) {
      if (state.rest <= dt) start()
      else state.rest -= dt
      return
    }
    const n = waveCount(state.wave)
    state.next -= dt
    if (
      state.spawned < n &&
      state.next <= 0 &&
      living + ambient < 14 + Math.floor(state.wave / 2) + (ambient ? 6 : 0)
    ) {
      spawn(waveKind(state.wave, state.spawned), (state.spawned + state.wave - 1) % 4)
      state.spawned++
      state.next = Math.max(0.74, 1.14 - state.wave * 0.021)
    } else if (!living && state.spawned === n) {
      clear(state.wave)
      state.rest = 6
    }
  }
  return { state, start, tick }
}
