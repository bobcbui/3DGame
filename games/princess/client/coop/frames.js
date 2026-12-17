import { Vector3 } from 'three/webgpu'
import { pattern } from '../combat/pattern.js'

export const integer = (n, min, max) => Number.isSafeInteger(n) && n >= min && n <= max
const rounded = (n) => Math.round(n * 1000) / 1000
const vector = (a) =>
  Array.isArray(a) && a.length === 3 && a.every((n) => Number.isFinite(n) && Math.abs(n) < 100000)

// Rebuild the footprint with the local pattern library. The small record
// identifies a cast and its frozen aim, never a peer-supplied mesh.
function telegraph(a, t) {
  if (!a) return null
  const base = { key: a.at, left: Math.max(0, a.at - t), origin: a.origin.toArray() }
  return a.heading
    ? { ...base, dir: a.heading.toArray(), length: a.length, second: a.second }
    : { ...base, aim: a.aim.toArray(), angry: a.angry, surge: a.surge }
}
function decode(f, a, t) {
  if (
    !a ||
    !Number.isFinite(a.key) ||
    !Number.isFinite(a.left) ||
    a.left < 0 ||
    a.left > 6 ||
    !vector(a.origin)
  )
    return null
  if (f.warning?.key === a.key) {
    f.warning.at = t + a.left
    return f.warning
  }
  const origin = new Vector3().fromArray(a.origin)
  if (origin.distanceTo(f.home) > 90) return null
  const base = { origin, key: a.key, at: t + a.left }
  if (f.kind === 7) {
    if (!vector(a.dir) || !Number.isFinite(a.length) || a.length <= 0 || a.length > 14) return null
    const second = !!a.second
    return {
      ...base,
      heading: new Vector3().fromArray(a.dir).normalize(),
      length: a.length,
      second,
      duration: second ? 0.62 : 0.86,
      color: second ? 'ff6f56' : 'ffb240',
      title: second ? '再扑' : '伏身蓄势',
    }
  }
  if (!vector(a.aim)) return null
  const aim = new Vector3().fromArray(a.aim)
  if (origin.distanceTo(aim) > 50) return null
  return {
    ...pattern({ ...f, obj: { position: origin }, surge: !a.surge, health: a.angry ? 1 : f.max }, aim, t),
    ...base,
  }
}

export function encode(f, t) {
  const { x, y, z } = f.obj.position
  return [
    f.uid,
    f.health,
    rounded(x),
    rounded(y),
    rounded(z),
    rounded(f.obj.rotation.y),
    !!f.alert,
    rounded(f.lift || 0),
    rounded(f.pitch || 0),
    Math.max(0, (f.exposed || 0) - t),
    Math.max(0, (f.stagger || 0) - t),
    !!f.pounce,
    telegraph(f.warning, t),
    f.observation || '',
    !!f.drinking,
    rounded(f.clock || 0),
    !!f.simMoving,
  ]
}

export function mirror(w, msg) {
  const herd = w.herd,
    t = w.elapsed
  if (
    !integer(msg.area, -1, 3) ||
    !integer(msg.rank, 1, 20) ||
    !integer(msg.wave, 0, 1e9) ||
    !Array.isArray(msg.rows) ||
    msg.rows.length > 256 ||
    !integer(msg.dead, 0, 15)
  )
    return false
  if (msg.wave !== w.sharedHunt.wave || herd.area !== msg.area) {
    w.ward.reset()
    herd.endHunt()
    if (msg.area >= 0) herd.startPack(msg.area, msg.rank)
  }
  herd.party.forEach((f, i) => (f.dead = !!(msg.dead & (1 << i))))
  const pool = new Map(herd.animals.filter((f) => !f.run).map((f) => [f.uid, f]))
  for (const row of msg.rows) {
    if (!Array.isArray(row) || row.length !== 17) continue
    const [
      uid,
      hp,
      x,
      y,
      z,
      yaw,
      alert,
      lift,
      pitch,
      exposed,
      stagger,
      rush,
      a,
      pose,
      drink,
      clock,
      moving,
    ] = row
    const f = pool.get(uid)
    if (
      !f ||
      f.dead ||
      !integer(hp, 1, f.max) ||
      ![x, y, z, yaw, lift, pitch, exposed, stagger, clock].every(Number.isFinite) ||
      Math.abs(lift) > 10 ||
      Math.abs(pitch) > 4 ||
      Math.abs(yaw) > 10000 ||
      exposed > 5 ||
      stagger > 5 ||
      Math.hypot(x - f.home.x, y - f.home.y, z - f.home.z) > 90
    )
      continue
    const p = f.replica ?? new Vector3()
    p.set(x, y, z)
    if (!f.replica || !f.obj.visible || p.distanceTo(f.obj.position) > 5) f.obj.position.copy(p)
    f.replica = p
    f.obj.rotation.y = yaw
    f.health = hp
    f.alert = !!alert
    f.lift = lift
    f.pitch = pitch
    f.exposed = t + exposed
    f.stagger = t + stagger
    f.pounce = !!rush
    f.warning = decode(f, a, t)
    f.observation = ['drink', 'greet', 'bask'].includes(pose) ? pose : ''
    f.drinking = !!drink
    f.clock = clock
    f.simMoving = !!moving
    pool.delete(uid)
  }
  for (const f of pool.values()) {
    f.replica = null
    f.warning = null
  }
  w.ward.apply(msg.ward && herd.animals.find((f) => !f.run && f.uid === msg.ward.uid), msg.ward)
  return true
}
