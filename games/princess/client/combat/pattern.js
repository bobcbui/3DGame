import rules from '../../../../content/rules/patterns.json' with { type: 'json' }

const [JUMP, DASH, DIVE, SLAM, SPORE, RING, ROOT, TIDE, SUN, STORM, MOON, LAVA] = rules.names.map(
  (_, i) => i
)
const bites = [
  '受惊逃逸',
  '扑咬',
  '近身撕咬',
  '岩击',
  '冲撞',
  '扑咬',
  '撼地',
  '连续飞扑',
  '蛇吻蓄势',
  '霜翼旋风',
]

export function profile({ kind, size, tier }) {
  const move = rules.ids[kind]
  const range = rules.range[move] ?? { 6: 4.5, 7: 15.5, 8: 3.9, 9: 3.1 }[kind] ?? (kind >= 4 ? 2.7 : 1.7)
  const duration =
    move >= 0 ? 0.6 + 0.13 * tier + (move >= SPORE ? 0.26 : 0) : [6, 8].includes(kind) ? 0.85 : 0.47
  const stand =
    kind < 4 ? 1.44 : kind === 5 ? 2.16 : Math.min(range - 0.32, (move < 0 ? 1.25 : 1.3) + 0.53 * size)
  return {
    move,
    range,
    duration,
    stand,
    title: rules.names[move] ?? bites[kind],
    color: rules.colors[move] ?? (kind === 9 ? '8deaff' : 'ff9147'),
    leap: [0.56, 0.075, 0.38][move],
    retreat: [SPORE, RING, TIDE].includes(move) || kind === 8,
    circle: move === DIVE || move === MOON || kind === 9,
  }
}

// Freeze positions once. The visual projection and damage test read these same
// world-space discs, including safe cores and overlapping patches.
export function pattern(f, target, now) {
  const { kind, tier } = f,
    spec = f.spec ?? profile(f)
  const { move, range, duration, color } = spec
  const angry = (kind === 6 || (move >= 0 && tier === 2)) && f.health * 2 <= f.max
  const surge = !f.surge
  const size = angry ? 1.18 : 1
  const origin = f.obj.position.clone(),
    aim = target.clone()
  const dx = aim.x - origin.x,
    dz = aim.z - origin.z
  const distance = Math.hypot(dx, dz)
  const x = distance ? dx / distance : 0,
    z = distance ? dz / distance : -1
  const zones = []
  let title = spec.title
  function zone(center, radius, inner = 0, u = 0, v = 0) {
    zones.push({ x: center.x + u, z: center.z + v, radius, inner })
  }
  switch (move) {
    case JUMP:
    case DIVE:
      zone(aim, 1.42 + 0.19 * tier)
      break
    case DASH:
      for (let i = 1; i <= 5; i++) zone(origin, 1.06 + 0.14 * tier, 0, (dx * i) / 5, (dz * i) / 5)
      break
    case SLAM:
      zone(origin, 3.05 + 0.35 * tier)
      break
    case SPORE:
      zone(aim, 1.76 + 0.24 * tier)
      break
    case RING:
    case TIDE:
      if (distance < 1.9 || (surge && distance < 3.15 * size)) {
        zone(origin, 3.15 * size)
        if (move === RING) title = '近身震荡'
      } else zone(origin, move === RING ? 5.15 : 8.4, 1.83)
      break
    case ROOT:
      zone(aim, 2.18)
      for (let i = 0; i < 4; i++) {
        const a = i * Math.PI * 0.5 + (surge ? 0.78 : 0)
        zone(aim, 1.34 * size, 0, 3.1 * Math.cos(a), 3.1 * Math.sin(a))
      }
      break
    case SUN:
      for (let i = -2; i <= 2; i++) {
        const r = surge ? 3.1 : 5.92,
          c = Math.cos(i * 0.36) * r,
          s = Math.sin(i * 0.36) * r
        zone(origin, 2.36 * size, 0, x * c - z * s, z * c + x * s)
      }
      zone(aim, 1.42)
      break
    case STORM:
      for (let i = -2; i <= 2; i++)
        zone(aim, 1.63 * size, 0, (surge ? z : x) * i * 2.65, (surge ? -x : z) * i * 2.65)
      break
    case MOON:
      for (let i = -1; i <= 1; i++) {
        const s = i * 3.26,
          r = Math.abs(i) * (surge ? -1.77 : 1.77)
        zone(aim, 2.04 * size, 0, z * s + x * r, -x * s + z * r)
      }
      break
    case LAVA:
      zone(origin, 3.46 * size)
      for (let i = 0; i < 4; i++)
        zone(origin, size * (1.25 + i * 0.27), 0, (dx * (i + 1)) / 4, (dz * (i + 1)) / 4)
      break
    default:
      zone(origin, range + 0.35)
  }
  const base = move >= 0 ? 8 + tier * 6.5 : angry ? 36 : kind >= 4 ? 24 : 10
  const damage = Math.round(base * (1 + 0.018 * (f.level - 1)))
  return { title, color, origin, aim, zones, angry, surge, duration, at: now + duration, damage }
}

export function covers({ zones, aim }, p) {
  if (Math.abs(p.y - aim.y) > 3.6) return false
  for (const { x, z, radius, inner } of zones) {
    const d = Math.hypot(p.x - x, p.z - z)
    if (d <= radius && d >= inner) return true
  }
  return false
}
