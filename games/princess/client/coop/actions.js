import { Vector3 } from 'three/webgpu'
import { wound } from '../combat/combat.js'
import {
  attributes,
  maxRank,
  maxStars,
  pets,
  petDamage,
  scaled,
  support,
} from '../../shared/combat/loadout.mjs'
import rules from '../../../../content/rules/combat.json' with { type: 'json' }
import { sparkle } from '../treasure.js'
import { integer } from './frames.js'

const up = new Vector3(0, 1.32, 0)
export const onFoot = (m) => m?.ready && (m.mode === 'walk' || m.mode === 'jump')
const skillOf = ({ weapon, slot }) =>
  integer(weapon, 0, 2) && integer(slot, 0, 12) && !support(slot) && rules.skills[weapon][slot]
function credit(f, m, index) {
  const players = (f.contributors ??= new Map())
  const row = players.get(m.id) ?? { name: m.name, hits: 0, mask: 0 }
  if (index == null) row.hits++
  else row.mask |= 1 << index
  players.set(m.id, row)
}
function contact(f, id, time) {
  const recent = (f.contacts ??= new Map())
  recent.set(id, time)
}

export function actions(w, room, view, settle) {
  const cooldowns = new Map()
  function ready(id, key, seconds, delay = seconds * 0.85) {
    const timers = cooldowns.get(id) ?? new Map()
    if (timers.get(key) > w.elapsed) return false
    timers.set(key, w.elapsed + delay)
    cooldowns.set(id, timers)
    return true
  }
  function restore(allies) {
    if (w.vault || !Array.isArray(allies) || allies.length > 6) return
    for (const id of new Set(allies)) {
      const m = room.members.get(id)
      if (!onFoot(m) || m.target.distanceTo(w.player.position) > 45) continue
      if (id === room.self) {
        if (w.health <= 0 || w.health >= 100 || !w.combat.available()) continue
        w.combat.restore(22)
      }
      w.combat.effect?.({ move: 'support', slot: 5, origin: m.target.clone() })
    }
  }
  function supportCast(m, msg) {
    if (!onFoot(m)) return
    const { id, target: p } = m
    if (msg.hunt === 'resonate') {
      const { weapon } = msg
      if (!integer(weapon, 0, 2)) return
      const seconds = rules.skills[weapon][9].time
      if (!ready(id, 'resonate', seconds, seconds - 0.15)) return
      const timers = cooldowns.get(id)
      if (weapon === 1) timers.delete('bloom')
      for (const key of timers.keys()) if (key.startsWith(weapon + ':')) timers.delete(key)
      return
    }
    const { reach, time } = rules.skills[1][11]
    if (!ready(id, 'bloom', time, time - 0.15)) return
    const allies = []
    for (const ally of room.members.values()) {
      const q = ally.target
      if (
        id !== ally.id &&
        onFoot(ally) &&
        Math.abs(p.y - q.y) <= 3 &&
        Math.hypot(p.x - q.x, p.z - q.z) <= reach &&
        view.sight(p.clone().add(up), q)
      )
        allies.push(ally.id)
    }
    if (allies.length) {
      room.broadcast({ hunt: 'heal', allies })
      restore(allies)
    }
  }
  function replay(f, msg) {
    if (!f.obj.visible || w.vault) return
    const { id, weapon, slot, n, hp, burn } = msg
    if (!integer(n, 1, f.max) || !integer(hp, 0, f.max)) return
    f.health = hp
    const skill = skillOf(msg),
      member = room.members.get(id)
    if (id !== room.self && member?.ready && skill) {
      const origin = member.target.clone(),
        eye = origin.clone().add(up),
        point = f.obj.position.clone()
      point.y += Math.min(1.65, f.size * 0.56)
      const heading = point.clone().sub(eye).setY(0).normalize()
      const move =
        weapon === 2
          ? 'bow_release'
          : weapon === 1
            ? slot === 4
              ? 'stars'
              : 'cast'
            : slot === 0
              ? 'slash'
              : [1, 12].includes(slot)
                ? 'thrust'
                : 'heavy'
      w.combat.effect?.({
        ...skill,
        weapon,
        slot,
        move,
        origin,
        eye,
        point,
        heading,
        fire: rules.fire[weapon] === slot,
        hits: [f],
      })
    }
    w.onPulse(f)
    w.combat.number?.(f.obj.position, n, burn ? 'burn' : 'hit')
    if (!hp) {
      sparkle(w, f.obj, 0x91f0ff)
      f.obj.visible = false
    }
  }
  function damage(f, id, base, skill = {}, burn = false) {
    const { weapon, slot } = skill,
      fire = weapon != null && rules.fire[weapon] === slot
    const n = wound(f, w.elapsed, base, fire, burn, () => w.ward.raise(f, view.elevation))
    if (f.burning && fire) f.burning.id = id
    const msg = { hunt: 'impact', uid: f.uid, id, n, hp: f.health, burn, weapon, slot, wave: f.wave }
    replay(f, msg)
    room.broadcast(msg)
    if (!f.health) settle(f)
  }
  function accept(m, f, msg) {
    if (!onFoot(m) || !f?.simulated || f.health <= 0 || (m.id === room.self && (w.health <= 0 || w.vault)))
      return
    if (msg.hunt === 'rune') {
      if (f.shielded && w.ward.accept(f, msg.index, m.target)) credit(f, m, msg.index)
      return
    }
    const { rank, level, stars, ring, weapon, slot } = msg
    if (f.shielded || !integer(rank, 1, 20)) return
    const p = f.obj.position,
      dist = m.target.distanceTo(p)
    if (Math.abs(m.target.y - p.y) > 9 || dist > 52 || !view.sight(m.target.clone().add(up), p)) return
    if (msg.hunt === 'pet') {
      const pet = pets.find((a) => a.id === msg.pet)
      if (
        !pet ||
        dist > 20 ||
        !(f.contacts?.get(m.id) >= w.elapsed - 8) ||
        !ready(m.id, 'pet', pet.interval)
      )
        return
      credit(f, m)
      damage(f, m.id, petDamage(pet, rank))
      return
    }
    const skill = skillOf(msg)
    if (
      msg.hunt !== 'hit' ||
      !skill ||
      !integer(level, 1, maxRank) ||
      !integer(stars, 0, maxStars) ||
      (ring != null && !rules.options.ring.includes(ring))
    )
      return
    const range = skill.reach + (skill.shape === 'ground' ? skill.width * 1.25 : 0) + 3
    if (dist > range || !ready(m.id, [weapon, f.uid, slot].join(':'), skill.time)) return
    contact(f, m.id, w.elapsed)
    credit(f, m)
    damage(f, m.id, scaled(skill.base, rank, { level, stars }, attributes({ ring }).damage_pct), msg)
  }
  function hurt(n, f, id) {
    contact(f, id, w.elapsed)
    if (id === room.self) w.combat.receive(n, f)
    else room.broadcast({ hunt: 'hurt', to: id, uid: f.uid, n, wave: f.wave })
  }
  function burn(f) {
    const b = f.burning
    if (!b || w.elapsed < b.time) return
    b.time++
    if (--b.left <= 0) f.burning = null
    damage(f, b.id, b.damage, {}, true)
  }
  return { accept, replay, burn, hurt, restore, supportCast, drop: (id) => cooldowns.delete(id) }
}
