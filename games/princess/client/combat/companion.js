import * as T from 'three/webgpu'
import { pets, petDamage } from '../../shared/combat/loadout.mjs'
import { inHall } from '../../shared/home/catalog.mjs'

function flyer(source, pet, hunt) {
  // Both original flying species use static mesh parts with articulated wings.
  const mesh = source.clone(),
    body = new T.Group()
  const wing = mesh.getObjectByName('WingR')
  // glTF with multiple materials represents WingR as a group of primitives.
  const halfSpan = new T.Box3().setFromObject(wing).max.x
  const scale = 0.76 / (2 * halfSpan)
  mesh.scale.setScalar(scale)
  mesh.position.y = -wing.position.y * scale
  body.add(mesh)
  const idle = hunt.clips(pet.kind).find((c) => c.name === 'Idle')
  const mixer = new T.AnimationMixer(mesh)
  // Root translation comes from flight here. Only use the authored limb tracks.
  const clip = new T.AnimationClip(
    'hover',
    idle.duration,
    idle.tracks.filter((t) => !t.name.startsWith('.') && !t.name.startsWith('Wildling.'))
  )
  mixer.clipAction(clip).play()
  const stars = new T.Group(),
    gem = new T.OctahedronGeometry(0.047),
    tint = new T.MeshBasicMaterial({ color: pet.tint })
  for (const side of [-1, 0, 1]) {
    const jewel = new T.Mesh(gem, tint)
    jewel.scale.setScalar(side ? 0.56 : 1)
    jewel.scale.y *= 1.45
    jewel.position.set(side * 0.098, Math.abs(side) * 0.028, 0)
    stars.add(jewel)
  }
  stars.position.y = pet.kind === 21 ? -0.204 : -0.165
  body.add(stars)
  function animate(t, dt, speed, kick) {
    const pace = T.MathUtils.smoothstep(speed, 0.2, 7)
    const beat = (pet.kind === 21 ? 3.3 : 2.25) + 0.82 * pace + 0.85 * kick
    mixer.update(dt * beat * clip.duration)
    body.rotation.x = 0.11 * pace - 0.14 * kick + 0.034 * Math.sin(mixer.time * 3)
    body.rotation.z = 0.055 * Math.sin(t * 1.76)
    body.position.y = 0.041 * Math.sin(t * 2.63) - 0.012 * Math.cos(mixer.time * 3)
    body.position.z = -0.093 * Math.sin(Math.PI * kick * kick)
    stars.rotation.set(0.26, t * 1.83, 0.13 * Math.sin(t * 2.1))
    stars.scale.setScalar(1 + 0.09 * Math.sin(t * 3) + 0.36 * kick)
  }
  return {
    body,
    animate,
    dispose() {
      mixer.stopAllAction()
      mixer.uncacheRoot(mesh)
      gem.dispose()
      tint.dispose()
      body.removeFromParent()
    },
  }
}

