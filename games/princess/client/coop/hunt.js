import { Vector3 } from 'three/webgpu'
import { enemies, disengage } from '../combat/foes.js'
import { surface } from '../terrain.js'
import course from '../../../../content/rules/course.json' with { type: 'json' }
import { actions, onFoot } from './actions.js'
import { mirror, encode, integer } from './frames.js'
import { spoils } from './rewards.js'

// A second rendering camera or a shift of the host's Zig navigation grid
// would evict their current tiles. Outside it, sample the same world survey
// and still sweep against any permanent Rapier colliders.
function simulation(w) {
  const elevation = (x, z) => (w.vault ? surface(w.physics.compute, x, z) : w.elevation(x, z))
  const local = (p) => !w.vault && p.distanceToSquared(w.player.position) < 100 ** 2
  const sight = (a, b) => w.physics.clear(a, b)
  const distant = {
    compute: { waypoint: (_, to) => to },
    clear: sight,
    distance: (...args) => w.physics.distance(...args),
    ground: (x, y, z, base) => w.physics.ground(x, y, z, base),
    move: (...args) => w.physics.move(...args),
  }
  return {
    player: { position: new Vector3() },
    enemies: [],
    elevation,
    sight,
    get elapsed() {
      return w.elapsed
    },
    floor: -130,
    physics: w.physics,
    focus(p) {
      this.physics = local(p) ? w.physics : distant
    },
  }
}

