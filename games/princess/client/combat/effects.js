import * as T from 'three/webgpu'
import { telegraphs } from './telegraph.js'
import { dispose } from '@niumaverse/engine/assets/assets.js'
const up = new T.Vector3(0, 1, 0)
const lift = (p, n) => p.clone().addScaledVector(up, n)
const ring = (r = 1) => new T.RingGeometry(0.95 * r, r, 64).rotateX(-Math.PI / 2)

// Sample a single reusable mesh against the collision surface, including ramps and excavations.
function preview(w) {
  const geometry = new T.BufferGeometry(),
    columns = 32,
    rows = 8
  const vertices = new T.BufferAttribute(new Float32Array((columns + 1) * (rows + 1) * 3), 3)
  const indices = []
  for (let i = 0; i < rows; i++)
    for (let j = 0; j < columns; j++) {
      const k = i * (columns + 1) + j,
        l = k + columns + 1
      indices.push(k, k + 1, l, l, k + 1, l + 1)
    }
  geometry.setIndex(indices)
  geometry.setAttribute('position', vertices)
  const mesh = new T.Mesh(
    geometry,
    new T.MeshBasicMaterial({ side: T.DoubleSide, transparent: true, depthWrite: false, opacity: 0.42 })
  )
  mesh.frustumCulled = false
  mesh.visible = false
  w.scene.add(mesh)
  const at = new T.Vector3()
  let previous
  return (zone) => {
    mesh.visible = !!zone
    if (!zone) {
      previous = null
      return
    }
    const { shape, origin, point, width, heading, reach, allowed } = zone
    mesh.material.color.setHex(allowed ? 0x49ffe8 : 0xff5849)
    if (
      previous &&
      previous.shape === shape &&
      previous.width === width &&
      previous.reach === reach &&
      previous.origin.distanceToSquared(origin) < 0.0004 &&
      previous.point.distanceToSquared(point) < 0.0004 &&
      previous.heading.distanceToSquared(heading) < 0.000002
    )
      return
    previous = zone
    const disc = shape === 'ground' || shape === 'self'
    const center = disc ? point : origin
    mesh.position.copy(center)
    const length = Math.min(reach, Math.hypot(point.x - origin.x, point.z - origin.z))
    for (let i = 0; i <= rows; i++)
      for (let j = 0; j <= columns; j++) {
        const s = (2 * j) / columns - 1,
          t = i / rows
        if (shape === 'line') {
          at.copy(origin).addScaledVector(heading, length * t)
          at.x += s * width * heading.z
          at.z -= s * width * heading.x
        } else {
          at.copy(heading)
            .applyAxisAngle(up, s * (disc ? Math.PI : width))
            .multiplyScalar(t * (disc ? width : reach))
            .add(center)
        }
        const y = w.physics.ground(at.x, center.y + 2, at.z, w.vault ? w.floor : w.elevation(at.x, at.z))
        vertices.setXYZ(i * (columns + 1) + j, at.x - center.x, y - center.y + 0.055, at.z - center.z)
      }
    vertices.needsUpdate = true
  }
}
export function effects(w, hud, clips) {
  const game = w.combat,
    events = [],
    numbers = [],
    marks = new Map()
  const projected = preview(w)
  const cues = telegraphs(w, burst)
  const highlight = ring(0.63)
  const paint = (color, opacity = 0.9) =>
    new T.MeshBasicMaterial({ color, side: T.DoubleSide, transparent: true, opacity, depthWrite: false })
  const accent = paint(0x76fff0)
  function markTargets() {
    const visible = new Set()
    for (const f of w.practice?.length ? w.enemies.concat(w.practice) : w.enemies) {
      if (f.health <= 0) continue
      if (!game.preview?.hits.includes(f)) continue
      visible.add(f)
      let m = marks.get(f)
      if (!m) {
        m = new T.Mesh(highlight, accent)
        marks.set(f, m)
        w.scene.add(m)
      }
      m.position.copy(f.obj.position).y += 0.085
    }
    for (const [f, m] of marks)
      if (!visible.has(f)) {
        m.removeFromParent()
        marks.delete(f)
      }
  }
  function animate(geo, color, delay, duration, apply) {
    const obj = new T.Mesh(geo, paint(color))
    obj.visible = false
    w.scene.add(obj)
    events.push({ obj, start: w.elapsed + delay, duration, apply })
    return obj
  }
  function beam(a, b, color, start = 0, duration = 0.19, travel = true) {
    const offset = b.clone().sub(a)
    const len = offset.length()
    if (len < 0.01) return
    const obj = animate(new T.CylinderGeometry(0.03, 0.084, 1, 7), color, start, duration, (o, t) => {
      const end = travel ? Math.min(1, t * 1.14) : 1,
        tail = travel ? Math.max(0, end - Math.min(0.4, 1.9 / len)) : 0
      o.scale.y = len * (end - tail)
      o.position.lerpVectors(a, b, (tail + end) * 0.5)
    })
    obj.quaternion.setFromUnitVectors(up, offset.normalize())
  }
  function burst(p, color, radius, delay) {
    animate(ring(), color, delay, 0.45, (o, t) => {
      o.position.copy(p).y += 0.12 + t * 0.26
      o.scale.setScalar(radius * (1 - (1 - t) ** 3))
    })
    const seed = new T.OctahedronGeometry(0.135)
    for (let i = 0; i < 6; i++) {
      const a = (i * Math.PI) / 3
      animate(seed.clone(), color, delay, 0.48, (o, t) => {
        o.position.set(
          p.x + Math.sin(a) * radius * t,
          p.y + 0.2 + Math.sin(t * 2.45) * ((i % 2) + 0.65),
          p.z + Math.cos(a) * radius * t
        )
        o.scale.set(0.55, 1.8, 0.55).multiplyScalar(1 - t)
        o.rotation.z = Math.sin(a) * t
      })
    }
    seed.dispose()
  }
  function effect({ move, origin, eye, point, heading, weapon, slot, shape, width, reach, fire, hits }) {
    if (move === 'support') {
      burst(origin, [0x74ffb3, 0x68deef, 0xb789ff, 0xffd78a, 0xff93b0][slot - 5], 1.7, 0)
      return 0
    }
    if (move === 'dodge') {
      beam(lift(origin, 0.45), lift(origin, 0.45).addScaledVector(heading, 3.4), 0x9affff, 0, 0.27)
      return 0
    }
    const tint = fire
      ? 0xff7137
      : weapon === 0
        ? slot === 12
          ? 0x76fadd
          : 0xffd999
        : weapon === 2
          ? 0xffe37e
          : [2, 11].includes(slot)
            ? 0x52ffad
            : [4, 10].includes(slot)
              ? 0xc495ff
              : 0x7ceaff
    const release = clips[move].impact
    if (weapon === 0) {
      const extent = shape === 'fan' ? width : shape === 'line' ? 0.27 : 0.87
      const radius = Math.min(reach, shape === 'line' ? 2.2 : reach)
      const arc = new T.RingGeometry(
        radius * 0.77,
        radius,
        36,
        1,
        Math.PI * 0.5 - extent,
        extent * 2
      ).rotateX(-Math.PI / 2)
      animate(arc, tint, Math.max(0, release - 0.12), 0.28, (o, t) => {
        o.position.copy(origin).y += 0.75 + 0.26 * Math.sin(t * Math.PI)
        o.rotation.set(0, Math.atan2(-heading.x, -heading.z), move === 'rising_slash' ? -0.28 : 0.15, 'YXZ')
        o.scale.setScalar(0.4 + 0.6 * Math.sin(t * Math.PI * 0.65))
      })
      if (shape === 'line') beam(eye, point, tint, 0.04, 0.28)
      if (slot === 3) burst(origin, 0xa695ff, 1.2, 0.1)
      return release
    }
    let arrival = release + Math.min(0.58, Math.max(0.15, eye.distanceTo(point) / 64)) * 0.92
    if (slot === 4) {
      arrival = 0.46
      for (let i = 0; i < 10; i++) {
        const target = point
          .clone()
          .add(
            new T.Vector3(Math.sin(i * 2.4), 0, Math.cos(i * 2.4)).multiplyScalar(width * Math.sqrt(i / 10))
          )
        beam(lift(target, 7), target, tint, 0.13 + i * 0.035, 0.38)
      }
    } else if (weapon === 1 && slot === 11) arrival = 0
    else if (weapon === 1 && slot === 10) {
      arrival = release + 0.065
      beam(eye, point, tint, release, 0.24, false)
      for (const f of hits) beam(point, lift(f.obj.position, 0.7), tint, arrival, 0.26, false)
    } else if (shape === 'fan') {
      const destinations = hits.slice(0, 5).map((f) => lift(f.obj.position, 0.72))
      for (let i = 0; i < 5; i++) {
        const dir = heading.clone().applyAxisAngle(up, (i - 2) * width * 0.5)
        const wall = w.physics.pick(eye, dir, reach)
        beam(
          eye,
          destinations[i] ?? eye.clone().addScaledVector(dir, wall?.distance ?? reach),
          tint,
          release,
          arrival - release
        )
      }
    } else {
      const side = new T.Vector3(heading.z, 0, -heading.x)
      for (const offset of weapon === 2 && slot === 1 ? [-0.19, 0.19] : [0]) {
        beam(eye.clone().addScaledVector(side, offset), point, tint, release, arrival - release)
      }
    }
    if (shape === 'ground' || shape === 'self') burst(point, tint, width, arrival)
    return arrival
  }
  game.petEffect = (start, end, tint, duration) => beam(start.clone(), end, tint, 0, duration)
  game.effect = effect
  game.number = (position, n, kind, delay = 0) => {
    const element = document.createElement('span')
    element.className = 'skill-number'
    element.hidden = true
    element.textContent = n ? (kind === 'heal' ? '+' : kind === 'hurt' ? '−' : '') + n : '闪避'
    element.style.color = { heal: '#74ffbe', hurt: '#ff9589', burn: '#ffac54', hit: '#fff6b0' }[kind]
    hud.append(element)
    numbers.push({ element, start: w.elapsed + delay, p: lift(position, 1.4) })
  }
  const temp = new T.Vector3()
  w.cameraUpdates.push((camera) => {
    if (!numbers.length) return
    camera.updateMatrixWorld()
    for (const row of [...numbers]) {
      const { element, p, start } = row
      const t = w.elapsed - start
      if (t > 0.84) {
        element.remove()
        numbers.splice(numbers.indexOf(row), 1)
        continue
      }
      temp.copy(p).project(camera)
      element.hidden = t < 0 || Math.abs(temp.z) > 1
      if (element.hidden) continue
      element.style.left = 50 + temp.x * 50 + '%'
      element.style.top = 50 - temp.y * 50 + '%'
      element.style.transform = 'translate(-50%,' + -t * 78 + 'px)'
      element.style.opacity = String(Math.min(1, 3 * (0.84 - t)))
    }
  })
  function clear(o) {
    o.removeFromParent()
    dispose(o)
  }
  game.clearEffects = () => {
    for (const e of events.splice(0)) clear(e.obj)
    for (const n of numbers.splice(0)) n.element.remove()
    for (const m of marks.values()) m.removeFromParent()
    marks.clear()
    cues.clear()
    projected(null)
  }
  w.clean.push(() => {
    game.clearEffects()
    for (const r of [highlight, accent]) r.dispose()
  })
  w.ticks.push((t) => {
    projected(game.preview)
    cues.sync(t)
    markTargets(t)
    for (let i = events.length - 1; i >= 0; i--) {
      const { obj, start, duration, apply } = events[i]
      const phase = (t - start) / duration
      if (phase < 0) continue
      if (phase >= 1) {
        clear(obj)
        events.splice(i, 1)
        continue
      }
      obj.visible = true
      obj.material.opacity = 1 - phase ** 2
      apply(obj, phase)
    }
  })
}
