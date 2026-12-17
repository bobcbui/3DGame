import * as T from 'three/webgpu'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'

// Keep the original palette and proportions. Batch rigid sections, with pivots
// at shoulders and hips so the hands and boots follow the limbs.
export function figure({ scale = 1, skin = 0xd6ad94, cloth = 0x406992, accent = 0xf3a648, kind } = {}) {
  const model = new T.Group()
  model.scale.setScalar(scale)
  const material = new T.MeshLambertMaterial({ vertexColors: true })
  const dark = 0x333d3b,
    light = new T.Color(cloth).lerp(new T.Color(0xffffff), 0.17)
  const box = (x, y, z) => new T.BoxGeometry(x, y, z)
  const sphere = (r) => new T.SphereGeometry(r, 10, 7)
  const cap = (r, h) => new T.CapsuleGeometry(r, h - r * 2, 4, 10)
  function section(name, x, y, z, shapes) {
    const pieces = shapes.map(([geometry, tint, a, b, c]) => {
      const color = new T.Color(tint)
      const attr = new T.BufferAttribute(new Float32Array(geometry.attributes.position.count * 3), 3)
      for (let i = 0; i < attr.count; i++) attr.setXYZ(i, color.r, color.g, color.b)
      geometry.setAttribute('color', attr)
      return geometry.translate(a, b, c)
    })
    const mesh = new T.Mesh(mergeGeometries(pieces), material)
    mesh.name = name
    mesh.position.set(x, y, z)
    model.add(mesh)
    pieces.forEach((g) => g.dispose())
  }
  const body = [
    [cap(0.31, 0.92), cloth, 0, 0.94, 0],
    [box(0.72, 0.25, 0.41), light, 0, 1.3, -0.015],
    [new T.CylinderGeometry(0.12, 0.12, 0.18, 10), skin, 0, 1.43, 0],
    [sphere(0.245), skin, 0, 1.67, 0.01],
    [box(0.37, 0.12, 0.32), dark, 0, 1.89, -0.015],
    [box(0.58, 0.16, 0.38), light, 0, 0.49, -0.01],
    [box(0.032, 0.66, 0.035), accent, 0, 0.92, 0.308],
  ]
  for (const side of [-1, 1]) {
    body.push(
      [sphere(0.035), kind ? 0xffce67 : dark, side * 0.083, 1.695, 0.225],
      [box(0.16, 0.3, 0.035), accent, side * 0.16, 0.94, 0.312]
    )
    if (['stone', 'brute', 'sentinel', 'titan'].includes(kind))
      body.push([box(0.28, 0.25, 0.52), accent, side * 0.36, 1.35, 0])
    if (kind === 'shaman' || kind === 'titan') body.push([sphere(0.15), accent, side * 0.25, 1.42, -0.2])
    section('arm' + side, 0.39 * side, 1.3, 0, [
      [cap(0.105, 0.76), cloth, 0, -0.38, 0],
      [sphere(0.112), skin, side * 0.04, -0.81, 0.01],
    ])
    section('leg' + side, 0.155 * side, 0.73, 0, [
      [cap(0.145, 0.73), dark, 0, -0.36, 0],
      [box(0.24, 0.16, 0.34), light, 0, -0.635, 0.045],
    ])
  }
  section('body', 0, 0, 0, body)
  return model
}
export function advance(w, f, gate, dt) {
  const pos = f.obj.position
  const guarding = gate?.hp > 0
  const target = guarding
    ? new T.Vector3(gate.x + gate.dx * 1.18, 0, gate.z + gate.dz * 1.18)
    : w.player.position
  const delta = new T.Vector3().subVectors(target, pos)
  const vertical = Math.abs(delta.y)
  const distance = delta.setY(0).length()
  const reach = guarding ? 0.88 : f.kind === 'titan' && f.health <= f.maximum * 0.5 ? 5.1 : f.reach
  const canHit =
    distance <= reach &&
    vertical < 1.35 &&
    (guarding || w.physics.clear(pos.clone().add(new T.Vector3(0, 1.1, 0)), target))
  const moving = !canHit && !f.windup
  if (!guarding) f.lane = -1
  f.wait = Math.max(0, f.wait - dt)
  if (f.windup) {
    f.windup = Math.max(0, f.windup - dt)
    if (!f.windup) {
      if (canHit) {
        if (guarding) gate.hp = Math.max(0, gate.hp - (f.boss || f.kind === 'brute' ? 2 : 1))
        else w.health = Math.max(0, w.health - f.harm)
      }
      f.wait = f.kind === 'shaman' ? 2.5 : f.kind === 'titan' ? 2.05 : f.boss ? 1.4 : 1.2
    }
  } else if (canHit) {
    if (!f.wait) f.windup = f.kind === 'shaman' ? 0.72 : f.kind === 'titan' ? 1.05 : f.boss ? 0.74 : 0.39
  } else {
    if (guarding) f.goal = target
    else if (w.elapsed >= f.routeAt) {
      f.routeAt = w.elapsed + 0.28
      f.goal = w.physics.compute.waypoint(pos, target, w.floor)
    }
    if (f.goal) delta.set(f.goal.x - pos.x, 0, f.goal.z - pos.z)
    delta.setLength(Math.min(delta.length(), f.speed * dt))
    delta.y = -Math.min(0.2, dt * 4)
    pos.add(w.physics.move(pos, delta, 'npc').motion)
    if (pos.y < w.water - 0.35) pos.y = w.water - 0.35
  }
  if (Math.abs(delta.x) + Math.abs(delta.z) > 0.0001) f.obj.rotation.y = Math.atan2(delta.x, delta.z)
  const stride = moving ? Math.sin(w.elapsed * 8 + f.phase) : 0
  const [leftArm, leftLeg, rightArm, rightLeg, body] = f.obj.children
  leftArm.rotation.x = moving ? stride * 0.45 : -0.72 - f.windup * 0.22
  rightArm.rotation.x = moving ? -stride * 0.45 : leftArm.rotation.x
  leftLeg.rotation.x = -stride * 0.4
  rightLeg.rotation.x = stride * 0.4
  body.position.y = Math.abs(stride) * 0.04
  body.rotation.x = f.windup * -0.22
}
