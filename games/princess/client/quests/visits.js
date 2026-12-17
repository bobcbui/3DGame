import { Group, MathUtils } from 'three/webgpu'
import { avatar } from '@niumaverse/character/avatar.js'
import { validate } from '@niumaverse/character/record.js'
import { doors, hosts, names, speakers, ledger } from '../../shared/quests/ledger.mjs'
import { interior, rooms, base, furniture } from './interior.js'

export const street = speakers.map(([id, name, area, dialogue, x, height, z], i) => ({
  id,
  name,
  area,
  dialogue,
  x,
  height,
  z,
  category: '居民',
  yaw: i === 0 ? Math.PI : 0.18,
  offsetX: i === 0 ? 0.87 : -0.76,
  offset: i === 0 ? -1.65 : 1.65,
  note: 'F 与' + name + '交谈',
}))
export const homes = doors.map(([id, name, kind, x, height, z, yaw, width, index]) => ({
  id,
  name,
  kind,
  x,
  height,
  z,
  yaw,
  width,
  index,
  category: '住处',
  // Leave space on the cottage landing and beside the flower shop messenger.
  offsetX: (['阶畔小屋', '灯巷花店'].includes(name) ? 0.74 : 1.65) * Math.sin(yaw),
  offset: (['阶畔小屋', '灯巷花店'].includes(name) ? 0.74 : 1.65) * Math.cos(yaw),
  note: '按 F 推门，靠近' + names[index] + '后按 F 交谈',
}))
function actor(w, row, look) {
  let active = true,
    model,
    shadow,
    time = 0
  if (w.studio) {
    const c = validate(w.studio, look.gender, look)
    c.wardrobe = { ...look.wardrobe }
    avatar(w.studio, c, w.physics.compute)
      .then((npc) => {
        if (!active) return npc.dispose()
        model = npc
        model.group.name = row.name
        model.group.position.set(row.x, row.height, row.z)
        model.group.rotation.y = Math.PI + row.yaw
        model.pose(0.1, 0)
        w.scene.add(model.group)
        if (w.contactPatch) {
          shadow = w.contactPatch.clone()
          shadow.visible = true
          shadow.rotation.set(-Math.PI / 2, 0, 0)
          shadow.scale.setScalar(0.92)
          shadow.position.set(row.x, row.height + 0.025, row.z)
          w.scene.add(shadow)
        }
      })
      .catch((err) => {
        if (active) {
          console.error('居民装配失败', row.name, err)
        }
      })
  }
  return {
    tick(dt) {
      if (model && (time += dt) >= 0.08) {
        model.pose(time, 0)
        time = 0
      }
    },
    destroy() {
      active = false
      shadow?.removeFromParent()
      model?.dispose()
    },
  }
}
export function nearestHome(p, seen = {}, interact = false) {
  let best = interact ? 3.1 : Infinity,
    found
  for (const row of homes) {
    if (seen[row.id]) continue
    const dx = p.x - row.x,
      dz = p.z - row.z
    if (
      interact &&
      (Math.abs(p.y - row.height) > 2.1 || dx * Math.sin(row.yaw) + dz * Math.cos(row.yaw) < -0.3)
    )
      continue
    const d = interact ? Math.hypot(dx, dz) : Math.hypot(dx - row.offsetX, dz - row.offset)
    if (d < best) {
      best = d
      found = row
    }
  }
  return found
}
export async function visits(w, book, map, model, looks = {}) {
  const p = w.player.position,
    state = w.progress
  const assets = await Promise.all(furniture.map(model))
  const locals = new Map()
  let room, previous, host, door, transition, leaf
  const outside = () => previous?.p ?? p
  function destination(id) {
    const log = state.commissions
    const byName = (name) => w.markers.find((r) => r.name === name)
    switch (id) {
      case 'ride':
        return w.rider.marks()[0]
      case 'feed':
        return byName('马厩草料')
      case 'practice':
        return byName('训练场')
      case 'guest':
      case 'friends':
        return nearestHome(outside(), id === 'guest' ? log.visited : log.met)
      case 'courier':
        return street.find((row) => !log.contacts?.[row.id])
      case 'collector':
        return byName('标本展位')
      case 'camp':
        return w.markers.filter((r) => r.category === '营地').find((_, i) => !state.camps[i])
      case 'track':
        return w.markers.filter((r) => r.category === '踪迹').find((_, i) => !state.tracks[i])
      case 'chief':
        return (
          w.markers.find((r) => r.category === '世界首领' && r.name.includes('虎')) ??
          w.markers.find((r) => r.category === '世界首领')
        )
      default:
        return byName('风铃营地')
    }
  }
  const jobs = (w.commissions = ledger(w, book, destination, map))
  for (const s of street) w.physics.prop(s.x, s.height + 0.8, s.z, 0.45, 1.6, 0.45)
  function enter() {
    previous = {
      p: p.clone(),
      yaw: w.yaw,
      pitch: w.pitch,
      first: w.first,
      floor: w.floor,
      distance: w.distance,
      shoulder: w.shoulder,
    }
    w.vault = true
    w.floor = base
    w.physics.start(base)
    w.stream(0, 0)
    w.combat.reset()
    w.rider.finish()
    room = interior(w, door.kind, assets)
    host = actor(
      w,
      { name: names[door.index], x: 2, height: base + 0.02, z: 1.45, yaw: -0.66 },
      looks[door.id]
    )
    p.set(0, base + 0.05, 4.15)
    w.first = false
    w.yaw = -0.25
    w.pitch = 0.12
    w.distance = 2.25
    w.shoulder = 0.28
    w.vy = 0
    w.swim = false
    w.player.rotation.y = w.yaw
    if (jobs.record('visited', door.id)) book.message(door.name)
  }
  function leave(destroying = false) {
    if (!room) return
    host.destroy()
    room.destroy()
    room = host = null
    w.vault = false
    if (!destroying) {
      const { p: point, ...restore } = previous
      Object.assign(w, restore)
      w.physics.start(w.floor)
      p.copy(point)
      w.stream(p.x, p.z)
      w.player.rotation.y = w.yaw
      w.vy = 0
      w.keys.clear()
      book.message('已回到门外')
    }
    previous = door = null
  }
  function cross(entry) {
    if (entry) {
      door = entry
      leaf = new Group()
      const panel = assets[0].clone()
      const width = MathUtils.clamp(door.width, 1.18, 3.28)
      panel.position.set(-width * 0.5, 0, 0.22)
      panel.scale.set(width / 2.08, 0.84, 1)
      leaf.add(panel)
      leaf.position.set(door.x, door.height, door.z)
      leaf.rotation.y = door.yaw
      w.scene.add(leaf)
    }
    w.keys.clear()
    w.vy = 0
    transition = { elapsed: 0, entering: !!entry }
  }
  function nearby() {
    if (transition) return
    if (room) {
      if (w.near(0, 6.73, 2.45)) return ['F 推门回到街上', () => cross()]
      if (!room.opened && w.near(0, -1.35, 2.1)) return ['F 推开' + rooms[door.kind] + '的门', room.open]
      if (p.z > -1.35 && w.near(2, 1.45, 2.25))
        return [
          'F 交谈 · ' + names[door.index],
          () => {
            const [title, text] = hosts[door.kind]
            if (jobs.record('met', door.id))
              w.panel({
                title: title + ' · ' + names[door.index],
                body: '欢迎来到' + door.name + '。' + text,
                actions: [],
              })
          },
        ]
      return
    }
    if (
      w.vault ||
      w.ride ||
      w.rider.mounted ||
      w.swim ||
      w.gather.active ||
      w.placing ||
      w.photos.active ||
      w.angling.active
    )
      return
    const entry = nearestHome(p, {}, true)
    const reach = entry ? Math.min(2.22, Math.hypot(entry.x - p.x, entry.z - p.z)) : 2.22
    const contact = street.find((s) => w.near(s.x, s.z, reach) && Math.abs(s.height - p.y) < 2.1)
    if (contact)
      return [
        contact.note,
        () => {
          if (jobs.record('contacts', contact.id))
            w.panel({ title: contact.name + ' · ' + contact.area, body: contact.dialogue, actions: [] })
        },
      ]
    if (entry) return ['F 推门进入 · ' + entry.name, () => cross(entry)]
  }
  function action(k) {
    if (transition) return true
    if (k === 'KeyF') {
      const hit = nearby()
      if (hit) {
        hit[1]()
        return true
      }
    }
    if (room) {
      if (k === 'KeyL') jobs.panel()
      else if (k === 'KeyM') map.open()
      else if (k === 'End' || k === 'Home') leave()
      else if (k === 'Space' || k === 'KeyV') return false
      return true
    }
    return false
  }
  function tick(_time, dt) {
    if (transition) {
      w.keys.clear()
      const last = transition.elapsed
      const age = (transition.elapsed += dt)
      if (leaf) leaf.children[0].rotation.y = -Math.min(1.44, age * 3.1)
      if (last < 0.73 && age >= 0.73) {
        leaf?.removeFromParent()
        leaf = null
        if (transition.entering) enter()
        else leave()
      }
      if (age >= 1.04) transition = null
    }
    if (room) {
      room.tick(dt, transition && !transition.entering)
      host.tick(dt)
    }
    for (const s of street) {
      if (!w.vault && w.near(s.x, s.z, 46)) {
        if (!locals.has(s)) locals.set(s, actor(w, s, looks[s.id]))
        locals.get(s).tick(dt)
      } else if (locals.has(s)) {
        locals.get(s).destroy()
        locals.delete(s)
      }
    }
  }
  w.ticks.push(tick)
  w.clean.unshift(() => {
    leave(true)
    for (const npc of locals.values()) npc.destroy()
  })
  return {
    action,
    leave,
    outside,
    get inside() {
      return !!room
    },
    get crossing() {
      return !!transition
    },
    get fade() {
      const t = transition?.elapsed ?? 0
      return MathUtils.smoothstep(t, 0.38, 0.7) * (1 - MathUtils.smoothstep(t, 0.75, 1.04))
    },
    get speaker() {
      return room ? hosts[door.kind][0] + ' · ' + names[door.index] : ''
    },
    prompt() {
      return nearby()?.[0] ?? (room ? door.name + '　靠近住户按 F 交谈　L 委托　M 地图　End 出门' : '')
    },
  }
}
