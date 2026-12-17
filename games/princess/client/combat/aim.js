import { Vector3 } from 'three/webgpu'

const flat = (a, b) => new Vector3().subVectors(a, b).setY(0)
const middle = (f) => f.obj.position.clone().add(new Vector3(0, Math.min(1.65, f.size * 0.56), 0))

// A zone is frozen on release. Both the marker and recipient list use this test.
export function covers({ origin, point, heading, shape, width, reach }, position) {
  const delta = flat(position, origin)
  const along = delta.dot(heading)
  if (shape === 'line')
    return along >= 0 && along <= reach && delta.addScaledVector(heading, -along).lengthSq() <= width ** 2
  if (shape === 'fan') return delta.length() <= reach && along >= delta.length() * Math.cos(width)
  return (
    Math.abs(point.y - position.y) <= Math.max(3, width) && flat(position, point).lengthSq() <= width ** 2
  )
}
export function aim(w, skill, locked, cleave, amplified, fixed) {
  const { reach } = skill,
    origin = w.player.position.clone(),
    eye = origin.clone()
  eye.y += 1.32
  const heading = fixed?.heading.clone() ?? new Vector3(-Math.sin(w.yaw), 0, -Math.cos(w.yaw))
  const cursor = !fixed && w.controls?.aimPoint()
  if (cursor && flat(cursor, origin).lengthSq() > 0.0025) {
    heading.copy(flat(cursor, origin)).normalize()
    locked = null
  }
  let shape = cleave ? 'fan' : skill.shape,
    width = cleave ? 0.96 : skill.width
  const valid = (f) => !f.shielded && f.health > 0 && f.obj.visible && !!f.run === !!w.vault
  const seen = (f) => w.physics.clear(eye, f.obj.position)
  let focus,
    score = Infinity
  const candidates = (w.practice?.length ? w.enemies.concat(w.practice) : w.enemies).filter(valid)
  if (!fixed && shape !== 'self') {
    for (const f of candidates) {
      if (cursor && shape !== 'single') break
      if (locked && locked !== f) continue
      const pos = f.obj.position,
        diff = flat(pos, origin),
        d = diff.length()
      if (d > reach || Math.abs(pos.y - origin.y) > Math.min(14, reach)) continue
      const dot = diff.normalize().dot(heading)
      const priority = (1 - dot) * 20 + d * 0.05
      if (
        !locked &&
        (dot < (reach <= 6 ? 0.52 : 0.93) ||
          priority >= score ||
          (!cleave && ['line', 'fan'].includes(shape)))
      )
        continue
      if (!seen(f)) continue
      focus = f
      score = priority
    }
    if (focus && flat(focus.obj.position, origin).lengthSq() > 0.0001)
      heading.copy(flat(focus.obj.position, origin)).normalize()
  }
  let point = eye.clone().addScaledVector(heading, reach)
  let allowed = true
  if (shape === 'self') point = origin.clone()
  else if (shape === 'ground') {
    if (fixed) {
      point.copy(fixed.point)
      allowed = fixed.allowed
    } else if (cursor) {
      const distance = Math.min(reach, flat(cursor, origin).length())
      point.copy(origin).addScaledVector(heading, distance)
      point.y = w.physics.ground(point.x, cursor.y, point.z, w.elevation(point.x, point.z))
    } else if (focus) point.copy(focus.obj.position)
    else {
      const pitch = w.first ? w.pitch : (w.orbitPitch ?? w.pitch)
      const dir = heading.clone().multiplyScalar(Math.cos(pitch)).setY(-Math.sin(pitch))
      const hit = w.physics.pick(eye, dir, reach)
      if (hit) {
        point.copy(hit.point)
        allowed = hit.normal.y >= 0.45
      }
      point.y = w.physics.ground(point.x, point.y, point.z, w.elevation(point.x, point.z))
    }
    allowed =
      allowed &&
      flat(point, origin).length() <= reach + 0.001 &&
      Math.abs(point.y - origin.y) < 14 &&
      w.physics.clear(eye, point)
  } else if (shape === 'single' && focus) point = middle(focus)
  else {
    const wall = w.physics.pick(eye, heading, reach)
    if (wall) point.copy(wall.point)
  }
  const zone = { manual: !!cursor, origin, eye, point, heading, shape, width, reach, focus, allowed }
  if (amplified && skill.shape === 'single' && !cleave) {
    zone.shape = 'ground'
    zone.width = 3.5
  }
  zone.hits = !allowed
    ? []
    : zone.shape === 'single'
      ? focus
        ? [focus]
        : []
      : candidates.filter((f) => covers(zone, f.obj.position) && seen(f))
  return zone
}
