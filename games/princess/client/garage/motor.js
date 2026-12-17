import {
  MathUtils,
  Vector3,
  InstancedMesh,
  Object3D,
  MeshBasicMaterial,
  SphereGeometry,
} from 'three/webgpu'
import { flooded, footOnly } from '../riding/trail.js'
import { pickup } from '../../shared/courier/orders.mjs'
import { models } from '../../shared/garage/records.mjs'

// Recycle a single small batch for both rear tyres.
function driftMist(w) {
  const clouds = new InstancedMesh(
    new SphereGeometry(1, 6, 4),
    new MeshBasicMaterial({ color: 0xbec4d1, transparent: true, opacity: 0.35, depthWrite: false }),
    27
  )
  clouds.visible = false
  clouds.frustumCulled = false
  w.scene.add(clouds)
  const particles = Array.from({ length: 27 }, () => ({ life: 0, obj: new Object3D() }))
  let cursor = 0,
    next = 0
  w.ticks.push((_time, dt) => {
    if (!clouds.visible) return
    let n = 0
    for (const particle of particles) {
      if ((particle.life -= dt) <= 0) continue
      const { obj, life } = particle
      obj.position.y += dt * 0.7
      obj.scale.setScalar(0.16 * Math.sin((Math.PI * life) / 0.41))
      obj.updateMatrix()
      clouds.setMatrixAt(n++, obj.matrix)
    }
    clouds.count = n
    clouds.visible = n > 0
    clouds.instanceMatrix.needsUpdate = true
  })
  return (car) => {
    if (w.elapsed < next) return
    next = w.elapsed + 0.031
    for (const x of [-0.86, 0.86]) {
      const particle = particles[cursor++ % particles.length]
      particle.obj.position.set(x, 0.22, 1.16).applyQuaternion(car.quaternion).add(car.position)
      particle.life = 0.41
    }
    clouds.visible = true
  }
}

// Only the current vehicle participates in Rapier, including when parked.
export function motor(w, touring, kart, clip) {
  const p = w.player.position,
    delta = new Vector3()
  const tyreMist = driftMist(w)
  const driver = touring.getObjectByName('TrafficDriver')
  const parts = new Map()
  for (const obj of [touring, kart]) {
    const wheels = [],
      rollers = [],
      paint = new Set()
    obj.traverse((o) => {
      if (['BodyPaint', 'BodyTrim'].includes(o.material?.name)) paint.add(o.material)
      if (o.name.startsWith('Jet')) o.visible = false
      if (o.name.startsWith('Steer')) wheels.push(o)
      if (o.name.startsWith('Roll')) rollers.push(o)
    })
    obj.userData.vehicle = obj === kart ? 'kart' : 'car'
    obj.visible = false
    w.scene.add(obj)
    parts.set(obj, { wheels, rollers, paint })
  }
  let car,
    id,
    steer = 0
  function tint() {
    const color = w.progress.garage?.paints?.[id] ?? models[id].color
    for (const mat of parts.get(car).paint) {
      mat.color.set(color)
      if (mat.name === 'BodyTrim') mat.color.multiplyScalar(0.71)
    }
  }
  function reset() {
    if (driver) driver.visible = false
    steer = 0
    for (const o of parts.get(car).wheels) o.rotation.y = 0
    w.avatar.pose(0, 0)
  }
  function board() {
    w.combat.reset()
    w.first = false
    w.pitch = 0.27
    w.vy = w.speed = 0
    w.toggleVehicle()
    if (driver) driver.visible = !w.sit && car === touring
  }
  function park() {
    w.toggleVehicle()
    if (!w.ride) reset()
    return !w.ride
  }
  function remove() {
    if (!car) return
    if (w.ride === car) {
      w.ride = null
      w.player.visible = true
      w.vy = w.speed = 0
      reset()
    }
    w.physics.removeVehicle(car)
    const pos = w.vehicles.indexOf(car)
    if (pos !== -1) w.vehicles.splice(pos, 1)
    car.visible = false
  }
  function collect(next, driveOut = false) {
    const [x, z] = driveOut ? pickup.china : [-36, 2]
    const y = w.elevation(x, z) + 0.07
    const obj = next === 'touring' ? touring : kart
    if (car && !w.ride) w.physics.removeVehicle(car)
    if (driveOut && !w.physics.canStand(x, y, z, obj.userData.vehicle)) {
      if (car && !w.ride) w.physics.vehicle(car)
      return false
    }
    remove()
    car = obj
    id = next
    tint()
    car.position.set(x, y, z)
    car.rotation.y = Math.PI
    car.visible = true
    if (driver) driver.visible = false
    w.vehicles.push(car)
    if (driveOut) {
      p.copy(car.position)
      board()
    } else w.physics.vehicle(car)
    return true
  }
  function drive(dt, forward, right) {
    const brake = w.keys.has('Space')
    const drift = brake && right !== 0 && Math.abs(w.speed) > 6
    const cap = models[id].cap
    const desired = drift ? w.speed * 0.84 : brake ? 0 : forward * (forward < 0 ? cap * 0.4 : cap)
    const rate = dt * (brake ? 23 : forward === 0 ? 9.8 : 9)
    w.speed += MathUtils.clamp(desired - w.speed, -rate, rate)
    const yaw =
      car.rotation.y - right * dt * (drift ? 1.52 : 1) * MathUtils.clamp(w.speed * 0.48, -2.75, 2.75)
    w.vy = Math.max(-36, w.vy - 16 * dt)
    delta.set(-Math.sin(yaw) * w.speed, w.vy, -Math.cos(yaw) * w.speed).multiplyScalar(dt)
    const { motion, grounded } = w.physics.move(p, delta, car.userData.vehicle, yaw)
    const x = p.x + motion.x,
      z = p.z + motion.z
    const [x0, x1, z0, z1] = w.bounds
    const ground = w.physics.ground(x, p.y, z, w.floor)
    if (
      x < x0 ||
      x > x1 ||
      z < z0 ||
      z > z1 ||
      ground <= w.floor ||
      footOnly(x, z) ||
      flooded(w, x, ground, z)
    ) {
      w.speed = 0
    } else {
      p.x = x
      p.z = z
      if (Math.hypot(motion.x, motion.z) < Math.abs(w.speed) * dt * 0.2) w.speed = 0
    }
    p.y += motion.y
    w.grounded = grounded && w.vy <= 0
    if (w.grounded) w.vy = 0
    car.position.copy(p)
    car.rotation.y = yaw
    const angle = yaw - w.yaw
    w.yaw += Math.atan2(Math.sin(angle), Math.cos(angle)) * (1 - Math.exp(-4.3 * dt))
    const { wheels, rollers } = parts.get(car)
    steer += (right - steer) * Math.min(1, dt * 13)
    for (const o of wheels) o.rotation.y = -steer * 0.39
    for (const o of rollers)
      o.rotation.x -= (w.speed * dt) / (o.userData.roll_radius || (car === kart ? 0.345 : 0.33))
    if (car === kart) {
      if (drift) tyreMist(car)
      w.player.rotation.y = yaw + Math.PI
      if (clip) w.avatar.ride(clip, dt, (steer + 1) / 2, 0)
    }
  }
  w.drive = drive
  return {
    get id() {
      return id
    },
    get body() {
      return car
    },
    board,
    park,
    collect,
    tint,
  }
}
