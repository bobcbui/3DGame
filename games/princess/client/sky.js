import * as T from 'three/webgpu'
import { color, hash, mix, smoothstep, uniform, vec3 } from 'three/tsl'
import { caption } from './clock.ts'

const ease = T.MathUtils.smoothstep
const up = new T.Vector3(0, 1, 0)
const tau = 2 * Math.PI
function orbit(dir, angle) {
  const a = Math.cos(angle),
    b = Math.sin(angle)
  return dir.set(0.82 * a - 0.405 * b, 0.71 * b, 0.572 * a + 0.58 * b).normalize()
}

// A direction-based star field remains fixed when the player travels between tiles.
function stars(d) {
  const cell = d.mul(126)
  const seed = cell
    .floor()
    .add(130)
    .dot(vec3(1, 263, 69169))
  const brightness = smoothstep(0.933, 1, hash(seed))
  const point = smoothstep(0.045, 0.26, cell.fract().sub(0.5).length()).oneMinus()
  return brightness.mul(point).mul(smoothstep(0.02, 0.24, d.y))
}

export function sunCycle(w) {
  const sun = uniform(new T.Vector3()),
    moon = uniform(new T.Vector3())
  const day = uniform(1),
    dusk = uniform(0)
  const water = uniform(new T.Color())
  const lunar = new T.DirectionalLight(0xadcbff, 0)
  w.scene.add(lunar)
  w.skyColor = (d, mask, clouds) => {
    const light = d.dot(sun).max(0),
      silver = d.dot(moon).max(0)
    const horizon = mix(mix(color(0x426399), color(0xb3ebff), day), color(0xffb486), dusk)
    const high = mix(mix(color(0x091839), color(0x198ce6), day), color(0x5258a1), dusk)
    const sky = mix(horizon, high, smoothstep(0.005, 0.48, d.y))
      .add(color(0xceedff).mul(stars(d)).mul(day.oneMinus()))
      .add(color(0xffd393).mul(light.pow(35)).mul(dusk.add(0.16)))
      .add(
        color(0xfff9cb)
          .mul(smoothstep(0.9988, 0.9992, light))
          .mul(1.8)
      )
      .add(color(0x96beff).mul(silver.pow(68)).mul(0.4))
      .add(color(0xfff6de).mul(smoothstep(0.9984, 0.9988, silver)))
    const ink = mix(mix(color(0x314982), color(0xffffff), day), color(0xffbdad), dusk)
    return mix(sky, clouds.mul(ink), mask.mul(day.mul(0.35).add(0.65)))
  }

  const time = document.createElement('small')
  time.id = 'estate-clock'
  document.getElementById('zone').after(time)
  w.clean.push(() => time.remove())
  const glass = new Map(),
    sockets = new Map(),
    sconces = new Set(),
    lights = []
  const tint = new T.Color()
  let strength = 0,
    previous,
    next = 0
  function updateLamps() {
    const here = w.player.position
    const near = []
    if (strength > 0.001 && !w.vault) {
      for (const v of sockets.values()) if (here.distanceToSquared(v) < 40 ** 2) near.push(v)
      near.sort((a, b) => here.distanceToSquared(a) - here.distanceToSquared(b))
      if (near.length && !lights.length) {
        for (let i = 0; i < 6; i++) {
          const light = new T.PointLight(0xffb66c, 0, 8)
          w.scene.add(light)
          lights.push(light)
        }
      }
    }
    for (const [i, light] of lights.entries()) {
      const indoor = sconces.has(near[i])
      light.decay = indoor ? 1.35 : 2
      light.intensity = near[i] ? strength * (indoor ? 2.3 : 12) : 0
      if (near[i]) light.position.copy(near[i])
    }
  }

  function update() {
    const now = performance.now()
    if (now < next && previous === w.vault) return
    next = now + 200
    previous = w.vault
    const hour = w.clock.hours()
    const label = caption(hour)
    if (time.textContent !== label) time.textContent = label
    const { ambient, sun: key } = w
    if (w.vault) {
      lunar.intensity = 0
      key.position.set(-8, 14, 8)
      key.color.setHex(0xfff5df)
      if (w.visits?.inside) key.intensity = 2.1
      ambient.intensity = 1.85
      ambient.color.setHex(0xe3f3ff)
      ambient.groundColor.setHex(0xffcbab)
      updateLamps()
      return
    }
    const angle = ((hour - 6) * tau) / 24,
      altitude = Math.sin(angle)
    const daylight = (day.value = ease(altitude, -0.29, 0.28))
    const twilight = (dusk.value = 1 - ease(Math.abs(altitude), 0.025, 0.42))
    key.position.copy(orbit(sun.value, angle))
    lunar.position.copy(
      orbit(moon.value, angle + (tau * 35) / 1440)
        .negate()
        .applyAxisAngle(up, (tau * 32.92) / 360)
    )
    key.intensity = 2.1 * ease(altitude, -0.32, 0.42)
    key.color.setHex(0xffbb8d).lerp(tint.setHex(0xfff5df), ease(altitude, 0, 0.6))
    lunar.intensity = 0.86 * (1 - ease(altitude, -0.43, -0.03))
    ambient.intensity = 1.2 + 0.65 * daylight + 0.4 * twilight
    ambient.color
      .setHex(0x8baff2)
      .lerp(tint.setHex(0xe3f3ff), daylight)
      .lerp(tint.setHex(0xffdac8), twilight * 0.72)
    ambient.groundColor.setHex(0x737ca7).lerp(tint.setHex(0xffcbab), daylight)
    const fog = w.scene.fog
    fog.color
      .setHex(0x426399)
      .lerp(tint.setHex(0xbbdef3), daylight)
      .lerp(tint.setHex(0xf1b29c), twilight * 0.86)
    fog.far = 285 + 100 * daylight
    water.value
      .setHex(0x495e9d)
      .lerp(tint.setHex(0xffffff), daylight)
      .lerp(tint.setHex(0xffc4bd), twilight * 0.55)
    const level = 1 - ease(altitude, -0.14, 0.25)
    if (strength !== level) {
      strength = level
      for (const [m, peak] of glass) m.emissiveIntensity = strength * peak
    }
    updateLamps()
  }
  w.ticks.push(update)
  return {
    refresh() {
      next = 0
      update()
    },
    water,
    day,
    bindGlass(model) {
      model.traverse((o) => {
        const m = o.material
        if (!m?.emissive || glass.has(m)) return
        const lantern =
          /^(Honey lantern glass|Moonbridge lantern glass|Landmark_garden_glass|Amber lantern)$/.test(
            m.name
          )
        if (!lantern && !/^(Lake glass|Moonbridge amber glass)$/.test(m.name)) return
        const peak = lantern ? 1.55 : 0.82
        glass.set(m, peak)
        m.emissive.setHex(lantern ? 0xffac49 : 0xffbb69)
        m.emissiveIntensity = strength * peak
      })
    },
    // The permanent castle batches multiple lanterns into each glass mesh.
    mountCastle(obj) {
      obj.traverse((o) => {
        if (o.material?.name !== 'Amber lantern') return
        const points = o.geometry.getAttribute('position')
        const clusters = []
        for (let i = 0; i < points.count; i++) {
          const v = new T.Vector3().fromBufferAttribute(points, i)
          let cluster = clusters.find((c) => c.anchor.distanceToSquared(v) < 0.8 ** 2)
          if (!cluster) {
            cluster = { anchor: v, bounds: new T.Box3() }
            clusters.push(cluster)
          }
          cluster.bounds.expandByPoint(v)
        }
        for (const c of clusters) {
          const at = o.localToWorld(c.bounds.getCenter(new T.Vector3()))
          sconces.add(at)
          sockets.set(c, at)
        }
      })
    },
    mountLamp(obj) {
      obj.traverse((o) => {
        if (sockets.has(obj) || !glass.has(o.material)) return
        if (!o.geometry.boundingBox) o.geometry.computeBoundingBox()
        sockets.set(obj, o.localToWorld(o.geometry.boundingBox.getCenter(new T.Vector3())))
      })
    },
    unmountLamp(obj) {
      sockets.delete(obj)
    },
  }
}