export function companion(w, book, hunt, herd) {
  const root = new T.Group()
  root.name = 'EstateCompanion'
  root.visible = false
  w.scene.add(root)
  const recent = new Map(),
    speed = new T.Vector3(),
    last = new T.Vector3()
  const current = () => w.progress.combat
  let pet,
    view,
    focus,
    revision = 0,
    readyAt = 0,
    checkAt = 0,
    clearance = 1,
    climb = 0,
    kick = 0,
    thinkAt = 0
  function forget() {
    recent.clear()
    focus = null
    speed.setScalar(0)
    root.visible = false
    kick = 0
  }
  async function refresh() {
    const next = pets.find((p) => p.id === current().pet)
    if (!current().assist) {
      recent.clear()
      focus = null
    }
    if (pet === next) return
    const request = ++revision
    view?.dispose()
    view = null
    pet = next
    forget()
    if (!pet) return
    readyAt = Math.max(readyAt, w.elapsed + 0.36)
    try {
      const source = await herd.model(hunt.species[pet.kind][1])
      if (request !== revision) return
      view = flyer(source, pet, hunt)
      root.add(view.body)
    } catch (error) {
      if (request !== revision) return
      book.message('伙伴资源加载失败，请收回后重新出战')
      console.error(error)
    }
  }
  function engage(f) {
    if (!pet || !current().assist || !f || f.practice || f.shielded || f.health <= 0) return
    if (!recent.size) readyAt = Math.max(readyAt, w.elapsed + 0.32)
    recent.set(f, w.elapsed + 8)
    thinkAt = 0
  }
  function choose(p, t) {
    let best = Infinity,
      target = null
    for (const [f, until] of recent) {
      if (
        t >= until ||
        f.shielded ||
        f.health <= 0 ||
        !f.obj.visible ||
        !w.enemies.includes(f) ||
        !!f.run !== !!w.vault
      ) {
        recent.delete(f)
        continue
      }
      const pos = f.obj.position
      let d = pos.distanceToSquared(p)
      if (d > 400 || !w.physics.clear(p.clone().add(new T.Vector3(0, 1.3, 0)), pos)) continue
      if (f === w.target) d = -2
      else if (f === focus) d = -1
      if (d < best) {
        target = f
        best = d
      }
    }
    return target
  }
  function follow(t, dt, p) {
    const yaw = w.player.rotation.y
    const forward = new T.Vector3(-Math.sin(yaw), 0, -Math.cos(yaw))
    const shoulder = p.clone()
    shoulder.y += 1.42
    const snap = !root.visible
    let nearest = 4.6
    for (const f of w.enemies) if (f.health > 0) nearest = Math.min(nearest, p.distanceTo(f.obj.position))
    const rise = 1.13 * (1 - T.MathUtils.smoothstep(nearest, 2.5, 4.6))
    climb = snap ? rise : T.MathUtils.damp(climb, rise, rise > climb ? 13 : 4, dt)
    const offset = new T.Vector3(forward.z, 0, -forward.x)
      .multiplyScalar(1.18 + 0.08 * Math.sin(t * 1.6))
      .addScaledVector(forward, focus ? 0.46 : -0.24)
    offset.y = 0.12 + climb + 0.085 * Math.sin(t * 2.35)
    if (snap || t >= checkAt) {
      const d = offset.length()
      const hit = w.physics.pick(shoulder, offset.clone().normalize(), d)
      clearance = hit ? T.MathUtils.clamp((hit.distance - 0.24) / d, 0, 1) : 1
      checkAt = t + 0.09
    }
    const goal = shoulder.addScaledVector(offset, clearance)
    goal.y += (1 - clearance) * 0.76
    if (snap || root.position.distanceToSquared(goal) > 49) {
      root.position.copy(goal)
      root.rotation.y = yaw + Math.PI
      speed.setScalar(0)
    } else {
      // Closed-form critically damped motion at the original follow rate.
      const lag = root.position.clone().sub(goal),
        blend = Math.exp(-11 * dt)
      const change = speed.clone().addScaledVector(lag, 11).multiplyScalar(dt)
      root.position.copy(goal).addScaledVector(lag.add(change), blend)
      speed.addScaledVector(change, -11).multiplyScalar(blend)
    }
    last.copy(p)
    const direction = focus
      ? focus.obj.position.clone().sub(root.position)
      : speed.lengthSq() > 1
        ? speed
        : forward
    const delta = Math.atan2(direction.x, direction.z) - root.rotation.y
    root.rotation.y += Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-12 * dt))
    root.visible = true
    kick = Math.max(0, kick - dt / 0.34)
    view.animate(t, dt, speed.length(), kick)
  }
  w.ticks.push((t, dt) => {
    if (!view) return
    const p = w.player.position
    if (!w.combat.available() || w.ride || (!w.vault && inHall(p.x, p.z))) {
      if (root.visible || recent.size) forget()
      return
    }
    if (root.visible && last.distanceToSquared(p) > 64) forget()
    if (recent.size && t >= thinkAt) {
      thinkAt = t + 0.12
      focus = choose(p, t)
    }
    follow(t, dt, p)
    if (
      !focus ||
      t < readyAt ||
      !current().assist ||
      focus.shielded ||
      focus.health <= 0 ||
      !w.enemies.includes(focus) ||
      recent.get(focus) <= t ||
      p.distanceToSquared(focus.obj.position) > 400
    )
      return
    readyAt = t + 0.14
    if (!w.physics.clear(root.position, focus.obj.position)) return
    const end = focus.obj.position.clone()
    end.y += Math.min(1.6, focus.size * 0.56)
    const duration = T.MathUtils.clamp(end.distanceTo(root.position) / 44, 0.11, 0.32)
    w.combat.petEffect?.(root.position, end, pet.tint, duration)
    if (w.sharedHunt && !focus.run) w.sharedHunt.assist(focus, pet.id)
    else w.combat.hit(focus, petDamage(pet, book.level()), false, false, duration)
    kick = 1
    readyAt = t + pet.interval
  })
  w.clean.push(() => {
    revision++
    forget()
    view?.dispose()
    root.removeFromParent()
  })
  refresh()
  return {
    refresh,
    forget,
    engage,
    get visible() {
      return root.visible ? pet?.name : ''
    },
  }
}
