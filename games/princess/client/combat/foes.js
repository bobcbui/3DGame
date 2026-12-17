import { Vector3 } from 'three/webgpu'
import { observe } from '../wildlife/habitats.js'
import { covers, pattern, profile } from './pattern.js'

const up = new Vector3(0, 1, 0)
const clamp = (x) => Math.min(1, Math.max(0, x))
export function disengage(f) {
  f.warning = f.pounce = f.goal = null
  f.exposed = f.rest = f.nextRoute = f.lift = f.pitch = 0
  f.surge = false
}

// Only the actual part of this frame's sweep can hit. A wall that appears
// after the warning truncates the contact segment as well as the animation.
export function swept(from, to, dir, p) {
  const dx = p.x - from.x,
    dz = p.z - from.z
  const ahead = dx * dir.x + dz * dir.z
  const length = (to.x - from.x) * dir.x + (to.z - from.z) * dir.z
  const d = Math.max(0, Math.min(ahead, length))
  return ahead > -0.9 && Math.hypot(dx - d * dir.x, dz - d * dir.z) < 2.1
}

export function enemies(w, receive, party) {
  const player = w.player.position
  const dir = new Vector3(),
    eye = new Vector3(),
    from = new Vector3()
  const clear = (p) => w.physics.clear(eye.copy(p).add(up), player)
  const face = (f, v) => {
    if (v.lengthSq() > 0.0001) f.obj.rotation.y = Math.atan2(v.x, v.z)
  }
  function move(f, delta) {
    if (delta.lengthSq() < 1e-9) return
    const p = f.obj.position
    const { motion } = w.physics.move(p, delta, 'npc')
    p.x += motion.x
    p.z += motion.z
    p.y = w.physics.ground(p.x, p.y + Math.max(0, motion.y), p.z, f.run ? w.floor : w.elevation(p.x, p.z))
    if (p.y < f.home.y - 16) {
      p.copy(f.home)
      disengage(f)
    }
  }
  function pursue(f, to, speed, stand, dt) {
    const p = f.obj.position
    if (!f.nextRoute || w.elapsed >= f.nextRoute) {
      f.nextRoute = w.elapsed + 0.21
      f.goal = w.physics.compute.waypoint(p, to, w.floor)
    }
    if (!f.goal) return
    dir.set(f.goal.x - p.x, 0, f.goal.z - p.z)
    face(f, dir)
    const gap = Math.hypot(p.x - to.x, p.z - to.z) - stand
    if (gap > 0) move(f, dir.setLength(Math.min(dir.length(), speed * dt, gap)))
  }
  function warn(f, second) {
    const origin = f.obj.position.clone()
    const heading = player.clone().sub(origin).setY(0).normalize()
    if (!heading.lengthSq()) heading.set(0, 0, 1)
    face(f, heading)
    const reach = Math.min(14, Math.max(5.1, origin.distanceTo(player) + 2.6))
    const length = w.physics.distance(eye.copy(origin).add(up), heading, reach)
    const duration = second ? 0.62 : 0.86
    f.warning = {
      origin,
      heading,
      length,
      duration,
      second,
      at: w.elapsed + duration,
      color: second ? 'ff6f56' : 'ffb240',
      title: second ? '再扑' : '伏身蓄势',
    }
  }
  function tiger(f, d, dt) {
    const now = w.elapsed,
      p = f.obj.position
    if (f.warning && now >= f.warning.at) {
      f.pounce = { ...f.warning, end: f.warning.at + 0.46 }
      f.warning = null
    }
    const rush = f.pounce
    if (rush) {
      const t = clamp(1 - (rush.end - now) / 0.46)
      f.lift = 0.65 * Math.sin(Math.PI * t)
      f.pitch = -0.19 * Math.sin(2 * Math.PI * t)
      const used = dir.subVectors(p, rush.origin).dot(rush.heading)
      const stride = Math.min((dt * 1.15 * rush.length) / 0.46, Math.max(0, rush.length * t - used))
      from.copy(p)
      move(f, dir.copy(rush.heading).multiplyScalar(stride))
      if (party) {
        const struck = (rush.struck ??= new Set())
        for (const m of party())
          if (
            !struck.has(m.id) &&
            swept(from, p, rush.heading, m.target) &&
            w.physics.clear(eye.copy(p).add(up), m.target)
          ) {
            struck.add(m.id)
            receive(23, f, m.id)
          }
      } else if (!rush.hit && swept(from, p, rush.heading, player) && clear(p)) {
        rush.hit = true
        receive(23, f)
      }
      if (t >= 1 && f.pounce) {
        f.pounce = null
        if (!rush.second) warn(f, true)
        else {
          f.exposed = now + 2.25
          f.rest = f.exposed + 1.15
        }
      }
    } else if (f.warning) {
      f.lift = -0.18 * clamp(1 - (f.warning.at - now) / f.warning.duration)
    } else if (f.exposed > now) {
      f.lift = -0.1 * Math.min(1, (f.exposed - now) * 3)
    } else if (d < f.spec.range && !(f.rest > now) && clear(p)) warn(f, false)
    else pursue(f, player, f.speed, 0.85, dt)
  }
  function spaced(f) {
    if (f.run || f.tier === 2) return true
    let count = 0
    for (const other of w.enemies) {
      if (other === f || !other.warning || other.health <= 0) continue
      const left = other.warning.at - w.elapsed
      if (
        f.kind === 5 &&
        other.kind === 5 &&
        other.obj.position.distanceToSquared(player) < 16 &&
        f.spec.duration - left < 0.29
      )
        return false
      if (
        f.spec.move < 0 ||
        !other.spec ||
        other.spec.move < 0 ||
        !other.warning.aim ||
        other.warning.aim.distanceToSquared(player) > 196
      )
        continue
      if (++count >= 2 || Math.abs(f.spec.duration - left) < 0.42) return false
    }
    return true
  }
  function attack(f, dt) {
    const a = f.warning,
      p = f.obj.position,
      spec = f.spec
    const left = a.at - w.elapsed
    if (spec.leap && left < 0.57 * a.duration) {
      const t = clamp(1 - left / (a.duration * 0.57))
      f.lift = Math.sin(Math.PI * t) * spec.leap
      const brake = f.kind === 22 ? 1.06 : spec.stand
      dir.subVectors(a.aim, p).y = 0
      const gap = Math.max(0, dir.length() - brake)
      if (gap > 0) move(f, dir.setLength(Math.min(gap, 16 * dt, (gap * dt) / Math.max(dt, left + dt))))
    }
    if (left > 0 || !f.warning) return
    f.warning = null
    f.rest = w.elapsed + (spec.move < 0 ? (a.angry ? 0.96 : 1.6) : a.angry ? 1.22 : 1.76)
    if (party) {
      for (const m of party())
        if (
          covers(a, m.target) &&
          (!(spec.move < 0 || spec.leap) || w.physics.clear(eye.copy(p).add(up), m.target))
        )
          receive(a.damage, f, m.id)
    } else if (covers(a, player) && (!(spec.move < 0 || spec.leap) || clear(p))) receive(a.damage, f)
  }
  return function engage(f, d, dt = 0) {
    const p = f.obj.position,
      now = w.elapsed
    const spec = (f.spec ??= profile(f))
    f.lift = f.pitch = 0
    if (f.shielded || f.stagger > now) return
    if (f.habitat && observe(f, dt, d, move, dir)) {
      if (f.alert) disengage(f)
      f.alert = false
      return
    }
    const near =
      f.run ||
      (d < (f.kind === 7 ? 32 : 30) &&
        Math.abs(player.y - p.y) < 9 &&
        (!f.home || player.distanceTo(f.home) < (f.kind === 7 ? 48 : 40)))
    if (!near) {
      if (f.alert) disengage(f)
      f.alert = false
      if (p.distanceToSquared(f.home) > 0.09) pursue(f, f.home, 1, 0.3, dt)
      return
    }
    f.alert = true
    if (f.kind === 0) {
      dir.subVectors(p, player).y = 0
      if (p.distanceToSquared(f.home) < 256) {
        face(f, dir)
        move(f, dir.setLength(f.speed * dt))
      }
      return
    }
    if (f.kind === 7) return tiger(f, d, dt)
    if (f.warning) return attack(f, dt)
    dir.subVectors(player, p).y = 0
    face(f, dir)
    if (d <= spec.range && !(now < f.rest) && spaced(f) && clear(p)) {
      f.warning = pattern(f, player, now)
      f.surge = f.warning.surge
      f.nextRoute = 0
      return
    }
    const speed = f.speed * (f.kind === 6 && f.health * 2 <= f.max ? 1.35 : 1)
    if (f.rest - now > (spec.move >= 0 ? 0.58 : 0.65)) {
      if (spec.circle) return move(f, dir.applyAxisAngle(up, 1.94).setLength(speed * dt))
      if (spec.retreat) return move(f, dir.negate().setLength((f.kind === 8 ? 2.7 : speed * 0.67) * dt))
      if (spec.move >= 0) return
    }
    pursue(f, player, speed, spec.stand, dt)
  }
}
