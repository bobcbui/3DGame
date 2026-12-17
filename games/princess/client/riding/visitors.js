import { horseRig } from './horse.js'

// Capture templates before adding the local wake, paint and courier cargo.
// Remote scenery is visual only. Only the local rider creates a physics body.
export function visitors(w, riding, { horse, kart, car, ferry, cabin }) {
  const models = { kart: kart.clone(), car: car.clone(), ferry: ferry.clone(), cabin: cabin.clone() }
  return (m) => {
    const clean = []
    const bodies = new Map()
    let mount, clip
    function create(mode) {
      if (mode === 'horse') {
        mount = horseRig(
          { scene: w.scene, avatar: m.actor, bag: {}, grounded: true, clean },
          horse,
          riding.saddle(m.actor)
        )
        return mount.root
      }
      const body = models[mode].clone()
      if (mode === 'kart') clip = riding.steering(m.actor)
      const driver = body.getObjectByName('TrafficDriver')
      if (driver) driver.visible = false
      w.scene.add(body)
      clean.push(() => body.removeFromParent())
      return body
    }
    return {
      animate(dt) {
        for (const b of bodies.values()) b.visible = false
        if (!m.visible || (m.mode !== 'horse' && !Object.hasOwn(models, m.mode))) return false
        if (!bodies.has(m.mode)) bodies.set(m.mode, create(m.mode))
        const b = bodies.get(m.mode)
        b.visible = true
        b.position.copy(m.at)
        b.rotation.y = m.heading
        if (m.mode === 'horse') {
          b.rotation.y -= Math.PI
          mount.animate(dt, m.speed, true)
        } else if (m.mode === 'kart') {
          m.actor.group.rotation.y += Math.PI
          m.actor.ride(clip, dt, 0.5, 0)
        } else if (m.mode === 'car') {
          w.sit(m.actor, b, false, dt)
        } else {
          b.position.y -= m.mode === 'cabin' ? 0.079 : 0.58
          m.actor.pose(dt, 0)
        }
        return true
      },
      dispose() {
        for (const fn of clean) fn()
      },
    }
  }
}
