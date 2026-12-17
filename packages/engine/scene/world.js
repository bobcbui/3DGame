import { followCamera } from '../camera/follow.js'
import { radar } from './radar.js'
import * as T from 'three/webgpu'
import { contact, daylight } from '../environment/lighting.js'
import { dispose } from '../assets/assets.js'
const vec = new T.Vector3()
export class World {
  constructor(entry, physics, avatar, reward) {
    this.entry = entry
    this.bounds = [...entry.bounds]
    this.id = entry.id
    this.scene = new T.Scene()
    this.player = avatar.group
    this.avatar = avatar
    this.physics = physics

    this.reward = reward
    this.enemies = []
    this.vehicles = []
    this.ticks = []
    this.cameraUpdates = []
    this.clean = []
    this.keys = new Set()
    this.health = 100
    this.yaw = 0
    this.pitch = -0.055
    this.distance = 4.1
    this.floor = 0
    this.vy = 0
    this.elapsed = 0
    this.cooldown = 0
    this.speed = 0
    const dark = entry.night
    this.scene.background = new T.Color(entry.background ?? (dark ? 0x273f68 : 0x92d2ff))
    this.scene.fog = new T.FogExp2(dark ? 0x243d68 : 0x9fcdff, entry.fogDensity ?? 0.006)
    this.sun = new T.DirectionalLight(0xfff5df, 2.1)
    this.sun.position.set(-8, 14, 8)
    this.ambient = new T.HemisphereLight(0xe3f3ff, 0xffcbab, dark ? 1.3 : 1.85)
    this.scene.add(this.ambient, this.sun)
    this.beam = new T.Mesh(
      new T.CylinderGeometry(0.035, 0.068, 1, 8),
      new T.MeshBasicMaterial({ color: 0x83fffb })
    )
    this.beam.visible = false
    this.scene.add(this.beam)
  }
  async load() {
    const { create } = await this.entry.load()
    await create(this)
    if (!this.entry.night) daylight(this)
    contact(this)
    this.radar = document.getElementById('radar')
    this.radar.classList.remove('expanded')
    radar(this, this.radar)
    this.vehicles.forEach((v) => this.physics.vehicle(v))
    this.scene.add(this.player)
    console.info(this.id, 'Rapier colliders', this.physics.size())
  }
  spawn(x, z, surfaceY) {
    this.switchView = undefined
    this.transit?.cancel()
    this.photos?.stop()
    this.angling?.stop()
    this.courier?.travel(x, z)
    this.rider?.finish()
    this.autoRun = this.crouched = false
    this.combat?.reset()
    this.start = new T.Vector3(x, 0, z)
    this.physics.start(this.floor)
    this.stream?.(x, z)
    const h = surfaceY ?? this.physics.ground(x, (this.elevation?.(x, z) ?? 0) + 0.1, z, this.floor)
    this.player.position.set(x, Math.max(h + 0.06, (this.water ?? -Infinity) - 0.38), z)
    this.vy = 0
    this.swim = false
    this.airTime = 0
    this.player.rotation.y = 0
  }
  near(x, z, r) {
    const p = this.player.position
    return Math.hypot(p.x - x, p.z - z) <= r
  }
  vehicleNear() {
    return this.vehicles.find((v) => v.position.distanceTo(this.player.position) < 4)
  }
  toggleVehicle() {
    if (this.ride) {
      if (this.airborne) return
      const exit = this.physics.dismount(this.ride, this.floor)
      if (!exit) return
      this.player.position.copy(exit)
      this.ride = null
      this.player.visible = true
      this.speed = 0
    } else if (this.vehicleNear()) {
      this.ride = this.vehicleNear()
      this.physics.board(this.ride)
      this.yaw = this.ride.rotation.y
      this.player.position.copy(this.ride.position)
      this.player.visible = false
    }
  }
  pulse(start, foe) {
    foe.health -= this.power ?? 1
    this.onPulse?.(foe)
    if (foe.health <= 0) {
      foe.obj.visible = false
      if (this.defeated) this.defeated(foe)
      else this.reward(1)
    }
    const to = foe.obj.position.clone().add(new T.Vector3(0, 0.38, 0))
    this.beam.position.lerpVectors(start, to, 0.5)
    this.beam.scale.y = start.distanceTo(to)
    this.beam.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), to.sub(start).normalize())
    this.beam.visible = true
    this.beamUntil = this.elapsed + 0.095
  }
  cast(focus) {
    if (this.fire) return this.fire()
    if (this.combat) return this.combat.cast(0, focus)
    if (this.placing || this.gather?.active || this.cooldown > 0 || !this.enemies.length) return
    const start = this.player.position.clone().add(new T.Vector3(0, 1, 0))
    const forward = new T.Vector3(-Math.sin(this.yaw), 0, -Math.cos(this.yaw))
    let best = Infinity,
      foe
    for (const f of this.enemies) {
      if (!f.obj.visible || (focus && focus !== f)) continue
      const delta = vec.subVectors(f.obj.position, start).setY(0)
      const d = delta.length(),
        cos = delta.normalize().dot(forward)
      const score = (1 - cos) * 20 + d * 0.05
      if (
        d < 23 &&
        (focus || cos > 0.91 || d < 3) &&
        score < best &&
        this.physics.clear(start, f.obj.position)
      ) {
        best = score
        foe = f
      }
    }
    if (foe) {
      this.pulse(start, foe)
      this.cooldown = this.interval ?? 0.25
    }
  }
  press(k) {
    if (this.controls?.key(k)) return
    if (this.net?.action(k) || this.action?.(k)) return
    if (k === 'KeyF') this.toggleVehicle()
    if (k === 'KeyE') this.interact?.()
    if (k === 'KeyB' || k === 'KeyG') this.build?.(k === 'KeyG')
    if (/^Digit[123]$/.test(k)) this.lane?.(+k.slice(-1) - 1)
    if (k === 'KeyM') {
      this.chart = !this.chart
      this.radar.classList.toggle('expanded', this.chart)
    }
    if (!this.controls && k === 'KeyV') {
      this.first = !this.first
      this.switchView?.()
    }
    if (k === 'KeyT') {
      if (this.ride) {
        this.toggleVehicle()
        if (this.ride) return
      }
      this.spawn(this.start.x, this.start.z)
      this.vy = 0
    }
    if (k === 'Space' && this.grounded && !this.ride) this.vy = 5.8
  }
  move(dt) {
    const p = this.player.position
    const held = (a, b) => Number(this.keys.has(a) || this.keys.has(b))
    const f = (this.autoRun ? 1 : held('KeyW', 'ArrowUp')) - held('KeyS', 'ArrowDown')
    let r = held('KeyD', 'ArrowRight') - held('KeyA', 'ArrowLeft')
    if (this.transit?.active) return this.transit.move(dt)
    if (this.rider?.mounted) return this.rider.move(dt, f, r)
    if (this.ride && this.drive) return this.drive(dt, f, r)
    if (this.ride?.userData.vehicle === 'plane') {
      this.fly(dt, f, r)
      return
    }
    const boat = this.ride?.userData.vehicle === 'boat'
    if (this.ride) {
      const brake = this.keys.has('Space')
      const target = brake || this.outOfFuel ? 0 : f * (f < 0 ? 5.2 : boat ? 14.3 : 19.5)
      const acceleration = brake ? 24 : f * this.speed < 0 ? 23 : f === 0 ? 4.5 : f < 0 ? 15 : 8.1
      this.speed += T.MathUtils.clamp(target - this.speed, -acceleration * dt, acceleration * dt)
      this.yaw -= r * dt * (boat ? 1.14 : 2.05) * T.MathUtils.clamp(this.speed / 4, -1, 1)
      this.ride.rotation.y = this.yaw
      r = 0
    }
    const normal = this.swim || this.autoRun ? 3.35 : 2.1
    const pace = this.crouched ? 1.65 : (held('ShiftLeft', 'ShiftRight') ? 6.4 : normal) * (this.pace ?? 1)
    const velocity = vec.set(r, 0, -f).normalize().multiplyScalar(pace)
    if (this.ride) velocity.set(0, 0, -this.speed)
    velocity.applyAxisAngle(T.Object3D.DEFAULT_UP, this.yaw)
    const facing = this.combat?.steer(velocity, dt)
    if (!facing && !this.ride && velocity.lengthSq() > 0.01) {
      const angle = Math.atan2(-velocity.x, -velocity.z)
      const delta = angle - this.player.rotation.y
      this.player.rotation.y += Math.atan2(Math.sin(delta), Math.cos(delta)) * Math.min(1, dt * 17)
    }
    const [x0, x1, z0, z1] = this.bounds

    const speed = velocity.length()
    this.vy =
      this.swim && !this.ride
        ? T.MathUtils.clamp((this.water - 0.42 - p.y) * 5, -1.8, 1.8)
        : Math.max(-36, this.vy - dt * 16)
    const delta = velocity.multiplyScalar(dt)
    delta.y = boat ? 0 : this.vy * dt
    const { motion, grounded } = this.physics.move(
      p,
      delta,
      boat ? 'boat' : this.ride ? 'car' : this.crouched ? 'crouch' : 'walk',
      this.yaw
    )
    const x = T.MathUtils.clamp(p.x + motion.x, x0, x1),
      z = T.MathUtils.clamp(p.z + motion.z, z0, z1)
    const distance = Math.hypot(x - p.x, z - p.z)
    const next = this.physics.ground(x, p.y, z, this.floor)
    if (!this.ride || (boat ? next <= -1.21 : next >= -0.65)) {
      p.x = x
      p.z = z
      p.y = boat ? this.water : p.y + motion.y
    } else {
      this.vy = 0
      this.speed = 0
    }
    if (this.ride && !boat && Math.hypot(motion.x, motion.z) < speed * dt * 0.2) this.speed *= 0.7
    this.grounded = boat || (grounded && this.vy <= 0)
    if (this.grounded || (this.vy > 0 && motion.y < delta.y * 0.5)) this.vy = 0
    this.swim =
      !this.ride && this.water !== undefined && next < this.water - 0.34 && p.y < this.water + 0.08
    if (this.ride) this.ride.position.copy(p)
    // Use resolved travel so a wall or a glancing collision shortens the step.
    const gaitSpeed = this.swim || this.ride || !dt ? speed : Math.min(speed, distance / dt)
    // Rapier can lose contact for a few ticks going down a step. Real jumps start immediately.
    this.airTime = this.grounded || this.swim ? 0 : (this.airTime ?? 0) + dt
    this.avatar.pose(dt, gaitSpeed, this.vy > 0 || this.airTime > 0.08, this.swim)
    this.gather?.pose?.(speed)
    this.combat?.pose?.(speed)
    this.controls?.posture.pose(this.crouched, dt)
  }
  update(dt, camera) {
    this.stream?.(this.player.position.x, this.player.position.z)
    this.elapsed += dt
    this.cooldown -= dt
    if (this.elapsed > this.beamUntil) this.beam.visible = false
    if (!this.controls && this.keys.has('Mouse')) this.cast()
    const steps = Math.ceil(dt / 0.0167)
    for (let i = 0; i < steps; i++) {
      this.physics.advance(dt / steps)
      this.controls?.posture.undo()
      if (!this.net?.step(dt / steps)) this.move(dt / steps)
    }
    for (const tick of this.ticks) tick(this.elapsed, dt)
    const d = this.view ? this.view(camera) : followCamera(this, camera)
    for (const update of this.cameraUpdates) update(camera)
    this.gather?.aim(camera)
    const seated = this.ride && this.ride.userData.vehicle !== 'kart'
    if (seated && this.sit) this.sit(this.avatar, this.ride, !!this.net?.passenger, dt)
    this.player.visible = (!seated || !!this.sit) && !this.first && d > 0.65
  }
  destroy() {
    this.player.removeFromParent()
    this.player.visible = true
    this.keys.clear()
    this.clean.forEach((fn) => fn())
    this.physics.destroy()
    dispose(this.scene)
  }
}
