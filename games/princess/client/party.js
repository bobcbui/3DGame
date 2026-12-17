import { Vector3 } from 'three/webgpu'
import { timeSync } from './clock.ts'
import { exhibits } from './home/exhibits.ts'
import { sharedHunt } from './coop/hunt.js'
import { clue } from './riding/trail.js'

const lifetime = 45000
const within = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
function valid([left, right, top, bottom], p) {
  return (
    p &&
    Number.isFinite(p.x) &&
    Number.isFinite(p.z) &&
    p.x >= left &&
    p.x <= right &&
    p.z >= top &&
    p.z <= bottom
  )
}

// Follow the host simulation even if the renderer has unloaded the mesh.
export function waypoints(w, room, clock = () => performance.now()) {
  const active = new Map()
  let last = 0
  function send() {
    if (!room.hosting) return
    room.broadcast({
      marks: [...active].map(([id, m]) => [id, m.x, m.z, m.title, Math.max(0, m.end - clock())]),
    })
  }
  function accept(id, p) {
    const actor = room.members.get(id)
    if (!actor?.ready || actor.mode === 'private' || !valid(w.bounds, p)) return
    let { x, z } = p,
      title = '集合点',
      prey
    if (p.kind === 'prey') {
      prey = (w.herd?.animals ?? w.enemies).find(
        (f) => !f.run && f.uid === p.uid && f.health > 0 && (f.simulated || f.obj.visible)
      )
      if (!prey || within(actor.target, prey.obj.position) > 80) return
      ;({ x, z } = prey.obj.position)
      title = prey.name
    } else if (p.kind === 'trail') {
      const found = clue(p)
      if (!found) return
      ;[x, z] = found.point
      if (within(actor.target, { x, z }) > 85) return
      title = found.title
    } else if (p.kind !== 'point') return
    active.set(id, { x, z, title, prey, end: clock() + lifetime })
    send()
  }
  function sync() {
    const now = clock()
    if (now - last < 200) return
    last = now
    let update = false
    for (const [id, m] of active) {
      if (now >= m.end || !room.members.has(id) || (m.prey && m.prey.health <= 0)) {
        active.delete(id)
        update = true
      } else if ((m.prey?.simulated || m.prey?.obj.visible) && within(m, m.prey.obj.position) > 0.25) {
        m.x = m.prey.obj.position.x
        m.z = m.prey.obj.position.z
        update = true
      }
    }
    if (update) send()
  }
  function apply(rows) {
    if (!Array.isArray(rows) || rows.length > room.limit) return
    const next = new Map()
    for (const row of rows) {
      if (!Array.isArray(row) || row.length !== 5) return
      const [id, x, z, title, left] = row
      if (
        !room.members.has(id) ||
        !valid(w.bounds, { x, z }) ||
        typeof title !== 'string' ||
        title.length > 36 ||
        !Number.isFinite(left) ||
        left < 0 ||
        left > lifetime ||
        next.has(id)
      )
        return
      next.set(id, { x, z, title, end: clock() + left })
    }
    active.clear()
    for (const [id, m] of next) active.set(id, m)
  }
  function list() {
    const rows = []
    for (const [id, m] of active) {
      const owner = room.members.get(id)
      if (!owner || m.end <= clock()) continue
      rows.push({
        id,
        x: m.x,
        z: m.z,
        name: owner.name + ' · ' + m.title,
        category: '队伍标记',
        note: '剩余 ' + Math.ceil((m.end - clock()) / 1000) + ' 秒',
      })
    }
    return rows
  }
  function share({ x, z }, kind = 'point', uid) {
    if (!room.connected || w.vault || !valid(w.bounds, { x, z })) return
    room.request({ mark: { x, z, kind, uid } })
  }
  function action(k) {
    if (k !== 'KeyG' || w.vault) return false
    const f = w.target
    if (f?.uid && f.health > 0 && f.obj.visible) share(f.obj.position, 'prey', f.uid)
    else {
      const p = w.player.position
      const camera = w.partyView
      const q =
        camera && w.physics.pick(camera.position, camera.getWorldDirection(new Vector3()), 75)?.point
      const nearby = (pt, r) => {
        const c = clue(pt)
        return c && Math.hypot(pt.x - c.point[0], pt.z - c.point[1]) <= r
      }
      if (q && nearby(q, 4.5)) share(q, 'trail')
      else if (nearby(p, 7)) share(p, 'trail')
      else share(q ?? p)
    }
    return true
  }
  return {
    share,
    marked() {
      return w.enemies.find(
        (f) =>
          f.obj.visible &&
          f.health > 0 &&
          [...active.values()].some(
            (m) => m.end > clock() && m.title === f.name && within(f.obj.position, m) < 5
          )
      )
    },
    action,
    sync,
    apply,
    accept,
    list,
    send,
    drop(id) {
      if (active.delete(id)) send()
    },
  }
}

