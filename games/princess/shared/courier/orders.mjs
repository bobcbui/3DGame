export const steward = [8.5, 13]
export const wharf = [-1.5, 69]
export const pickup = { flowers: [14, -42.9], china: [-36, 8.7] }
export const shortcut = [[-22, 12], [-15, 31], [-10, 47], [-5, 61], wharf]
export const quayRoad = [[-36, 7], [-46, 12], [-45, 41], [-29, 55], [-11, 66], wharf]
// Keep the first turn outside the stable posts, then join the two
// original survey paths from the stables to the valley camp.
export function valleyRoad(roads, camp) {
  const track = roads.find((line) => line[0]?.[0] === 14 && line[0][1] === -42)
  const main = roads.find((line) => line[0]?.[0] === 0 && line[0][1] === -560)
  const end = main?.findIndex(([x, z]) => x === camp[0] && z === camp[1])
  if (!track || !(end >= 0)) return [pickup.flowers, camp]
  return [track[0], [9, -42], ...track.slice(1), ...main.slice(1, end + 1)]
}
export const titles = { flowers: '鲜花', china: '瓷器' }
const flowerLife = 420
export const freshness = (started, now) =>
  Math.max(0, Math.min(100, 100 * (1 - (now - started) / flowerLife)))
export const supplies = (q) => (q >= 80 ? 3 : q >= 45 ? 2 : q > 0 ? 1 : 0)
export function onGravel(x, z) {
  for (let i = 1; i < shortcut.length; i++) {
    const [a, b] = shortcut[i - 1],
      dx = shortcut[i][0] - a,
      dz = shortcut[i][1] - b
    const t = Math.min(1, Math.max(0, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz)))
    if ((x - a - t * dx) ** 2 + (z - b - t * dz) ** 2 <= 3.2 ** 2) return true
  }
  return false
}
export function damage(speed, previous, dt, rough) {
  const braking = Math.max(0, Math.abs(previous) - Math.abs(speed) - 13 * dt)
  const shaking = rough ? Math.max(0, Math.abs(speed) - 6.5) * dt * 0.65 : 0
  return braking * 1.2 + shaking
}
// Import only the two shipped contracts, never an old loan or a player's id.
export function oldOrders(settings, awards = {}) {
  const records = {}
  for (const key of Object.keys(titles)) {
    const row = settings.courier_records?.[key]
    if (
      Number.isSafeInteger(row?.count) &&
      row.count > 0 &&
      Number.isInteger(row.quality) &&
      row.quality >= 0 &&
      row.quality <= 100 &&
      Number.isInteger(row.kits) &&
      row.kits >= 0 &&
      row.kits <= 3
    )
      records[key] = { count: row.count, quality: row.quality, kits: row.kits }
  }
  const r = settings.steward_order
  let order
  if (
    r &&
    typeof r.kind === 'string' &&
    Object.hasOwn(titles, r.kind) &&
    ['loaded', 'pickup'].includes(r.stage) &&
    typeof r.id === 'string' &&
    r.id.length > 0 &&
    !awards?.['courier/' + r.id] &&
    Number.isFinite(r.condition) &&
    r.condition >= 0 &&
    r.condition <= 100
  ) {
    const loaded = r.kind === 'flowers' && r.stage === 'loaded'
    if (!loaded || (Number.isFinite(r.started) && r.started > 0 && r.started <= Date.now() / 1000))
      order = {
        kind: r.kind,
        stage: loaded ? 'loaded' : 'pickup',
        condition: r.condition,
        started: loaded ? r.started : 0,
      }
  }
  if (order || Object.keys(records).length) return { records, order }
}
