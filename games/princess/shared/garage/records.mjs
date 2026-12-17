export const models = {
  rose: { name: '庄园卡丁车', color: '#ba5f52', cap: 26 },
  touring: { name: '峡谷旅行车', color: '#478772', cap: 30 },
  sprint: { name: '海岬竞速卡丁车', color: '#647bb5', cap: 34 },
}
export const paints = { 湖蓝: '#539baa', 蔷薇红: '#ba665a', 鼠尾草绿: '#8bab86', 象牙白: '#ded5bd' }
export const points = [
  [-42, -63],
  [-40, -175],
  [-70, -446],
  [-190, -494],
  [-385, -475],
  [-474, -382],
  [-474, -170],
  [-373, -92],
  [-262, -155],
  [-146, -113],
]
export const approach = [[-36, 7], [-46, 12], [-50, -27], points[0]]
export const gates = [0, 2, 4, 6, 8, 0].map((i) => points[i])
export const seconds = (ms) => (ms / 1000).toFixed(2)
const maxSamples = 4800
function timing(src) {
  if (
    !Number.isSafeInteger(src?.time) ||
    src.time <= 0 ||
    !Array.isArray(src.sectors) ||
    src.sectors.length !== 3 ||
    !src.sectors.every((n) => Number.isSafeInteger(n) && n >= 0) ||
    src.sectors.reduce((a, b) => a + b, 0) !== src.time
  )
    return
  return { time: src.time, sectors: [...src.sectors] }
}
export function oldGarage(s) {
  const data = { paints: {}, laps: {} }
  if (typeof s.vehicle === 'string' && Object.hasOwn(models, s.vehicle)) data.selected = s.vehicle
  if (typeof s.show_ghost === 'boolean') data.ghost = s.show_ghost
  if (Number.isSafeInteger(s.best_lap) && s.best_lap > 0) data.best = s.best_lap
  for (const id of Object.keys(models)) {
    const color = s.vehicle_paints?.[id]
    if (typeof color === 'string' && /^#[\da-f]{6}$/i.test(color)) data.paints[id] = color
    const src = s.vehicle_laps?.[id]
    const last = timing(src?.last)
    let best = timing(src?.best)
    if (!last && !best) continue
    if (last) {
      const path = src.last.path
      if (
        Array.isArray(path) &&
        path.length > 1 &&
        path.length <= maxSamples &&
        path.every(
          (v, i) =>
            Array.isArray(v) &&
            v.length === 5 &&
            v.every(Number.isFinite) &&
            Number.isSafeInteger(v[0]) &&
            v[0] >= 0 &&
            v[0] <= last.time &&
            (!i || v[0] > path[i - 1][0]) &&
            Math.abs(v[1]) < 40000 &&
            Math.abs(v[2]) < 5000 &&
            Math.abs(v[3]) < 40000
        )
      )
        last.path = path.map((v) => v.slice())
      if (!best || best.time > last.time) best = { time: last.time, sectors: last.sectors }
    }
    data.laps[id] = { best, last }
    data.best = Math.min(data.best ?? Infinity, best.time)
  }
  return data.best || data.selected || data.ghost !== undefined || Object.keys(data.paints).length
    ? data
    : undefined
}
export function mergeGarage(older, current = {}) {
  const data = {
    ...older,
    ...current,
    paints: { ...older.paints, ...current.paints },
    laps: { ...older.laps, ...current.laps },
  }
  if (older.best) data.best = Math.min(current.best ?? Infinity, older.best)
  for (const [id, lap] of Object.entries(older.laps)) {
    const recent = current.laps?.[id]
    if (recent && lap.best.time < recent.best.time) data.laps[id] = { ...recent, best: lap.best }
  }
  return data
}
export function recordLap(data, id, last) {
  const old = data.laps?.[id]?.best
  const best = old && old.time <= last.time ? old : { time: last.time, sectors: last.sectors }
  return {
    ...data,
    best: Math.min(data.best ?? Infinity, last.time),
    laps: { ...data.laps, [id]: { best, last } },
  }
}
export function recorder() {
  let interval = 100,
    path = []
  const sectors = []
  function sample(ms, p, yaw, finish = false) {
    if (finish) while (path.length && path.at(-1)[0] >= ms) path.pop()
    if (!finish && path.length && ms - path.at(-1)[0] < interval) return
    if (path.length >= maxSamples) {
      path = path.filter((_, i) => i % 2 === 0)
      interval *= 2
    }
    const round = (n) => Math.round(n * 100) / 100
    path.push([ms, round(p.x), round(p.y), round(p.z), Math.round(yaw * 1000) / 1000])
  }
  return {
    sample,
    sectors,
    finish(ms, p, yaw) {
      sample(ms, p, yaw, true)
      return { time: ms, sectors, path }
    },
  }
}
export function playback(path, obj) {
  let cursor = 0
  return (ms) => {
    obj.visible = ms <= path.at(-1)[0]
    if (!obj.visible) return
    while (cursor + 2 < path.length && ms > path[cursor + 1][0]) cursor++
    const a = path[cursor],
      b = path[cursor + 1]
    const t = Math.max(0, Math.min(1, (ms - a[0]) / (b[0] - a[0])))
    const pos = (i) => a[i] + (b[i] - a[i]) * t
    obj.position.set(pos(1), pos(2) + 0.055, pos(3))
    const delta = b[4] - a[4]
    obj.rotation.y = a[4] + Math.atan2(Math.sin(delta), Math.cos(delta)) * t
  }
}
