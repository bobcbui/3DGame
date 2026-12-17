import * as T from 'three/webgpu'
import { avatar } from '@niumaverse/character/avatar.js'
import { choose, validate } from '@niumaverse/character/record.js'
import { pickup, steward } from '../../shared/courier/orders.mjs'
export function stewardProfile(db) {
  const c = validate(db, 'male', { name: '管家安德', body_height: 58 })
  choose(db.male, c, 'hair', 1)
  c.wardrobe = { top: 'night_jacket', pants: 'cargo', shoes: 'ink_shoes' }
  return c
}
export function scenery(w, flowers, porcelain, car) {
  const [x, z] = steward,
    y = w.elevation(x, z)
  const box = [x, y + 0.83, z, 0.5, 1.66, 0.5, 0]
  w.buildings.push(box)
  w.physics.prop(...box)
  let actor,
    loading = false,
    ended = false,
    idle = 0
  // Lazy-load the male rig only when the player approaches the town.
  async function meet() {
    loading = true
    const npc = await avatar(w.studio, stewardProfile(w.studio), w.physics.compute)
    if (ended) return npc.dispose()
    actor = npc
    actor.group.position.set(x, y, z)
    actor.group.rotation.y = Math.PI + 0.2
    actor.group.name = '管家安德'
    actor.pose(0.1, 0)
    w.scene.add(actor.group)
  }
  w.ticks.push((_time, dt) => {
    const near = !w.vault && w.near(x, z, 78)
    if (near && !loading && w.studio)
      meet().catch((err) => {
        if (!ended) {
          w.loadError = err
          console.error(err)
        }
      })
    if (!actor) return
    actor.group.visible = near
    if (near && w.near(x, z, 24)) {
      idle += dt
      if (idle >= 0.08) {
        actor.pose(idle, 0)
        idle = 0
      }
    }
  })
  w.clean.push(() => {
    ended = true
    actor?.dispose()
  })
  function display(model, [a, b], angle) {
    model.position.set(a, w.elevation(a, b), b)
    model.rotation.y = angle
    w.scene.add(model)
  }
  const bouquet = flowers.clone(),
    crate = porcelain.clone()
  display(flowers, pickup.flowers, 0.22)
  display(porcelain, [-39.4, 5.4], -0.31)
  bouquet.position.set(-0.29, 1.62, -0.45)
  bouquet.scale.setScalar(0.82)
  w.rider.horse.add(bouquet)
  crate.position.set(0, 1.53, 0.28)
  car.add(crate)
  const crack = new T.Line(
    new T.BufferGeometry().setFromPoints(
      [
        [0.2, 0.5, 0.071],
        [0.24, 0.44, 0.111],
        [0.21, 0.4, 0.15],
        [0.25, 0.35, 0.155],
      ].map((v) => new T.Vector3(...v))
    ),
    new T.LineBasicMaterial({ color: 0x573e39 })
  )
  crate.add(crack)
  return (order, quality) => {
    bouquet.visible = order?.stage === 'loaded' && order.kind === 'flowers'
    crate.visible = order?.stage === 'loaded' && order.kind === 'china'
    crack.visible = quality < 85
  }
}
