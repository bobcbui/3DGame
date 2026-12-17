import {
  quayRoad,
  steward,
  pickup,
  wharf,
  titles,
  damage,
  onGravel,
  freshness,
  supplies,
} from '../../shared/courier/orders.mjs'
import { scenery } from './scenery.js'
import { kit } from '../journal.js'

const mark = ([x, z], name, note, offset = 1.65) => ({ x, z, category: '托运', name, note, offset })
const desk = {
  ...mark(steward, '管家安德', '按 F 交谈，领取马厩鲜花或车馆瓷器托运单'),
  offsetX: -1.17,
  yaw: -0.28,
  pitch: 0.13,
}
const port = mark(wharf, '码头收货处', '旅行车停在收货处旁，按 F 交货')
const arrows = ['↑', '↗', '→', '↘', '↓', '↙', '←', '↖']
export function delivery(w, book, map, [flowers, china, car], now = () => Date.now() / 1000) {
  const p = w.player.position
  const display = scenery(w, flowers, china, car)
  const destination = { flowers: w.atlas.camps[1], china: wharf }
  const data = () => w.progress.courier
  const current = () => data()?.order
  const loaded = () => current()?.stage === 'loaded'
  const driving = () => !!w.ride
  let quality = current()?.condition ?? 100,
    previous = 0,
    checkpoint = 0
  let lastX = p.x,
    lastZ = p.z
  const report = (text) => book.message(text)
  function commit(order, award) {
    const before = data()
    const records = { ...before?.records }
    const stock = w.bag[kit]
    if (award) {
      const kind = current().kind
      records[kind] = { ...award, count: (records[kind]?.count ?? 0) + 1 }
      if (award.kits) w.bag[kit] = (stock ?? 0) + award.kits
    }
    w.progress.courier = { order, records }
    try {
      w.save()
    } catch {
      if (before) w.progress.courier = before
      else delete w.progress.courier
      if (stock === undefined) delete w.bag[kit]
      else w.bag[kit] = stock
      report('托运记录未保存，请检查存储空间后重试')
      return false
    }
    display(order, quality)
    return true
  }
  if (loaded() && current().kind === 'china') {
    // On reload the player returns to the castle, never to a moving vehicle.
    const next = { ...current(), stage: 'pickup', started: 0 }
    if (!commit(next)) data().order = next
  }
  display(current(), quality)
  function objective() {
    const order = current()
    if (!order) return desk
    const flower = order.kind === 'flowers'
    if (!loaded())
      return mark(
        pickup[order.kind],
        flower ? '马厩取花处' : '车馆取货处',
        flower ? '骑上栗子后按 F 装载鲜花' : '按 F 领取旅行车并装箱',
        flower ? 2.3 : 2.65
      )
    return mark(
      destination[order.kind],
      flower ? '河谷营地收花处' : '码头收货处',
      '请带货前往。传送会将货物送回取货处。'
    )
  }
  function marks() {
    const rows = [desk]
    if (!loaded() || current().kind !== 'china') rows.push(port)
    if (current()) rows.unshift(objective())
    return rows
  }
  function accept(kind) {
    if (current() || !w.near(...steward, 4)) return
    quality = 100
    if (commit({ kind, stage: 'pickup', condition: 100, started: 0 })) map.open(objective())
  }
  function load() {
    const order = current()
    if (!order || loaded() || !w.near(...pickup[order.kind], 11)) return
    const flower = order.kind === 'flowers'
    if (flower && !w.rider.mounted) return report('骑上栗子再到马厩取花')
    if (!flower && w.rider.mounted) return report('请先下马，再领取旅行车')
    if (!flower && w.ride !== car && !w.garage.startFreight())
      return report('车馆取货处被挡住了，请先移开障碍物')
    if (!commit({ ...order, stage: 'loaded', started: now() })) {
      if (!flower) w.garage.release()
      return
    }
    lastX = p.x
    lastZ = p.z
    previous = checkpoint = 0
    report(flower ? '鲜花已装好　骑往河谷营地　Shift 加速' : '瓷器已装箱　沿货运道前往码头　空格刹车')
  }
  function clear(order) {
    if (order.kind === 'china') w.garage.release()
  }
  function discard(text = '托运已取消') {
    const order = current()
    if (order && commit(undefined)) {
      clear(order)
      report(text)
    }
  }
  function repack() {
    const order = current()
    const next = { ...order, stage: 'pickup', condition: quality, started: 0 }
    const saved = commit(next)
    // Even when storage is unavailable, never let a jump count as a delivery.
    if (!saved) {
      data().order = next
      display(next, quality)
    }
    clear(order)
    if (saved) report('货物已送回取货处')
  }
  function travel(x, z) {
    if (loaded() && Math.hypot(x - p.x, z - p.z) > 0.1) repack()
    w.garage.travel()
  }
  function deliver() {
    const order = current()
    if (!loaded() || !w.near(...destination[order.kind], 8)) return
    const flower = order.kind === 'flowers'
    if (flower ? !w.rider.mounted : !driving()) return report('请带着装货的坐骑或旅行车到收货处')
    if (flower) {
      quality = freshness(order.started, now())
      if (!quality) return discard('花束已萎蔫，管家可以重新备货')
    }
    const kits = supplies(quality)
    if (!commit(undefined, { quality: Math.round(quality), kits })) return
    clear(order)
    report('交货完成　品质 ' + Math.round(quality) + '%　收到 ' + kits + ' 份急救包')
  }
  function step(_time, dt) {
    if (!loaded() || w.visits?.inside) return
    const order = current()
    if (Math.hypot(lastX - p.x, lastZ - p.z) > 52) return repack()
    lastX = p.x
    lastZ = p.z
    if (order.kind === 'flowers') {
      quality = freshness(order.started, now())
      if (quality <= 0) discard('花束已萎蔫，管家可以重新备货')
      return
    }
    if (!driving()) return
    quality = Math.max(0, quality - damage(w.speed, previous, dt, onGravel(p.x, p.z)))
    previous = w.speed
    display(order, quality)
    checkpoint += dt
    if (checkpoint >= 2 && Math.abs(quality - order.condition) > 0.3) {
      checkpoint = 0
      commit({ ...order, condition: quality })
    }
  }
  w.ticks.push(step)
  function status() {
    if (!current()) return '拜访管家安德'
    const { x, z, name } = objective()
    const angle = Math.atan2(x - p.x, p.z - z) + w.yaw
    const arrow = arrows[((Math.round((angle * 4) / Math.PI) % 8) + 8) % 8]
    const text = !loaded()
      ? '管家托运'
      : current().kind === 'flowers'
        ? '花束新鲜度 ' + Math.round(quality) + '%'
        : '瓷器完好度 ' + Math.round(quality) + '%'
    return text + '　' + name + ' ' + arrow + ' ' + Math.round(Math.hypot(x - p.x, z - p.z)) + ' 米'
  }
  function panel() {
    const order = current(),
      actions = [],
      lines = []
    if (!order) {
      if (w.near(...steward, 4)) {
        for (const kind of ['flowers', 'china'])
          actions.push(['接取' + titles[kind] + '托运', () => accept(kind)])
      } else actions.push(['拜访管家安德', () => map.open(desk)])
    } else {
      if (!loaded()) {
        if (w.near(...pickup[order.kind], 11))
          actions.push([order.kind === 'flowers' ? '装载鲜花' : '领取旅行车并装箱', load])
        if (order.kind === 'flowers' && !w.rider.mounted)
          actions.push(['前往栗子身边', () => map.jump(w.rider.marks()[0])])
        actions.push(['标记取货处', () => map.open(objective())])
      } else {
        if (w.near(...destination[order.kind], 8)) actions.push(['向收货人交货', deliver])
        actions.push(['标记收货处', () => map.open(objective())])
      }
      actions.push(['退回托运货物', () => discard()])
      lines.push(['当前委托', status()])
    }
    if (driving() && w.rider?.race?.count?.()) actions.push(['庄园路线册', w.rider.race.panel])
    for (const kind of ['flowers', 'china']) {
      const row = data()?.records?.[kind]
      if (row)
        lines.push([
          titles[kind] + ' · 已送 ' + row.count + ' 单',
          '上次品质 ' + row.quality + '%　急救包 ×' + row.kits,
        ])
    }
    w.panel({
      title: '管家的托运单',
      body: '鲜花须骑栗子在 7 分钟内送到深林河谷。瓷器从车馆运至码头，可借用旅行车。急刹和高速驶过砂石便道会损坏瓷器。装货后传送会退回货物。',
      lines,
      actions,
    })
  }
  function interaction() {
    const order = current()
    if (
      loaded() &&
      w.near(...destination[order.kind], 7.5) &&
      (order.kind === 'flowers' ? w.rider.mounted : driving())
    )
      return ['交付货物', deliver]
    if (
      order &&
      !loaded() &&
      w.near(...pickup[order.kind], 5) &&
      (order.kind === 'flowers' ? w.rider.mounted : !w.rider.mounted)
    )
      return ['装载托运货物', load]
    if (driving())
      return [
        '停车下车',
        () => {
          if (Math.abs(w.speed) > 3) return report('请先停车')
          if (!w.garage.park()) return report('附近没有下车空间')
          previous = 0
          if (loaded()) commit({ ...current(), condition: quality })
        },
      ]
    if (w.rider.mounted) return
    if (w.near(...steward, 2.3)) return ['与管家安德交谈', panel]
    return w.garage.interaction()
  }
  const busy = () => w.vault || w.gather.active || w.placing || w.angling.active || w.photos.active
  function action(k) {
    if (busy()) return false
    if (k === 'KeyF') {
      const row = interaction()
      if (row) {
        row[1]()
        return true
      }
    }
    if (k === 'KeyJ' && (driving() || (w.rider.mounted && current() && !w.rider.race.active()))) {
      panel()
      return true
    }
    if (driving() && !['End', 'Home', 'KeyM', 'KeyI', 'KeyX'].includes(k)) return true
    return false
  }
  function prompt() {
    if (busy()) return ''
    const row = interaction()
    if (row && (!driving() || row[1] === deliver)) return 'F　' + row[0]
    if (driving())
      return (
        (current() ? status() : w.garage.hint() || w.garage.title()) +
        '　' +
        Math.round(Math.abs(w.speed) * 3.6) +
        ' km/h　空格 刹车　F 下车　J 托运'
      )
    if (current() && (w.rider.mounted || loaded())) return status() + '　J 托运'
    return ''
  }
  function guide() {
    if (!current()) return
    const path = loaded() ? (current().kind === 'flowers' ? w.valleyRoad : quayRoad) : null
    return { path, target: objective() }
  }
  return { action, prompt, status, marks, travel, panel, guide }
}
