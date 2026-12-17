import * as T from 'three/webgpu'
import {
  mix,
  color,
  uniform,
  positionLocal,
  mx_noise_float,
  smoothstep,
  time,
  vec3,
  normalView,
} from 'three/tsl'

// Two bands of stylised clouds. Camera-relative coordinates keep the horizon fixed.
export function daylight(world) {
  const mat = new T.MeshBasicNodeMaterial({ side: T.BackSide, depthWrite: false, fog: false })
  const d = positionLocal.normalize()
  const noon = uniform(1)
  const sky = mix(color(0xf7decd), color(0xb3ebff), noon)
  const blue = mix(color(0x3658ac), color(0x198ce6), noon)
  const top = mix(sky, blue, smoothstep(0.01, 0.48, d.y))
  const p = d.mul(vec3(4, 7, 4)).add(vec3(time.mul(0.012), 0, 0))
  const density = mx_noise_float(p).add(mx_noise_float(p.mul(2.55)).mul(0.33))
  const mask = smoothstep(0.02, 0.16, d.y).mul(smoothstep(0.08, 0.16, density))
  const clouds = mix(color(0xc1dcff), color(0xfff9f0), smoothstep(0.15, 0.32, density))
  mat.colorNode = world.skyColor ? world.skyColor(d, mask, clouds) : mix(top, clouds, mask)
  const dome = new T.Mesh(new T.SphereGeometry(480, 40, 24), mat)
  dome.renderOrder = -5
  world.scene.add(dome)
  world.noon = noon
  world.ticks.push(() => dome.position.copy(world.player.position))
}

export function contact(world) {
  const c = document.createElement('canvas')
  c.width = c.height = 128
  const ctx = c.getContext('2d'),
    grad = ctx.createRadialGradient(64, 64, 4, 64, 64, 64)
  grad.addColorStop(0, 'rgba(4,12,26,.58)')
  grad.addColorStop(0.48, 'rgba(4,12,26,.32)')
  grad.addColorStop(1, 'rgba(4,12,26,0)')
  ctx.fillStyle = grad
  ctx.fillRect(0, 0, 128, 128)
  const mat = new T.MeshBasicMaterial({ map: new T.CanvasTexture(c), transparent: true, depthWrite: false })
  const patch = new T.Mesh(new T.PlaneGeometry(1.25, 0.85), mat)
  patch.rotation.x = -Math.PI / 2
  if (world.garage) {
    const shadow = patch.clone()
    world.scene.add(shadow)
    world.ticks.push(() => {
      const [car] = world.vehicles
      shadow.visible = !!car && !world.vault
      if (!shadow.visible) return
      shadow.position.copy(car.position)
      shadow.position.y += world.ride ? 0.12 : 0.01
      shadow.rotation.set(-Math.PI / 2, car.rotation.y, 0, 'YXZ')
      shadow.scale.set(2.45, car.userData.vehicle === 'kart' ? 5.2 : 6, 1)
    })
  }
  world.contactPatch = patch
  world.scene.add(patch)
  world.ticks.push(() => {
    const p = world.player.position
    patch.position.set(p.x, world.physics.ground(p.x, p.y, p.z, world.floor) + 0.085, p.z)
    if (world.rider) {
      patch.scale.set(world.rider.mounted ? 1.25 : 1, world.rider.mounted ? 3 : 1, 1)
      patch.rotation.set(-Math.PI / 2, world.rider.mounted ? world.player.rotation.y : 0, 0, 'YXZ')
    }
    patch.visible = !world.transit?.active && !world.first && !world.ride
  })
}

export function reactor() {
  const mat = new T.MeshBasicNodeMaterial()
  const fresnel = normalView.z.abs().oneMinus().pow(1.5)
  const p = positionLocal.mul(8).add(vec3(time.mul(0.3), time.mul(0.48), 0))
  const current = mx_noise_float(p).abs()
  mat.colorNode = mix(color(0x0055df), color(0x5effff), current.mul(1.55))
    .add(smoothstep(0.015, 0.08, current).oneMinus().mul(0.47))
    .add(fresnel)
  return mat
}
