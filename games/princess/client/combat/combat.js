import { direction } from '../bindings.mjs'
import { Vector3 } from 'three/webgpu'
import { enemies } from './foes.js'
import { aim } from './aim.js'
import rules from '../../../../content/rules/combat.json' with { type: 'json' }
import { armory, keys, support } from '../../shared/combat/loadout.mjs'

const bindings = keys.map((key) => (isNaN(+key) ? 'Key' : 'Digit') + key)
const movement = { KeyW: [0, -1], KeyS: [0, 1], KeyA: [-1, 0], KeyD: [1, 0] }
const directions = { ArrowUp: 'KeyW', ArrowDown: 'KeyS', ArrowLeft: 'KeyA', ArrowRight: 'KeyD' }
const up = new Vector3(0, 1, 0)
const slash = ['slash', 'rising_slash', 'finishing_slash']
const walk = (w, x, z) => new Vector3(x, 0, z).applyAxisAngle(up, w.yaw)
export function wound(f, now, n, fire, burn, raise) {
  const before = f.health
  if (f.exposed > now && !burn) n = Math.round(n * 1.5)
  f.health = Math.max(0, before - n)
  if (f.kind === 6 && !f.run && !f.usedWard && f.health * 2 <= f.max) {
    f.health = Math.ceil(f.max * 0.5)
    raise(f)
  }
  n = before - f.health
  if (!f.health) f.burning = null
  else if (fire && !f.shielded)
    f.burning = { time: now + 1, left: 3, damage: Math.max(1, Math.round(0.12 * n)) }
  return n
}
export function combat(w, book, targets) {
  const store = armory(w, book),
    current = store.current
  const expiry = rules.ids.map(() => new Float64Array(13)),
    shared = new Float64Array(13)
  const equipped = () => current().equipped
  const entry = (slot) => rules.skills[equipped()][slot]
  const timer = (slot) => (support(slot) ? shared : expiry[equipped()])
  const left = (slot) => Math.max(0, timer(slot)[slot] - w.elapsed)
  const available = () =>
    !w.visits?.inside &&
    !w.visits?.crossing &&
    !w.transit?.active &&
    !w.ride &&
    !w.rider?.mounted &&
    !w.angling?.active &&
    !w.photos?.active &&
    !w.swim &&
    !w.gather?.active &&
    !w.placing &&
    w.health > 0
  let chain = 0,
    chainEnd = 0,
    recovery = 0,
    readied = 0,
    turnUntil = 0,
    angle = 0,
    step = null
  let held, queued, lastTap
  const buffs = { guard: 0, haste: 0, resonance: 0 }
  const active = (name) => buffs[name] > w.elapsed
  const sustain = (name, duration) => {
    buffs[name] = Math.max(buffs[name], w.elapsed + duration)
  }
  function cancel() {
    held = queued = lastTap = null
    game.preview = null
    targets.stop()
  }
  function reset() {
    cancel()
    w.pet?.forget()
    if (w.practice) w.practice = []
    targets.clear()
    step = null
    readied = turnUntil = chain = 0
    game.clip = null
    game.clearEffects?.()
  }
  function motion(direction, speed, seconds, evade) {
    step = { direction, speed, remaining: seconds, evade }
    turnUntil = Math.max(turnUntil, w.elapsed + seconds)
  }
  function dodge(dir) {
    if (!available() || !w.grounded || step || game.endurance < store.stats.dodge_cost) return
    game.endurance -= store.stats.dodge_cost
    cancel()
    angle = Math.atan2(-dir.x, -dir.z)
    motion(dir, 12.8, 0.27, true)
    game.clip = { name: 'dodge', start: w.elapsed }
    game.effect?.({ move: 'dodge', origin: w.player.position.clone(), heading: dir })
  }
  // Apply the motion before Rapier moves the capsule, including the last partial substep.
  function steer(v, dt) {
    if (!available()) step = null
    if (!w.crouched && active('haste') && available() && v.lengthSq()) v.setLength(8.5)
    const used = step ? Math.min(step.remaining, dt) : 0
    game.endurance = Math.min(100, game.endurance + (dt - (step?.evade ? used : 0)) * store.stats.regen)
    if (step) {
      v.copy(step.direction).multiplyScalar((step.speed * used) / dt)
      step.remaining -= used
      if (step.remaining <= 0) step = null
    }
    if (turnUntil > w.elapsed && available()) {
      const rot = w.player.rotation
      const diff = angle - rot.y
      rot.y += Math.atan2(Math.sin(diff), Math.cos(diff)) * Math.min(1, dt * 34)
      return true
    }
    return false
  }
  function restore(base) {
    const n = Math.min(100 - w.health, Math.round((base * (100 + store.stats.healing_pct)) / 100))
    if (n > 0) {
      w.health += n
      game.number?.(w.player.position, n, 'heal')
    }
  }
  function receive(base, source) {
    if (w.health <= 0) return
    const n = Math.round((base * (100 - store.stats.reduction_pct)) / 100)
    const taken = step?.evade ? 0 : active('guard') ? Math.round(n * 0.35) : n
    w.health = Math.max(0, w.health - taken)
    readied = w.elapsed + 5
    if (taken) w.pet?.engage(source)
    game.number?.(w.player.position, taken, 'hurt')
  }
  const engage = enemies(w, receive)
  function hit(f, n, fire = false, burn = false, delay = 0) {
    if (f.shielded || f.health <= 0 || !f.obj.visible) return
    if (f.practice) return w.range.strike(f, delay)
    n = wound(f, w.elapsed, n, fire, burn, () => {
      w.ward.raise(f)
      targets.clear()
    })
    w.onPulse(f)
    game.number?.(f.obj.position, n, burn ? 'burn' : 'hit', delay)
    if (!f.health) {
      f.obj.visible = false
      w.defeated(f)
    }
  }
  function pitch(slot, focus = w.target, fixed) {
    const third = equipped() === 0 && slot === 0 && chain === 2 && chainEnd > w.elapsed
    return aim(w, entry(slot), focus, third, active('resonance'), fixed)
  }
  function cast(slot, locked, fixed) {
    if (!available() || left(slot) > 0 || step?.evade) return false
    const skill = entry(slot),
      weapon = equipped(),
      now = w.elapsed
    if (support(slot)) {
      if (slot === 5) {
        if (w.health >= 100) {
          book.message('生命值已满')
          return false
        }
        restore(45)
      }
      if (slot === 6) sustain('haste', 7)
      if (slot === 7) sustain('guard', 4)
      if (slot === 8) game.endurance = 100
      if (slot === 9) {
        sustain('resonance', 8)
        expiry[weapon].fill(0)
        if (!w.vault) w.sharedHunt?.resonate(weapon)
      }
      shared[slot] = now + skill.time
      readied = now + 5
      game.effect?.({ move: 'support', slot, origin: w.player.position.clone() })
      return true
    }
    if (recovery > now) return false
    const zone = pitch(slot, locked ?? w.target, fixed)
    if (locked && !zone.focus && !zone.manual) return false
    if (!zone.allowed) {
      book.message('落点被遮挡')
      return false
    }
    const { heading, point, origin, hits } = zone
    const gap = Math.hypot(point.x - origin.x, point.z - origin.z)
    angle = Math.atan2(-heading.x, -heading.z)
    turnUntil = now + 0.34
    readied = now + 5
    recovery = now + 0.27
    expiry[weapon][slot] = now + skill.time
    if (weapon === 0 && slot === 0) {
      chain = chainEnd > now ? (chain % 3) + 1 : 1
      chainEnd = now + 1.05
    } else chain = 0
    let move
    if (weapon === 0) {
      move = slot === 0 ? slash[chain - 1] : [1, 12].includes(slot) ? 'thrust' : 'heavy'
      if (slot === 1 && gap > 1.5)
        motion(heading, 12, Math.min(0.38, Math.max(0.14, (gap - 1.35) / 12)), false)
      if (slot === 3 || slot === 11) sustain('guard', slot === 3 ? 2 : 3)
      if (slot === 12) motion(heading, 13, Math.min(0.42, gap / 13), true)
    } else if (weapon === 1) {
      move = slot === 4 ? 'stars' : 'cast'
      if (slot === 2 || slot === 11) restore(slot === 2 ? 16 : 22)
      if (slot === 11 && !w.vault) w.sharedHunt?.bloom()
    } else {
      move = 'bow_release'
      if (slot === 2) motion(heading.clone().negate(), 8, 0.25, true)
    }
    const fire = rules.fire[weapon] === slot
    const damage = store.damage(skill.base)
    const delay = game.effect?.({ ...zone, weapon, slot, move, fire }) ?? 0
    game.clip = { name: move, start: now }
    // A wide cast can touch several plates. Count only the first contact in a relay.
    const relay = w.bells?.active()
    let played = false
    for (const f of hits) {
      if (relay && f.practice) {
        if (played) continue
        played = true
      }
      if (w.sharedHunt && !f.run && !f.practice) w.sharedHunt.strike(f, weapon, slot)
      else hit(f, damage, fire, false, delay)
      w.pet?.engage(f)
    }
    return true
  }
  function submit(slot, zone) {
    const wait = Math.max(recovery - w.elapsed, step?.evade ? step.remaining : 0)
    if (wait > 0 && wait <= 0.16 && slot !== 0 && !support(slot) && left(slot) === 0)
      queued = { slot, zone }
    else cast(slot, null, zone)
  }
  function press(k) {
    if (w.gather.active || w.placing) return false
    if (k === 'KeyO' || k === 'KeyH') {
      store.open(k === 'KeyO' ? 'attributes' : 'skills')
      return true
    }
    if (k === 'KeyV') {
      const [x, z] = direction(w.keys, w.autoRun)
      dodge(walk(w, x, x || z ? z : -1).normalize())
      return true
    }
    const index = bindings.indexOf(k)
    const key = directions[k] ?? k
    if (movement[key]) {
      if (lastTap?.key === key && w.elapsed - lastTap.time < 0.26) dodge(walk(w, ...movement[key]))
      else lastTap = { key, time: w.elapsed }
      return false
    }
    if (k === 'KeyQ' || k === 'Backquote' || /^F[1-3]$/.test(k)) {
      const next = k.startsWith('F') ? +k[1] - 1 : (equipped() + 1) % 3
      const error = store.change('equip', next)
      if (error) book.message(error)
      return true
    }
    if (k === 'KeyZ') {
      readied = readied > w.elapsed ? 0 : w.elapsed + 5
      game.clip = null
      return true
    }
    if (index < 0) return false
    if (game.preview || (w.controls?.dragging && entry(current().order[index]).shape !== 'single'))
      return true
    if (!available()) return true
    const slot = current().order[index]
    const area = entry(slot).shape !== 'single'
    held = { key: k, start: w.elapsed, slot, area, fired: false }
    game.preview = null
    if (area) {
      if (!left(slot)) game.preview = pitch(slot)
    } else if (slot === 0) targets.toggle()
    else submit(slot)
    return true
  }
  function release(k) {
    if (!held || held.key !== k) return
    if (held.area && !held.fired && game.preview) submit(held.slot, pitch(held.slot))
    if (held.slot === 0 && w.elapsed - held.start >= 0.5) targets.stop()
    game.preview = held = null
  }
  const game = {
    store,
    engage,
    steer,
    press,
    release,
    reset,
    cancel,
    cast,
    receive,
    restore,
    hit,
    left,
    active,
    available,
    endurance: 100,
    clip: null,
    preview: null,
    get pending() {
      return !!(queued || held)
    },
    get movement() {
      return [w.autoRun ? '自动奔跑' : '', w.crouched ? '蹲下' : ''].filter(Boolean).join(' · ')
    },
    get food() {
      return book.quickSlots().map((name) => [name, w.bag[name] || 0])
    },
    eat(index) {
      if (available() && !game.preview) book.quick(index)
    },
    get fishing() {
      return w.angling?.state
    },
    get rider() {
      return w.rider?.mounted ? w.rider : null
    },
    get companion() {
      return w.pet?.visible ?? ''
    },
    get drawn() {
      return readied > w.elapsed && available()
    },
    get chain() {
      return chainEnd > w.elapsed ? chain : 0
    },
    get automatic() {
      return targets.automatic
    },
    get held() {
      return held?.slot
    },
    get buffs() {
      return buffs
    },
    switched() {
      cancel()
      game.clip = null
      chain = 0
      readied = w.elapsed + 5
    },
  }
  w.ticks.push((t) => {
    for (const f of w.enemies) {
      const b = f.burning
      if (b && (!w.sharedHunt || f.run) && t >= b.time) {
        b.time++
        if (--b.left <= 0) f.burning = null
        hit(f, b.damage, false, true)
      }
    }
    if (!available()) {
      if (held || queued || targets.automatic) cancel()
      game.clip = null
      return
    }
    if (queued && recovery <= t && !step?.evade) {
      const { slot, zone } = queued
      queued = null
      cast(slot, null, zone)
    }
    if (!held) return
    const { slot, area, start } = held
    if (area) game.preview = left(slot) <= 0.5 ? pitch(slot) : null
    if (t - start < 0.5 || left(slot) || support(slot) || queued || recovery > t) return
    if (cast(slot, slot === 0 ? w.target : null, game.preview)) {
      held.fired = true
      game.preview = null
    }
  })
  return game
}
