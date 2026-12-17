import { controls } from './controls.js'
import { place, fit, circle } from '@niumaverse/gameplay/encounters.js'
import { visits, homes, street } from './quests/visits.js'
import { docks } from './transit/docks.js'
import { passenger } from './transit/passenger.js'
import { garage } from './garage/garage.js'
import { delivery } from './courier/delivery.js'
import { outings } from './activities.js'
import { journal, key } from './journal.js'
import { chestModel, sparkle } from './treasure.js'
import { ward } from './combat/ward.js'
import { shoreline } from './wildlife/shore.js'
import { photography } from './wildlife/camera.js'
import { angling } from './angling/angling.js'
import { visitors } from './riding/visitors.js'
import { school } from './riding/school.js'
import { hunting } from './hunt.js'
import { travel } from './travel.js'
import { castle, castleYaw } from './island.js'
import { companion } from './combat/companion.js'
import { team } from './party.js'
import { bellMark, relay } from './bells/relay.js'
import { practice } from './combat/practice.js'
import { combat } from './combat/combat.js'
import { targeting } from './target.js'
import { gathering } from './quarry/gather.js'
import { estate } from './home/estate.js'
import { guide } from './guide.js'
import { runs } from './runs.js'

export async function field(w, hunt, chapters, load, loadVault, riding, residents) {
  const book = journal(w, chapters),
    data = w.progress,
    sites = []
  w.distance = 4.8
  w.shoulder = 0.62
  w.markers = []
  const herd = hunting(w, hunt, book, load)
  const [
    paw,
    flag,
    lamp,
    arch,
    stone,
    horse,
    hoof,
    shard,
    standard,
    habitat,
    flowers,
    china,
    car,
    kart,
    ferry,
    cabin,
    rail,
    ...bells
  ] = await Promise.all(
    [
      'field_paw',
      'field_stable_pennant',
      'atlas_woodland_lantern',
      'atlas_cave_cistern_arch',
      'outing_runestone',
      'royal_horse',
      'field_hoof',
      'field_red_quartz',
      'outing_standard',
      'habitats',
      'outing_flowers',
      'outing_porcelain',
      'car',
      'kart',
      'atlas_lake_ferry',
      'atlas_frontier_gondola',
      'atlas_timber_rail',
      'field_coach_arch',
      'outing_bell_rail',
      'outing_bell',
    ].map(herd.model)
  )
  shoreline(w, habitat)
  const print = paw.clone()
  for (const [obj, h] of [
    [paw, 0.1],
    [flag, 3.2],
    [lamp, 1.55],
    [arch, 4.3],
  ])
    fit(obj, h)
  const put = (model, x, z) => place(w, model, x, z, w.elevation(x, z))
  function site(x, z, name, category, text, action, done = () => false, object) {
    const row = { x, z, name, category, text, action, done, object, offset: 1.55 }
    sites.push(row)
    w.markers.push(row)
  }
  let home = { x: castle[0], z: castle[1], yaw: castleYaw }
  for (const [id, [x, z]] of w.atlas.camps.entries()) {
    put(flag, x, z)
    put(lamp, x + 0.85, z)
    circle(w, x, z, 1.5, 0x78f8cc)
    site(
      x,
      z,
      ['风铃营地', '河谷营地', '赤岩营地', '群峰营地'][id],
      '营地',
      () => (data.camps[id] ? 'F　营地休整' : 'F　发现营地') + '　6 追踪',
      () => {
        home = { x, z: z + 1.55 }
        w.health = 100
        if (data.camps[id]) return book.message('已恢复生命')
        data.camps[id] = true
        book.grant(90)
        sparkle(w, w.player, 0x70ffcc)
      }
    )
  }
  for (const [id, [x, z]] of w.atlas.tracks.entries()) {
    const trace = put(paw, x, z),
      ring = circle(w, x, z, 1.03, 0xacf5ff)
    trace.visible = ring.visible = !data.tracks[id]
    site(
      x,
      z,
      '白石崖踪迹 ' + (id + 1),
      '踪迹',
      () => 'F　调查白石崖踪迹',
      () => {
        data.tracks[id] = true
        trace.visible = ring.visible = false
        book.grant(95)
      },
      () => !trace.visible,
      trace
    )
  }
  const chests = [0, 1, 2].map(chestModel)
  for (const [id, x, z, name, tier, guard, rewards] of hunt.chests) {
    const obj = put(chests[tier], x, z),
      lid = obj.children[0]
    const ring = circle(w, x, z, 1.35, [0x88d8ff, 0xffc768, 0xd098ff][tier])
    if (data.opened[id]) {
      lid.rotation.x = -1.12
      ring.visible = false
    }
    const locked = () =>
      guard !== -1 && !data.guards[id]
        ? tier === 2
          ? '先击败对应的世界首领'
          : '先击败宝箱守卫'
        : tier === 2 && !w.bag[key]
          ? '需要世界首领宝箱钥匙'
          : ''
    site(
      x,
      z,
      name,
      '宝箱',
      () => locked() || 'F　打开' + name,
      () => {
        if (locked()) return book.message(locked())
        data.opened[id] = true
        ring.visible = false
        book.grant([45, 85, 180][tier], tier === 2 ? { ...rewards, [key]: -1 } : rewards)
        sparkle(w, obj, tier === 2 ? 0xfcb5ff : 0xffdf7b)
      },
      () => !!data.opened[id],
      ring
    )
    w.ticks.push((_time, dt) => {
      if (data.opened[id]) lid.rotation.x = Math.max(-1.12, lid.rotation.x - 3.4 * dt)
    })
  }
  await Promise.all(
    hunt.resources.map(async ([id, x, z, item, count, file]) => {
      const obj = put(await herd.model(file), x, z)
      let collecting = false
      const update = () => {
        obj.visible = !(data.collected[id] > Date.now())
      }
      update()
      w.ticks.push(update)
      site(
        x,
        z,
        item,
        '采集',
        () => 'F　采集' + item,
        async () => {
          if (collecting) return
          collecting = true
          try {
            const result = w.session
              ? await w.session.gather(id, w.player.position)
              : { reward: { item, count, xp: 18, until: Date.now() + hunt.cooldown * 1000 } }
            if (!result.reward)
              return book.message(
                result.reason === 'cooldown' ? '物资还在恢复中' : '无法采集，请靠近后重试'
              )
            const r = result.reward
            data.collected[id] = r.until
            update()
            book.grant(r.xp, { [r.item]: r.count })
            sparkle(w, obj, 0x8effc0)
          } finally {
            collecting = false
          }
        },
        () => !obj.visible,
        obj
      )
    })
  )
  const [cx, cz] = w.atlas.camps[3]
  put(arch, cx - 15, cz)
  const court = runs(w, book, herd, loadVault)
  site(
    cx - 15,
    cz,
    '群峰巢穴',
    '营地',
    () => (book.level() < 20 ? '群峰巢穴　狩猎 Lv.20 开启' : 'F　选择副本'),
    court.open,
    court.active
  )
  const house = await estate(w, book, herd, site)
  w.gather = gathering(w, book)
  const targets = targeting(w)
  w.combat = combat(w, book, targets)
  w.controls = controls(w, targets, book)
  w.range = practice(w, book)
  w.pet = companion(w, book, hunt, herd)
  w.ward = ward(w, book, stone)
  w.markers.push(bellMark)
  const map = travel(
    w,
    () => [...w.ward.marks(), ...herd.trailMarks()],
    () => [
      ...w.rider.marks(),
      ...w.angling.marks,
      ...w.photos.marks,
      ...w.courier.marks(),
      ...w.garage.marks(),
      ...w.transit.stops,
      ...street,
      ...homes,
    ]
  )
  w.bells = relay(w, targets, map, bells)
  w.roomRules = (room) => team(w, room)
  w.rider = school(w, book, map, horse, hoof, print, shard, riding, standard)
  w.angling = await angling(w, book, map, herd.model)
  w.photos = photography(w, book, map, herd, await herd.model('outing_photo_frame'))
  docks(w, rail)
  if (riding?.steering) w.visitorRig = visitors(w, riding, { horse, kart, car, ferry, cabin })
  w.transit = passenger(w, book, ferry, cabin)
  w.garage = garage(w, book, map, car, kart, riding?.driver)
  w.courier = delivery(w, book, map, [flowers, china, car])
  w.visits = await visits(w, book, map, herd.model, residents)
  const activities = outings(w, map)
  function near() {
    let best = 2.7,
      target
    const p = w.player.position
    for (const s of sites) {
      const d = Math.hypot(p.x - s.x, p.z - s.z)
      if (d < best && !s.done()) {
        target = s
        best = d
      }
    }
    return target
  }
  w.openBook = (id) => {
    if (id === 'bag') return book.inventory()
    if (w.visits.inside) return w.commissions.panel()
    if (w.gather.active) w.gather.action('KeyL')
    book.details(court.open, () => guide(w, hunt, herd, map, court))
  }
  w.action = (k) => {
    if ((k === 'Minus' || k === 'NumpadSubtract') && !w.placing && !w.photos.active) {
      w.help?.()
      return true
    }
    if (k === 'KeyT' && w.gather.active) k = 'End'
    if (w.transit.action(k)) return true
    if (w.visits.action(k)) return true
    const race = w.rider.race
    if (
      k === 'KeyJ' &&
      !w.vault &&
      !w.placing &&
      !w.gather.active &&
      !w.photos.active &&
      !w.angling.active &&
      (race.active() || (race.marker.visible && race.canStart()))
    ) {
      race.panel()
      return true
    }
    if (w.courier.action(k)) return true
    if (w.photos.action(k)) return true
    if (w.angling.action(k)) return true
    if (w.bells.action(k)) return true
    if (w.rider.action(k)) return true
    if (k === 'KeyF' && w.ward.take()) return true
    if (court.active() && court.action(k)) return true
    if (!court.active() && w.gather.action(k)) return true
    if (!court.active() && house.action(k)) return true
    if (w.combat.press(k)) return true
    switch (k) {
      case 'KeyF':
        {
          if (w.range.take()) return true
          const site = near()
          const clue = herd.trailClue()
          if (site) site.action()
          else if (clue) herd.begin(clue.area)
          else {
            const message = w.woodland.cut()
            if (message) book.message(message)
          }
        }
        break
      case 'Digit0':
        if (!court.active()) book.message(w.woodland.plant())
        break
      case 'KeyG':
        book.message('请先按 P 加入同游房间')
        break
      case 'Digit6':
        herd.startHunt()
        break
      case 'Tab':
        if (w.combat.available()) targets.cycle()
        break
      case 'KeyM':
        map.open()
        break
      case 'KeyJ':
        if (!w.vault && !w.placing && !w.gather.active) activities()
        break
      case 'KeyL':
        w.openBook('quest')
        break
      case 'KeyI':
        w.openBook('bag')
        break
      case 'KeyU':
        book.inventory(true)
        break
      case 'KeyX':
      case 'KeyC':
        if (w.combat.available()) book.quick(k === 'KeyX' ? 0 : 1)
        break
      case 'Home':
        map.jump(home)
        break
      case 'End':
        map.jump({ x: castle[0], z: castle[1], yaw: castleYaw })
        break
      default:
        return false
    }
    return true
  }
  const prompt = () =>
    w.loadError
      ? '附近场景加载失败　End 返回城堡'
      : (w.transit.active && w.transit.prompt()) ||
        w.visits.prompt() ||
        (w.placing && house.prompt()) ||
        (w.photos.active && w.photos.prompt()) ||
        (w.angling.active && w.angling.prompt()) ||
        w.bells.prompt() ||
        w.ward.prompt() ||
        book.notice() ||
        w.gather.prompt() ||
        court.prompt() ||
        (w.rider.race.active() && w.rider.race.hint()) ||
        w.transit.prompt() ||
        w.courier.prompt() ||
        w.rider.prompt() ||
        w.photos.prompt() ||
        w.angling.prompt() ||
        w.range.prompt() ||
        herd.status() ||
        (!court.active() &&
          (near()?.text() || herd.trailClue()?.prompt || house.prompt() || w.woodland.prompt())) ||
        book.hint() + '　·　M 地图　F 交互　I 背包　F9 家园　J 庄园活动　F8 采建　0 种树'
  w.prompt = () => w.controls.describe(prompt())
}
