// In metres. The same IDs occur in the original inventory and the room layout.
export const props = {
  estate_sage_settee: ['鼠尾草布沙发', 'lakeside_settee', 0.95, 1.1],
  estate_writing_desk: ['胡桃木书桌', 'lakeside_desk', 0.84, 0.9],
  rosewatch_pavilion: ['观景亭', 'yunling_pavilion', 2.85, 2.75],
  rosewatch_stone_lamp: ['六角庭灯', 'yunling_stone_lamp', 0.25, 1.466],
  estate_antler_trophy: ['草原角鹿双角', 'lakeside_trophy', 0.38, 0.8, 'trophy'],
  estate_serpent_shed: ['溪蛇蜕鳞', 'field_serpent_shed', 0.4, 0.55, 'trophy'],
  estate_red_quartz: ['赤岩晶簇', 'field_red_quartz', 0.44, 0.72, 'trophy'],
  estate_peak_crystal: ['古岩核心', 'lakeside_core', 0.45, 1.1, 'trophy'],
  estate_sword: ['蔷薇长剑', 'royal_sword', 0.39, 1.16, 'arms'],
  estate_crystal_carbine: ['晶纹卡宾枪', 'relic_firefly_staff', 0.4, 0.52, 'firearm'],
}
export const stands = { trophy: 36, arms: 40, firearm: 32 }
export const parts = {
  floor: ['石基木地板', 4],
  wall: ['灰泥墙', 2],
  window: ['花格窗', 3],
  entrance: ['门洞', 2],
  roof: ['蓝瓦顶', 4],
  garden: ['菜畦', 2],
  coop: ['鸡舍', 5],
}
export const title = (id) => (props[id] ?? parts[id])[0]
export const limit = 200
export const level = 4.12
export const castleY = 16.535
export const isEdge = (id) => ['wall', 'window', 'entrance'].includes(id)
export const isFarm = (id) => id === 'garden' || id === 'coop'
export const inHall = (x, z, upper = false) => {
  const u = Math.abs(x + 128),
    v = 194 - z
  return (
    (u < 15.6 && Math.abs(v) <= 6) ||
    (u < 19 && v < -6 && v >= -22) ||
    (upper && u < 14.95 && v >= 6 && v < 10.1)
  )
}
export const plaque = (value) =>
  typeof value === 'string'
    ? Array.from(value.replace(/[\u0000-\u001f]/g, ' ').trim())
        .slice(0, 24)
        .join('')
    : ''
export function legacyHome(raw) {
  const records = []
  const owner = raw.player_id
  if (typeof owner === 'string' && /^[0-9a-f]{32}$/i.test(owner)) {
    for (const [key, row] of Object.entries(raw.placements ?? {})) {
      if (records.length >= limit) break
      if (!/^[0-9a-f]{32}$/i.test(key) || row?.owner !== owner || !Object.hasOwn(props, row.item)) continue
      let { x, z, yaw } = row
      const upper = row.upper === true
      if (![x, z, yaw].every(Number.isFinite)) continue
      // Older mainland saves use local castle coordinates, facing the other way.
      if (
        (upper ||
          ['客厅', '卧室', '衣帽间', '书房', '藏书大厅', '餐厅', '铁匠铺', '水果店', '内庭公园'].includes(
            row.room
          )) &&
        (inHall(-128 - x, 194 - z, upper) || (!upper && Math.abs(x) < 19 && z <= -22 && z >= -38))
      ) {
        x = -128 - x
        z = 194 - z
        yaw += Math.PI
      }
      if (x < -555 || x > 175 || z < -560 || z > 262 || (upper && !inHall(x, z, true))) continue
      const item = { id: row.item, x, z, yaw, upper }
      const stand = props[item.id][4]
      if (stand && !upper && Math.hypot(x - stands[stand], z + 2) < 0.6) item.stand = stand
      if (stand === 'trophy') {
        item.plaque = plaque(row.plaque ?? row.piece?.plaque)
        item.pattern = [1, 2].includes(row.piece?.pattern) ? row.piece.pattern : 0
      }
      records.push(item)
    }
  }
  const saved = raw.settings?.estate_crafting?.world?.home?.parts
  for (const row of Object.values(saved ?? {})) {
    if (records.length >= limit) break
    if (!row || !Object.hasOwn(parts, row.id)) continue
    const { x, y, z, id, turn } = row
    if (
      ![x, y, z, turn].every(Number.isFinite) ||
      !Number.isInteger(turn) ||
      Math.abs(y) > 1500 ||
      x < -38303 ||
      x > 19297 ||
      z < -21031 ||
      z > 17369
    )
      continue
    const item = { id, x, y, z, yaw: (turn * Math.PI) / 2 }
    if (isFarm(id)) {
      item.hen = id === 'coop' && row.hen === true
      item.ready =
        Number.isFinite(row.ready) && row.ready > 0
          ? Math.min(Date.now() + 60000, Math.round(row.ready * 1000))
          : 0
    }
    records.push(item)
  }
  return records
}
