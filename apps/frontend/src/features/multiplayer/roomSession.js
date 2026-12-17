import { connect } from '@niumaverse/networking/transport.js'
import { avatar } from '@niumaverse/character/avatar.js'
import { validate } from '@niumaverse/character/record.js'
import { Vector3 } from 'three/webgpu'

const modes = {
  walk: '步行',
  jump: '跳跃',
  swim: '游泳',
  private: '私人场景',
  horse: '骑马',
  kart: '卡丁车',
  car: '汽车',
  boat: '快艇',
  plane: '飞机',
  cabin: '索道',
  ferry: '渡轮',
}
function position(w) {
  if (w.vault || w.health <= 0) return [0, 0, 0, 0, 'private']
  const p = w.player.position
  const mode = w.transit?.active
    ? w.transit.mode
    : w.ride
      ? w.ride.userData.vehicle || 'car'
      : w.rider?.mounted
        ? 'horse'
        : w.swim
          ? 'swim'
          : w.grounded
            ? 'walk'
            : 'jump'
  const yaw = w.ride?.rotation.y ?? w.player.rotation.y
  return [p.x, p.y, p.z, yaw].map((n) => Math.round(n * 1000) / 1000).concat(mode)
}
function valid(w, row) {
  if (
    !Array.isArray(row) ||
    row.length !== 5 ||
    typeof row[4] !== 'string' ||
    !Object.hasOwn(modes, row[4]) ||
    !row.slice(0, 4).every(Number.isFinite)
  )
    return false
  const [x, y, z, yaw] = row,
    [x0, x1, z0, z1] = w.bounds
  return x >= x0 && x <= x1 && z >= z0 && z <= z1 && Math.abs(y) < 5000 && Math.abs(yaw) < 1e6
}
export function room(w) {
  let link,
    ticketKey,
    self = 0,
    status = 'solo',
    links = [],
    info = '',
    when = 0,
    subscribers = new Set(),
    last = 0,
    logic
  const online = document.body.dataset.online === 'true'
  const members = new Map(),
    limit = w.entry.room.capacity
  const badge = document.createElement('button')
  badge.id = 'room-badge'
  badge.onclick = () => w.panel({ title: online ? '在线同游' : '局域网同游', room: api })
  document.getElementById('hud').append(badge)
  function changed() {
    badge.textContent =
      (self ? '同游　' + members.size + ' / ' + limit : online ? '在线同游' : '局域网同游') + '　N'
    for (const f of subscribers) f()
  }
  function notify(text) {
    info = text
    when = performance.now() + 3300
    changed()
  }
  function drop(id) {
    const m = members.get(id)
    if (!m) return
    m.mount?.dispose()
    m.actor?.dispose()
    m.label?.remove()
    members.delete(id)
  }
  function leave(reason = '已返回单人游戏') {
    link?.stop()
    link = null
    logic?.dispose()
    logic = null
    for (const id of members.keys()) drop(id)
    self = 0
    status = 'solo'
    links = []
    notify(reason)
  }
  function add(id, look) {
    if (
      !Number.isSafeInteger(id) ||
      id < 1 ||
      !look ||
      !['female', 'male'].includes(look.gender) ||
      members.has(id) ||
      members.size >= limit
    )
      throw Error('invalid roster')
    const c = validate(w.studio, look.gender, look)
    const member = { id, c, name: c.name, target: new Vector3(), at: new Vector3(), speed: 0, ready: false }
    members.set(id, member)
    if (id === self) return
    const tag = document.createElement('span')
    tag.className = 'peer-label'
    tag.textContent = c.name + (id === 1 ? ' · 房主' : '')
    tag.hidden = true
    document.getElementById('hud').append(tag)
    member.label = tag
    avatar(w.studio, c, w.physics.compute)
      .then((actor) => {
        if (members.get(id) !== member) return actor.dispose()
        actor.group.visible = false
        member.actor = actor
        if (member.c !== c) updateOutfit(member, member.c.wardrobe)
        w.scene.add(actor.group)
        changed()
      })
      .catch(() => {
        if (members.get(id) === member) notify('队友造型加载失败')
      })
  }
  function updateOutfit(m, wardrobe) {
    m.c = validate(w.studio, m.c.gender, { ...m.c, wardrobe })
    m.actor?.dress(m.c.wardrobe).catch(() => notify('队友装备加载失败'))
  }
  function receive(packet) {
    try {
      const { kind, peer, value } = packet
      if (kind === 'end') return leave(packet.reason)
      if (kind === 'welcome') {
        if (status !== 'connecting') throw Error()
        self = peer
        if (self !== 1 && ticketKey && /^[0-9a-f]{32}$/.test(packet.ticket)) {
          try {
            sessionStorage.setItem(ticketKey, packet.ticket)
          } catch {}
        }
        for (const [id, look] of packet.roster) add(id, look)
        if (!members.has(1) || !members.has(self)) throw Error()
        status = self === 1 ? 'host' : 'guest'
        if (self === 1) links = packet.links
        logic = w.roomRules?.(api)
        sendPose()
        return notify(self === 1 ? '房间已创建' : '已加入房间')
      }
      if (!self) return
      if (kind === 'outfit' && w.id === 'princess' && peer !== self && members.has(peer)) {
        updateOutfit(members.get(peer), packet.wardrobe)
      } else if (kind === 'add') {
        add(peer, packet.look)
        sendPose()
        logic?.joined?.(peer)
        notify(members.get(peer).name + ' 已加入')
      } else if (kind === 'drop' && members.has(peer) && peer !== self) {
        const name = members.get(peer).name
        logic?.dropped?.(peer)
        drop(peer)
        notify(name + ' 已离开')
      } else if (kind === 'pose' && peer !== self && members.has(peer) && valid(w, value)) {
        const m = members.get(peer)
        m.target.fromArray(value)
        m.yaw = value[3]
        if (!m.ready || m.at.distanceToSquared(m.target) > 100 || m.mode !== value[4]) {
          m.at.copy(m.target)
          m.heading = m.yaw
          m.speed = 0
        }
        const update = m.mode !== value[4]
        m.mode = value[4]
        m.ready = true
        if (self === 1) logic?.pose?.(peer)
        if (update) changed()
      } else if (self === 1 && kind === 'request' && members.has(peer)) logic?.request?.(peer, value)
      else if (self !== 1 && kind === 'state' && peer === 1) logic?.apply?.(value)
    } catch (e) {
      console.warn('同游数据异常', e)
      leave('房间数据无效，请重新连接')
    }
  }
  function start(address) {
    if (status !== 'solo') return
    if (w.ride || w.rider?.mounted || w.transit?.active || w.vault) return notify('请在户外步行时连接房间')
    status = 'connecting'
    info = ''
    changed()
    const look = validate(w.studio, w.avatar.look.gender, w.avatar.look)
    try {
      ticketKey = address && 'return.' + w.id + '.' + (online ? address : address.split('#')[0])
      let ticket
      if (ticketKey)
        try {
          ticket = sessionStorage.getItem(ticketKey)
        } catch {}
      link = connect({ kind: address ? 'join' : 'host', address, game: w.id, look, ticket }, receive)
    } catch {
      leave('联机服务未启动')
    }
  }
  function sendPose() {
    if (!self) return
    const m = members.get(self),
      row = position(w)
    m.target.fromArray(row)
    if (m.mode !== row[4]) {
      m.mode = row[4]
      changed()
    }
    m.ready = true
    link?.send({ kind: 'pose', value: row })
  }
  function sync(paused = false) {
    if (!self) return
    const now = performance.now()
    if (now - last >= 50) {
      last = now
      sendPose()
      logic?.sync?.(paused)
    }
  }
  function tick(_, dt) {
    sync()
    if (!self) return
    const alpha = 1 - Math.exp(-dt * 19)
    for (const m of members.values()) {
      if (m.id === self || !m.actor || !m.ready) continue
      const group = m.actor.group
      const moving = m.target.distanceTo(m.at)
      m.speed += (Math.min(9, (moving * alpha) / Math.max(0.001, dt)) - m.speed) * alpha
      m.at.lerp(m.target, alpha)
      m.heading += Math.atan2(Math.sin(m.yaw - m.heading), Math.cos(m.yaw - m.heading)) * alpha
      const seated = logic?.seat?.(m.id)
      const distance = m.at.distanceToSquared(w.player.position)
      m.visible =
        !w.vault && m.mode !== 'private' && distance < 180 ** 2 && (!!seated || distance > 0.55 ** 2)
      group.visible = m.visible
      if (seated) {
        if (group.visible) w.sit(m.actor, seated.obj, seated.passenger, dt)
        continue
      }
      group.position.copy(m.at)
      group.rotation.set(0, m.heading, 0)
      if (
        m.visible &&
        w.visitorRig &&
        !m.mount &&
        ['kart', 'car', 'horse', 'cabin', 'ferry'].includes(m.mode)
      )
        m.mount = w.visitorRig(m)
      if (m.mount?.animate(dt)) continue
      if (group.visible) m.actor.pose(dt, m.speed, m.mode === 'jump', m.mode === 'swim')
    }
  }
  const project = new Vector3(),
    right = new Vector3()
  w.cameraUpdates.push((camera) => {
    for (const m of members.values()) {
      if (!m.label) continue
      const seat = logic?.seat?.(m.id)
      const pos = seat?.obj.position ?? m.at
      const near = m.visible && pos.distanceToSquared(w.player.position) < 55 ** 2
      if (near) {
        project.copy(pos)
        if (seat)
          project.addScaledVector(
            right.set(1, 0, 0).applyQuaternion(seat.obj.quaternion),
            seat.passenger ? 0.55 : -0.55
          )
        project.y += seat ? 2.3 : m.actor.eyeY + (m.mode === 'horse' ? 1.3 : 0.42)
        project.project(camera)
      }
      m.label.hidden =
        !near || Math.abs(project.x) > 0.96 || Math.abs(project.y) > 0.95 || Math.abs(project.z) > 1
      if (!m.label.hidden) {
        m.label.style.left = (project.x + 1) * 50 + '%'
        m.label.style.top = (1 - project.y) * 50 + '%'
      }
    }
  })
  const api = {
    members,
    limit,
    online,
    game: w.entry.name,
    get self() {
      return self
    },
    get hosting() {
      return self === 1
    },
    get connected() {
      return !!self
    },
    get passenger() {
      return !!logic?.seat?.(self)?.passenger
    },
    get message() {
      return performance.now() < when ? info : ''
    },
    snapshot() {
      return {
        status,
        info,
        links,
        report: logic?.report?.(),
        members: [...members.values()].map((m) => ({
          id: m.id,
          name: m.name,
          me: self === m.id,
          build: logic?.construction?.allowed(m.id),
          seat: logic?.seat?.(m.id)?.name ?? modes[m.mode] ?? '',
        })),
      }
    },
    subscribe(f) {
      subscribers.add(f)
      return () => subscribers.delete(f)
    },
    outfit() {
      if (self) link.send({ kind: 'outfit', wardrobe: w.avatar.look.wardrobe })
    },
    authorize(id, allowed) {
      if (self === 1) logic?.construction?.authorize(id, allowed)
    },
    direct(to, value) {
      if (self === 1 && members.has(to)) link.send({ kind: 'state', to, value })
    },
    broadcast: (value) => {
      if (self === 1) link.send({ kind: 'state', value })
    },
    request(value) {
      sendPose()
      if (self === 1) logic?.request?.(self, value)
      else if (self) link.send({ kind: 'request', value })
    },
    action: (k) => logic?.action?.(k) ?? false,
    step(dt) {
      logic?.step?.(dt)
      return !!logic?.seat?.(self)
    },
    idle(dt) {
      if (!self) return
      logic?.idle?.(dt)
      sync(true)
    },
    start,
    leave,
    notify,
    changed,
  }
  changed()
  w.ticks.push(tick)
  w.clean.push(() => {
    subscribers.clear()
    leave()
    badge.remove()
  })
  return api
}
