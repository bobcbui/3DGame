// [centre x,y,z, size x,y,z] shared by Rapier, radar and the server.
export const cover = []
for (const side of [-1, 1]) {
  for (const end of [-1, 1]) {
    cover.push(
      [side * 9, 1.45, end * 34, 7, 2.9, 5],
      [side * 29, 3, end * 21, 12, 6, 10],
      [side * 33, 1.45, end * 48, 13, 2.9, 5],
      [side * 46, 3, end * 36, 9, 6, 11],
      [side * 45, 1.45, end * 10, 6, 2.9, 12]
    )
  }
  cover.push([side * 19, 1.45, 0, 5, 2.9, 9], [side * 35, 3, 0, 8, 6, 9])
}
export const radius = 11
export const captureTime = 14
export const reload = 2.4
export const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n))
export const difference = (to, from) => Math.atan2(Math.sin(to - from), Math.cos(to - from))
export function turn(current, target, step) {
  return current + clamp(difference(target, current), -step, step)
}

export function shell(shooter, units, limit) {
  const dx = -Math.sin(shooter.aim),
    dz = -Math.cos(shooter.aim)
  let victim
  for (const u of units) {
    if (u === shooter || u.hp <= 0) continue
    const x = u.p.x - shooter.p.x,
      z = u.p.z - shooter.p.z
    const along = x * dx + z * dz,
      across = x * dz - z * dx
    if (along <= 0 || Math.abs(across) > 1.85) continue
    const distance = along - Math.sqrt(1.85 ** 2 - across ** 2)
    if (distance >= limit) continue
    limit = distance
    victim = u
  }
  return { victim, distance: limit }
}
export function damage(aim, hull) {
  const dot = Math.cos(aim - hull)
  return dot < -0.7 ? 30 : dot > 0.7 ? 55 : 40
}
export function control(units, current, dt) {
  const teams = new Set(
    units.filter((u) => u.hp > 0 && Math.hypot(u.p.x, u.p.z) <= radius).map((u) => u.team)
  )
  if (!teams.size) return Math.sign(current) * Math.max(0, Math.abs(current) - dt * 0.5)
  if (teams.size === 2) return current
  return clamp(current + (teams.has(1) ? 1 : -1) * dt, -captureTime, captureTime)
}
export function result(units, score) {
  if (units[0].hp <= 0) return '座车被击毁'
  if (!units.some((u) => u.hp > 0 && u.team === -1)) return '胜利 · 敌军全灭'
  if (score >= captureTime) return '胜利 · 据点已占领'
  if (score <= -captureTime) return '失守 · 敌军占领据点'
}
