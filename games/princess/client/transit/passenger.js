import * as T from 'three/webgpu'
import { uv, time, smoothstep, sin, uniform } from 'three/tsl'
import { routes, stops, cables, fraction } from './routes.js'

function wake() {
  const material = new T.MeshBasicNodeMaterial({
    transparent: true,
    depthWrite: false,
    color: 0xc3ebe6,
    side: T.DoubleSide,
  })
  const motion = uniform(0)
  const u = uv().x,
    v = uv().y.oneMinus()
  const distance = u.sub(0.5).abs().sub(v.mul(0.27).add(0.12)).abs()
  const foam = smoothstep(0.005, v.mul(0.022).add(0.046), distance).oneMinus()
  const ripple = sin(
    v
      .mul(9)
      .sub(time.mul(0.72))
      .mul(2 * Math.PI)
      .add(sin(u.mul(32).sub(v.mul(17))).mul(0.55))
  )
  material.opacityNode = foam
    .mul(smoothstep(0.04, 0.89, ripple).mul(0.45).add(0.24))
    .mul(smoothstep(0, 0.07, v))
    .mul(smoothstep(0.44, 0.98, v).oneMinus())
    .mul(motion)
  const mesh = new T.Mesh(new T.PlaneGeometry(13, 22), material)
  mesh.rotation.x = -Math.PI * 0.5
  mesh.position.z = 14.4
  return { mesh, motion }
}

export function passenger(w, book, ferry, cabin) {
  const hulls = [ferry, cabin]
  const moored = routes[0].stops.map((_, i) => {
    const obj = ferry.clone()
    routes[0].position(i, obj.position)
    obj.rotation.y = i ? Math.PI * 0.5 : -Math.PI * 0.5
    return obj
  })
  const foam = wake()
  ferry.add(foam.mesh)
  ferry.visible = cabin.visible = false
  w.scene.add(ferry, cabin, cables(), ...moored)
  const p = w.player.position
  let trip
  function nearby() {
    if (
      w.vault ||
      w.ride ||
      w.rider.mounted ||
      w.placing ||
      w.photos.active ||
      w.angling.active ||
      w.gather.active ||
      w.swim
    )
      return
    for (const [id, route] of routes.entries()) {
      for (const [bank, s] of route.stops.entries()) {
        if ((p.x - s.x) ** 2 + (p.y - s.height) ** 2 + (p.z - s.z) ** 2 < route.radius ** 2)
          return { id, bank, route, next: route.stops[1 - bank], elapsed: 0, body: hulls[id] }
      }
    }
  }
  function cancel() {
    if (!trip) return
    trip.body.visible = false
    for (const o of moored) o.visible = true
    trip = undefined
    w.keys.clear()
    w.vy = w.speed = 0
  }
  function land() {
    const { id, bank, next } = trip
    const yaw = id ? next.yaw + Math.PI : ((bank ? 1 : -1) * Math.PI) / 2
    const x = next.x + (id ? Math.sin(next.yaw) * 1.49 : 0),
      z = next.z + (id ? Math.cos(next.yaw) * 1.49 : 0)
    w.stream(x, z)
    const h = w.physics.ground(x, next.height, z, w.floor)
    cancel()
    p.set(x, Math.max(next.height, h) + 0.075, z)
    w.player.rotation.y = w.yaw = yaw
    w.pitch = 0.13
    w.grounded = true
    w.swim = false
    book.message('已抵达' + next.name)
  }
  function move(dt) {
    const { id, body, route, bank } = trip
    trip.elapsed += dt
    if (trip.elapsed >= route.duration) return land()
    const f = fraction(trip.elapsed / route.duration, route.ramp)
    const t = bank ? 1 - f : f
    route.position(t, body.position)
    body.rotation.y = route.heading(t) + bank * Math.PI
    if (!id) {
      body.position.y += Math.sin(trip.elapsed * 2.84) * 0.047
      foam.mesh.position.y = 0.425 - body.position.y
      foam.motion.value = T.MathUtils.smoothstep(f, 0.002, 0.07) * (1 - T.MathUtils.smoothstep(f, 0.87, 1))
    }
    p.copy(body.position)
    p.y += id ? 0.079 : 0.58
    w.player.rotation.y = body.rotation.y
    w.avatar.pose(dt, 0)
  }
  function action(key) {
    if (trip) {
      if (key === 'KeyF' && trip.elapsed >= 1) land()
      return true
    }
    if (key !== 'KeyF') return false
    const pending = nearby()
    if (!pending) return false
    if (w.progress.courier?.order?.stage === 'loaded') {
      book.message('请先交付或退回托运货物')
      return true
    }
    w.combat.reset()
    w.rider.finish()
    w.keys.clear()
    w.first = w.swim = false
    w.vy = w.speed = 0
    trip = pending
    if (!trip.id) for (const o of moored) o.visible = false
    trip.body.visible = true
    move(0)
    w.yaw = trip.body.rotation.y
    w.pitch = trip.id ? 0.16 : 0.18
    return true
  }
  function prompt() {
    if (trip)
      return (
        trip.route.title +
        '前往' +
        trip.next.name +
        '　约 ' +
        Math.ceil(trip.route.duration - trip.elapsed) +
        ' 秒　F 直接抵达'
      )
    const here = nearby()
    return here ? 'F　搭乘' + here.route.title + '去往' + here.next.name : ''
  }
  return {
    stops,
    move,
    prompt,
    action,
    cancel,
    get active() {
      return !!trip
    },
    get mode() {
      return trip?.id ? 'cabin' : 'ferry'
    },
    get distance() {
      return trip?.id ? 8.5 : 14
    },
  }
}
