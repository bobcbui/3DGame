import * as T from 'three/webgpu'
import { tileId, roadDistance } from './terrain.js'
import { inHall } from '../shared/home/catalog.mjs'
import { protectedArea } from './home/plan.js'
import { supplies } from '../shared/quarry/items.mjs'
import { writeStock } from './home/inventory.js'

export const maturity = 180000
export const gateTrees = [
  [-137, 182, 0.96],
  [-142, 180, 1.12],
  [-120, 182, 1.08],
  [-115, 179, 0.87],
]
export const stemKey = (kind, x, z) => kind + ':' + Math.round(x * 100) + ':' + Math.round(z * 100)

export function timber(w, tiles, refresh) {
  const p = w.player.position
  const falling = new Map()
  w.progress.trees ??= { removed: {}, planted: {} }
  const forest = () => w.progress.trees
  function rooted(x, z, r) {
    for (const tile of tiles.values())
      for (const t of tile.stems ?? []) {
        if (Math.abs(t.x - x) < r && Math.hypot(t.x - x, t.z - z) < r) return true
      }
    return false
  }
  function closest() {
    if (w.vault || w.swim || !w.grounded || w.placing) return
    let candidate,
      dist = 3.35
    for (const tile of tiles.values())
      for (const t of tile.stems ?? []) {
        const x = t.x - p.x,
          z = t.z - p.z
        if (Math.abs(x) > dist || Math.abs(t.y - p.y) > 1.8) continue
        const d = Math.hypot(x, z)
        if (d < 0.01 || d >= dist || -x * Math.sin(w.yaw) - z * Math.cos(w.yaw) < d * 0.52) continue
        if (
          w.physics.distance({ x: p.x, y: p.y + 1, z: p.z }, { x: x / d, y: 0, z: z / d }, d) <
          d - t.scale * 0.74 - 0.25
        )
          continue
        candidate = t
        dist = d
      }
    return candidate
  }
  function fell(t, drop = false) {
    if (!t || t.young || !w.bag.斧头) return
    const { removed, planted } = forest()
    if (removed[t.key]) return
    const next = { removed, planted }
    const own = Object.hasOwn(planted, t.key)
    if (own) {
      next.planted = { ...planted }
      delete next.planted[t.key]
    } else next.removed = { ...removed, [t.key]: true }
    let seed = (w.progress.seed ?? 0) >>> 0
    for (const c of t.key) seed = Math.imul(seed ^ c.charCodeAt(0), 16777619) >>> 0
    const change = { 木材: T.MathUtils.clamp(Math.round(2.5 * t.scale), 2, 6) }
    if (seed / 4294967296 < 0.44) change.树苗 = 1
    if ((own || t.key.startsWith('oak:')) && (seed & 65535) / 65536 < 0.36) change.野果 = 1
    const extra = {}
    if (drop) {
      const earth = w.groundDB.earth()
      const added = ['wood', 'sapling', 'fruit']
        .filter((id) => change[supplies[id]])
        .map((item, i) => ({
          item,
          amount: change[supplies[item]],
          x: t.x + i * 0.32,
          y: t.y + 0.17,
          z: t.z,
        }))
      extra.earth = { ...earth, changed: true, drops: [...earth.drops, ...added] }
    }
    const error = writeStock(w, drop ? {} : change, 'trees', next, extra)
    if (error) return error
    const obj = new T.Group(),
      mesh = t.source.clone()
    if (t.stamp) mesh.scale.set(t.scale, t.stamp.basis[4], t.scale)
    else mesh.scale.multiplyScalar(t.scale)
    mesh.rotation.y = t.angle
    obj.position.set(t.x, t.y - 0.13, t.z)
    obj.add(mesh)
    w.scene.add(obj)
    falling.set(obj, { start: w.elapsed, axis: new T.Vector3(t.z - p.z, 0, p.x - t.x).normalize() })
    refresh(t.x, t.z)
    if (drop) return '靠近掉落物按 F 拾取'
    return Object.entries(change)
      .map(([k, n]) => k + ' ×' + n)
      .join('　')
  }
  function plant(point) {
    if (!w.bag.树苗) return '缺少树苗，可在水果店购买'
    if (!w.grounded || w.vault || w.swim || w.placing) return '请先在陆地站稳'
    const x = point?.x ?? Math.floor(p.x - 2.7 * Math.sin(w.yaw)) + 0.5,
      z = point?.z ?? Math.floor(p.z - 2.7 * Math.cos(w.yaw)) + 0.5
    const y = w.elevation(x, z)
    const [, water, , kind] = w.physics.compute.survey(x, z)
    if (
      x < w.bounds[0] ||
      x > w.bounds[1] ||
      z < w.bounds[2] ||
      z > w.bounds[3] ||
      y < 1.2 ||
      (kind && water > y - 0.4) ||
      Math.abs(y - p.y) > 1.6 ||
      Math.hypot(w.elevation(x + 1, z) - y, w.elevation(x, z + 1) - y) > 0.59
    )
      return '请在干燥平坦的草地种植'
    if (w.groundDB?.edited(x, z, 0.9)) return '请避开矿坑和方块'
    if (rooted(x, z, 3.2)) return '两棵树至少相隔 3.2 米'
    if (
      inHall(x, z, true) ||
      protectedArea({ x, z }, 1.4) ||
      roadDistance(w.roadTiles.get(tileId(x, z)), x, z) < 5 ||
      (w.home?.rows() ?? w.progress.home)?.some((r) => Math.hypot(x - r.x, z - r.z) < 2.5) ||
      w.markers.some((r) => Math.hypot(x - r.x, z - r.z) < (r.category === '营地' ? 25 : 2.5)) ||
      !w.physics.vacant(x, y + 1.95, z, 1.6, 2.8, 1.6)
    )
      return '种植时请避开建筑、道路和交互点'
    const key = stemKey('planted', x, z)
    const { removed, planted } = forest()
    const error = writeStock(w, { 树苗: -1 }, 'trees', {
      removed,
      planted: { ...planted, [key]: [x, z, Date.now()] },
    })
    if (error) return error
    refresh(x, z)
    return '已种下橡树　3 分钟后长成'
  }
  function prompt() {
    const t = closest()
    if (!t) return ''
    if (t.young)
      return '橡树生长中　' + Math.max(0, Math.ceil((t.born + maturity - Date.now()) / 1000)) + ' 秒'
    return w.bag.斧头 ? 'F　伐木　0　种树' : '需要斧头　I 背包制作'
  }
  let check = 0
  w.ticks.push((now) => {
    for (const [obj, { start, axis }] of falling) {
      const age = now - start
      obj.quaternion.setFromAxisAngle(axis, Math.min(1, age / 0.48) ** 2 * Math.PI * 0.46)
      if (age > 0.48) obj.scale.setScalar(Math.max(0.01, 1 - ((age - 0.48) / 0.22) ** 2))
      if (age > 0.7) {
        obj.removeFromParent()
        falling.delete(obj)
      }
    }
    if (now < check || w.vault) return
    check = now + 1
    const time = Date.now()
    for (const tile of tiles.values())
      for (const t of tile.stems ?? []) {
        if (!t.young) continue
        const age = time - t.born
        if (age >= maturity && Math.hypot(p.x - t.x, p.z - t.z) > 0.8) {
          refresh(t.x, t.z)
          break
        }
        t.young.scale.setScalar(0.19 + 0.81 * T.MathUtils.smoothstep(age, 0, maturity))
      }
  })
  w.clean.push(() => {
    for (const obj of falling.keys()) obj.removeFromParent()
    falling.clear()
  })
  return { rooted, prompt, plant, cut: () => fell(closest()), harvest: (t) => fell(t, true) }
}