export function sharedHunt(w, room) {
  const herd = w.herd,
    state = w.progress,
    rewards = spoils(w, room)
  herd.reset()
  const view = simulation(w),
    active = view.enemies,
    fighters = []
  const combat = actions(w, room, view, settle)
  const engage = enemies(view, combat.hurt, () => fighters)
  const clearedSites = new Set()
  function shareGuards() {
    if (clearedSites.size) room.broadcast({ hunt: 'guards', sites: [...clearedSites] })
  }
  function openGuards(sites) {
    if (!Array.isArray(sites) || sites.length > herd.guards.size) return
    let changed = false
    for (const site of sites) {
      const guard = herd.guards.get(site)
      if (Number.isInteger(site) && site >= 0 && guard && !state.guards[guard]) {
        state.guards[guard] = true
        changed = true
      }
    }
    if (changed) w.save()
  }
  let rank = 1,
    wave = 0,
    away = 0,
    last = -1
  function settle(f) {
    f.simulated = false
    if (f.trail) f.dead = true
    else state.respawns[f.uid] = Date.now() + (f.boss ? 480000 : 120000)
    const cleared = herd.guards.has(f.site) && !herd.animals.some((o) => o.site === f.site && o.health > 0)
    if (cleared && !f.boss) {
      clearedSites.add(f.site)
      state.guards[herd.guards.get(f.site)] = true
      shareGuards()
    }
    rewards.settle(f, rank, cleared)
    if (!f.trail) w.save()
    f.contributors = f.contacts = null
  }
  function release() {
    w.ward.reset()
    herd.endHunt()
    away = 0
    wave++
  }
  function near(m, [x, z], range) {
    return Math.hypot(m.target.x - x, m.target.z - z) <= range
  }
  function begin(m, area) {
    if (!onFoot(m) || !integer(area, 0, 3)) return
    if (
      !near(m, herd.origins[area], 100) &&
      !near(m, w.atlas.camps[area], 10) &&
      ![1, 3].some((i) => near(m, course.trails[area][i], 7))
    )
      return
    if (herd.party.length) {
      if (
        herd.party.some((f) => !f.dead) &&
        [...room.members.values()].some((p) => onFoot(p) && near(p, herd.origins[herd.area], 120))
      )
        return
      release()
    }
    wave++
    rank = herd.book.level()
    herd.startPack(area, rank)
    for (const f of herd.party) f.wave = wave
  }
  function advance(dt, idle = false) {
    if (!room.hosting) return
    const members = []
    fighters.length = 0
    for (const m of room.members.values()) {
      if (!m.ready || m.mode === 'private') continue
      members.push(m)
      if (onFoot(m) && !(m.id === room.self && (idle || w.vault || w.health <= 0))) fighters.push(m)
    }
    if (herd.party.length) {
      away = members.some((m) => near(m, herd.origins[herd.area], 120)) ? 0 : away + dt
      if (away > 30 || herd.party.every((f) => f.dead)) release()
    }
    const now = Date.now()
    w.ward.expire()
    active.length = 0
    for (const f of herd.animals) {
      if (f.run) continue
      if (f.burning) combat.burn(f)
      if (
        f.dead ||
        clearedSites.has(f.site) ||
        state.respawns[f.uid] > now ||
        !members.some((m) => m.target.distanceToSquared(f.home) < 150 ** 2)
      ) {
        if (f.simulated && !f.shielded) {
          disengage(f)
          f.alert = false
          f.obj.position.copy(f.home)
        }
        f.simulated = false
        continue
      }
      if (f.health <= 0) {
        f.health = f.max
        f.alert = f.usedWard = f.shielded = false
        f.stagger = 0
        disengage(f)
        f.obj.position.copy(f.home)
      }
      f.simulated = true
      active.push(f)
    }
    w.encounters?.update(fighters, active)
    for (const f of active) {
      const p = f.obj.position
      let closest,
        d2 = 50 ** 2
      for (const m of fighters) {
        if (m.target.distanceToSquared(f.home) > 50 ** 2) continue
        const gap = p.distanceToSquared(m.target)
        if (gap < d2) {
          closest = m
          d2 = gap
        }
      }
      f.simMoving = false
      if (!closest) {
        if (!f.shielded) {
          if (f.alert) disengage(f)
          f.alert = false
          f.observation = ''
          f.drinking = false
          p.copy(f.home)
        }
        continue
      }
      const { x, z } = p
      view.player.position.copy(closest.target)
      view.focus(p)
      engage(f, Math.sqrt(d2), dt)
      f.simMoving = Math.abs(x - p.x) + Math.abs(z - p.z) > 0.0001
    }
  }
  function sync() {
    if (!room.hosting || room.members.size < 2 || w.elapsed - last < 0.09) return
    last = w.elapsed
    const dead = herd.party.reduce((bits, f, i) => (f.dead ? bits | (1 << i) : bits), 0)
    room.broadcast({
      hunt: 'frame',
      area: herd.area,
      rank,
      wave,
      dead,
      rows: active
        .filter((f) => f.simulated && f.health > 0 && (!f.trail || f.wave === wave))
        .map((f) => encode(f, w.elapsed)),
      ward: w.ward.snapshot(),
    })
  }
  const find = (msg) =>
    herd.animals.find((f) => !f.run && f.uid === msg.uid && (!f.trail || msg.wave === wave))
  function request(id, msg) {
    const m = room.members.get(id)
    if (!room.hosting || !m) return
    if (msg.hunt === 'ack') return rewards.ack(id, msg.stamp)
    if (msg.hunt === 'start') return begin(m, msg.area)
    if (msg.hunt === 'bloom' || msg.hunt === 'resonate') return combat.supportCast(m, msg)
    combat.accept(m, find(msg), msg)
  }
  function apply(msg) {
    if (room.hosting) return
    if (msg.hunt === 'heal') return combat.restore(msg.allies)
    if (msg.hunt === 'guards') return openGuards(msg.sites)
    if (msg.hunt === 'reward') return rewards.receive(msg)
    if (msg.hunt === 'report') return rewards.show(msg)
    if (msg.hunt === 'frame') {
      if (msg.wave >= wave && mirror(w, msg)) wave = msg.wave
      return
    }
    const f = find(msg)
    if (!f) return
    if (msg.hunt === 'impact') combat.replay(f, msg)
    if (
      msg.hunt === 'hurt' &&
      msg.to === room.self &&
      !w.vault &&
      w.health > 0 &&
      integer(msg.n, 1, 100) &&
      f.obj.position.distanceTo(w.player.position) < 50
    )
      w.combat.receive(msg.n, f)
  }
  const send = (hunt, f, details) =>
    room.request({ hunt, uid: f.uid, wave, rank: herd.book.level(), ...details })
  return {
    advance,
    sync,
    apply,
    request,
    get report() {
      return rewards.report
    },
    get wave() {
      return wave
    },
    visible: (f) => f.health > 0 && (room.hosting ? f.simulated : !!f.replica),
    animate(f, dt) {
      if (!room.hosting && f.replica) f.obj.position.lerp(f.replica, 1 - Math.exp(-dt * 22))
    },
    resonate: (weapon) => room.request({ hunt: 'resonate', weapon }),
    bloom: () => room.request({ hunt: 'bloom' }),
    begin: (area) => room.request({ hunt: 'start', area }),
    rune: (f, index) => send('rune', f, { index }),
    assist: (f, pet) => send('pet', f, { pet }),
    strike(f, weapon, slot) {
      const { arms, gear } = w.combat.store.current()
      const { level, stars } = arms[weapon]
      send('hit', f, { weapon, slot, level, stars, ring: gear.ring })
    },
    joined(id) {
      if (room.hosting) {
        last = -1
        rewards.joined(id)
        shareGuards()
      }
    },
    dropped: combat.drop,
    idle(dt) {
      if (!room.hosting || room.members.size < 2) return
      w.elapsed += dt
      advance(dt, true)
    },
    dispose() {
      w.encounters?.clear()
      herd.reset()
    },
  }
}