export function team(w, room) {
  const construction = w.home.online(room)
  const time = timeSync(w.clock, room)
  const bells = w.bells.online(room)
  const courses = w.rider.race.online(room)
  const gallery = (w.exhibits = exhibits(w, room))
  const hunt = (w.sharedHunt = sharedHunt(w, room))
  const marks = (w.party = waypoints(w, room))
  return {
    construction,
    action: marks.action,
    pose: courses.pose,
    report: () => hunt.report,
    idle: hunt.idle,
    sync() {
      hunt.sync()
      bells.sync()
      marks.sync()
      courses.sync()
      construction.sync()
      gallery.sync()
      time.sync()
    },
    apply(msg) {
      if (msg?.build) construction.apply(msg)
      else if (msg?.hour !== undefined) {
        time.apply(msg.hour)
        w.sunCycle.refresh()
      } else if (msg?.exhibit) gallery.apply(msg)
      else if (msg?.course) courses.apply(msg)
      else if (msg?.hunt) hunt.apply(msg)
      else if (msg?.marks) marks.apply(msg.marks)
      else bells.apply(msg)
    },
    request(id, msg) {
      if (msg?.build) construction.request(id, msg)
      else if (msg?.exhibit) gallery.request(id, msg)
      else if (msg?.course) courses.request(id, msg)
      else if (msg?.hunt) hunt.request(id, msg)
      else if (msg?.mark) marks.accept(id, msg.mark)
      else bells.request(id, msg)
    },
    joined(id) {
      construction.joined(id)
      time.joined()
      hunt.joined(id)
      bells.joined(id)
      marks.send()
    },
    dropped(id) {
      construction.dropped(id)
      courses.leave(id)
      hunt.dropped(id)
      bells.dropped(id)
      marks.drop(id)
    },
    dispose() {
      w.sharedHunt = null
      construction.dispose()
      time.dispose()
      w.sunCycle.refresh()
      gallery.dispose()
      w.exhibits = null
      courses.dispose()
      hunt.dispose()
      bells.dispose()
      w.party = null
    },
  }
}

export function partyLabels(w, hud) {
  const elements = new Map()
  const point = new Vector3()
  const readout = document.createElement('div')
  readout.id = 'party-marks'
  hud.append(readout)
  w.cameraUpdates.push((camera) => {
    w.partyView = camera
    const marks = (!w.vault && w.party?.list()) || []
    for (const [id, node] of elements)
      if (!marks.some((m) => m.id === id)) {
        node.remove()
        elements.delete(id)
      }
    const rows = []
    for (const m of marks) {
      let node = elements.get(m.id)
      if (!node) {
        node = document.createElement('span')
        node.className = 'peer-label rendezvous'
        elements.set(m.id, node)
        hud.append(node)
      }
      const distance = within(w.player.position, m)
      const text = m.name + '　' + Math.round(distance) + ' 米'
      rows.push(text)
      if (distance < 130) {
        const [, water, , wet] = w.physics.compute.survey(m.x, m.z)
        point
          .set(m.x, Math.max(w.elevation(m.x, m.z) + 2.7, wet ? water + 1.65 : -Infinity), m.z)
          .project(camera)
      }
      node.hidden =
        distance >= 130 || Math.abs(point.x) > 0.85 || Math.abs(point.y) > 0.94 || Math.abs(point.z) > 1
      if (!node.hidden) {
        if (node.textContent !== text) node.textContent = text
        node.style.left = (point.x + 1) * 50 + '%'
        node.style.top = (1 - point.y) * 50 + '%'
      }
    }
    const text = rows.join('\n')
    if (readout.textContent !== text) readout.textContent = text
  })
  w.clean.push(() => {
    readout.remove()
    for (const n of elements.values()) n.remove()
  })
}
