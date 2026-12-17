import { roadDistance, tileId } from '../terrain.js'
import {
  props,
  parts,
  stands,
  inHall,
  level,
  castleY,
  isEdge,
  isFarm,
  limit,
} from '../../shared/home/catalog.mjs'

const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const heading = (r) => ({ x: Math.sin(r.yaw), z: Math.cos(r.yaw) })
export const ground = (w, x, z, upper = false) =>
  inHall(x, z, upper) || (Math.abs(x + 128) < 19 && z >= 216 && z <= 232)
    ? castleY + (upper ? level : 0)
    : w.elevation(x, z)
const raised = (p) => inHall(p.x, p.z, true) && p.y >= castleY + level - 0.23
const radius = (row) => props[row.id]?.[2] ?? 1.5
const grid = (x) => Math.round(x / 3) * 3
function closest(rows, point, reach) {
  let pick
  for (const r of rows) {
    const d = distance(point, r)
    if (d < reach) {
      pick = r
      reach = d
    }
  }
  return pick
}
export function aim(w, rows, { id, turn, original, range = 0 }) {
  const p = w.player.position
  const reach = (props[id] ? radius({ id }) + 1.9 : 3.6) + range
  const x = p.x - reach * Math.sin(w.yaw),
    z = p.z - reach * Math.cos(w.yaw)
  const row = { ...original, id, x, z, upper: false, stand: undefined }
  if (props[id]) {
    row.upper = raised(p)
    row.yaw = (original?.yaw ?? w.yaw) + (turn * Math.PI) / 12
    const stand = props[id][4]
    if (stand && !row.upper && Math.hypot(x - stands[stand], z + 2) < 1.8) {
      row.stand = stand
      row.x = stands[stand]
      row.z = -2
    }
    const base = rows.find(
      (r) => r.id === 'floor' && Math.max(Math.abs(x - r.x), Math.abs(z - r.z)) + radius(row) <= 1.5
    )
    row.y = (base?.y ?? ground(w, row.x, row.z, row.upper)) + (row.stand === 'trophy' ? 1 : 0.04)
  } else {
    row.x = grid(x)
    row.z = grid(z)
    row.yaw = (Math.round(w.yaw / (Math.PI / 2) + turn) * Math.PI) / 2
    const floors = rows.filter((r) => r.id === 'floor')
    if (isEdge(id) || id === 'roof') {
      const base = closest(floors, row, 2.2) ?? closest(floors, { x, z }, 2.5)
      if (base) {
        row.x = base.x
        row.z = base.z
        row.y = base.y
        if (isEdge(id)) {
          const normal = heading(row)
          row.x += Math.round(normal.x) * 1.5
          row.z += Math.round(normal.z) * 1.5
        }
      }
    } else {
      const next = closest(floors, row, 3.1)
      if (next) row.y = next.y
    }
    row.y ??= w.elevation(row.x, row.z) + 0.24
  }
  return row
}
export function support(row, base) {
  if (base.id !== 'floor' || Math.abs(base.y - row.y) > 0.1) return false
  const dx = Math.abs(row.x - base.x),
    dz = Math.abs(row.z - base.z)
  if (isEdge(row.id)) return Math.abs(dx + dz - 1.5) < 0.01 && Math.min(dx, dz) < 0.01
  return Math.max(dx, dz) + (props[row.id]?.[2] ?? 0) <= 1.501
}
export function removalError(rows, row) {
  if (row.ready || row.hen) return '请先收获作物或收回母鸡'
  if (
    row.id === 'floor' &&
    rows.some((r) => r !== row && support(r, row) && !rows.some((b) => b !== row && support(r, b)))
  )
    return '请先拆下地板上的构件和摆件'
  return ''
}
export function protectedArea(row, r) {
  const { x, z, upper } = row
  const near = (a, b, s) => Math.hypot(a - x, b - z) < s + r
  const u = -128 - x,
    v = 194 - z
  const box = (l, t, h, k, m) => u >= l - m && u <= h + m && v >= t - m && v <= k + m
  if (!upper && near(-117.6, 199.76, 0.75)) return '请给书房相框留出参观空间'
  if (!upper && near(-132.8, 198.9, 1.1)) return '请给客厅水族缸留出参观空间'
  if (near(-33, 30, 11)) return '请让开训练场'
  if (upper && !inHall(x, z, true)) return '请在二楼平层或阳台内摆放'
  if (box(3.5, -3.65, 6.1, 3.85, r + 0.22) || (Math.abs(v + 6) < r + 1 && Math.abs(u) < 2.7 + r))
    return '请给楼梯和通道留出空间'
  if ((upper && near(-128, 188, 2.4)) || (!upper && box(-14.95, 6, 14.95, 10.1, r + 0.34)))
    return '请给拱廊和阳台门留出空间'
  if (
    !upper &&
    [
      [-135.75, 195],
      [-120.25, 195],
      [-116.28, 193.1],
      [-128, 188],
      [-128, 216],
    ].some(([a, b]) => near(a, b, 1.67))
  )
    return '请给房门留出通道'
  if (
    inHall(x, z, upper) &&
    !box(-19, -22, 19, -6, -r - 0.32) &&
    !box(-15.6, -6, 15.6, 6, -r - 0.22) &&
    !(upper && box(-14.95, 6, 14.95, 10.1, -r - 0.2))
  )
    return '请与城堡石墙留出间距'
  if (z > 216 && z < 232 && Math.abs(x + 128) < 19) return '请给内庭商铺和花园留出通道'
  if (near(0, 28, 3) || near(-33, 30, 11) || near(8.5, 13, 1.2) || near(-142, 168, 1))
    return '请给公共设施和落点留出空间'
  if (!row.stand && Object.values(stands).some((a) => near(a, -2, 1.3))) return '请给展位留出空间'
  const t = Math.min(1, Math.max(0, ((x + 174) * 30 + (z - 123) * 33) / (30 ** 2 + 33 ** 2)))
  if (near(-174 + 30 * t, 123 + 33 * t, 2.72)) return '桥面和引道不可建造'
  return ''
}
export function validate(w, rows, row, original, ignore = []) {
  const { id, x, y, z, yaw, upper } = row,
    p = w.player.position
  const rest = rows.filter((r) => r !== original)
  if (rest.length >= limit) return '庄园摆件已达上限'
  if (!w.grounded || w.swim || w.vault) return '请在地面站稳后摆放'
  const r = radius(row),
    fitted = props[id],
    edge = isEdge(id),
    cap = id === 'roof'
  const gap = r + 0.3
  if (
    ![
      [-555, -560, 175, 78],
      [-191, 148, -67, 262],
      [-226, 38, -71, 141],
    ].some(([l, t, h, k]) => x >= l + gap && x <= h - gap && z >= t + gap && z <= k - gap)
  )
    return '请在湖畔庄园内建造'
  if (['arms', 'firearm'].includes(fitted?.[4]) && !row.stand) return '请前往装备收藏馆对应的展台'
  if (w.groundDB?.edited(x, z, r)) return '请先回填矿坑或移开方块'
  if (w.woodland?.rooted(x, z, r + 0.45)) return '请给树木留出生长空间'
  const error = protectedArea(row, r)
  if (error) return error
  if (!cap && !edge && distance(row, p) < r + 0.36) return '请与角色保持距离'
  if (edge) {
    const normal = heading(row)
    const dx = p.x - x,
      dz = p.z - z
    if (Math.abs(normal.x * dx + normal.z * dz) < 0.45 && Math.abs(dx * normal.z - dz * normal.x) < 1.8)
      return '请离开墙边'
  }
  const base = rest.find((b) => support(row, b))
  if ((edge || cap) && !base) return '请先对准已铺好的地板'
  if (parts[id] && (inHall(x, z, true) || roadDistance(w.roadTiles?.get(tileId(x, z)), x, z) < 3.2))
    return '请在屋外远离道路的空地拼建'
  if (!upper && !base && !row.stand && !inHall(x, z)) {
    const h = w.elevation(x, z)
    const [, water, , kind] = w.physics.compute.survey(x, z)
    if (h < 1.2 || (kind && water > h)) return '请找干燥的地面'
    for (let i = 0; i < 8; i++) {
      const a = (i * Math.PI) / 4
      const sample = w.elevation(x + Math.sin(a) * r, z + Math.cos(a) * r)
      if (Math.abs(sample - h) > 0.35 || (!fitted && (sample > y - 0.02 || sample < y - 0.62)))
        return '地面不够平整'
    }
  }
  for (const b of rest) {
    if (!!b.upper !== !!upper) continue
    const d = distance(row, b)
    if (fitted && props[b.id] && d < r + radius(b) + 0.3) return '这个位置已有摆件'
    if (!fitted && !props[b.id]) {
      if (
        d < 0.02 &&
        ((edge && isEdge(b.id)) ||
          (cap && b.id === 'roof') ||
          (!edge && !cap && (isFarm(b.id) || b.id === 'floor')))
      )
        return '这个位置已建造'
      if (!cap && !edge && isFarm(id) && isEdge(b.id) && d < 1.51) return '请给围栏留出空间'
    }
  }
  if (!row.stand) {
    const width = fitted ? r * 1.55 : edge ? 2.76 : 2.9
    const height = fitted ? fitted[3] : cap ? 0.14 : edge ? 2.68 : 1.04
    const extra = cap ? 2.84 : edge ? 0.07 : base ? 0.06 : 0.17
    if (!w.physics.vacant(x, y + height / 2 + extra, z, width, height, edge ? 0.13 : width, yaw, ignore))
      return '位置被建筑、树木或其他物品占用'
  }
  return ''
}
