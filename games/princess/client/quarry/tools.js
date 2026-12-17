import * as T from 'three/webgpu'
import { archive, glb, dispose } from '@niumaverse/engine/assets/assets.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'
import { mountBar } from './Bar.tsx'

// The animation bank and the right-hand socket come from the same Studio rig
// as the character wearing the player's saved outfit.
export async function equipTools(w, hud) {
  const actor = w.avatar,
    tool = w.gather
  const rig = await archive('rigs/gathering/gather-' + actor.bank + '.rig')
  const clips = Object.fromEntries(Object.keys(rig.meta.clips).map((k) => [k, decodeMotion(rig, actor, k)]))
  const library = await glb('gathering')
  const bar = mountBar(hud)
  const hand = w.player.getObjectByName('J_Bip_R_Hand')
  const grip = new T.Group()
  grip.name = 'GatheringGrip'
  grip.rotation.x = -Math.PI / 2
  grip.position.set(0.073, -0.022, 0.003)
  hand.add(grip)
  const drops = new Map()
  const fallback = new T.Mesh(
    new T.OctahedronGeometry(0.14),
    new T.MeshLambertMaterial({ color: 0x7affde })
  )
  let current = '',
    action = null,
    start = 0,
    cache = null
  const reticle = hud.querySelector('#reticle')
  function attach() {
    const id = tool.active && tool.stocked() ? tool.item() : ''
    if (current === id) return
    action = null
    current = id
    grip.clear()
    const model = library.getObjectByName(id)
    if (!id || !model) return
    const item = model.clone()
    if (['pickaxe', 'axe', 'shovel', 'spade'].includes(id)) item.rotateY(1.15)
    grip.add(item)
  }
  function sync() {
    const rows = w.groundDB.earth().drops
    if (cache === rows) return
    cache = rows
    const keep = new Set(rows)
    for (const [row, obj] of drops)
      if (!keep.has(row)) {
        obj.removeFromParent()
        drops.delete(row)
      }
    for (const row of rows) {
      if (drops.has(row)) continue
      const source = library.getObjectByName(row.item) ?? fallback
      const obj = source.clone()
      obj.scale.multiplyScalar(1.45)
      obj.position.set(row.x, row.y, row.z)
      w.scene.add(obj)
      drops.set(row, obj)
    }
  }
  tool.refresh = () => {
    attach()
    bar.draw(tool.active, tool.bar(), w.bag)
    reticle.hidden = !tool.active && !w.enemies.length
  }
  tool.swing = () => {
    start = w.elapsed
    action = ['axe', 'pickaxe'].includes(current)
      ? clips.heavy
      : ['spade', 'shovel'].includes(current)
        ? clips.scoop
        : clips.dig
  }
  tool.pose = (speed) => {
    if (!tool.active || w.swim || !w.grounded) return
    attach()
    const time = w.elapsed - start
    if (action && time < action.duration) actor.playTool(action, time, speed > 0.1)
    else if (current) {
      const upright =
        ['torch', 'sapling', 'fruit', 'glass', 'herb'].includes(current) || current.endsWith('_block')
      actor.playTool(upright ? clips.upright : clips.carry, w.elapsed % 1, true)
    }
  }
  w.ticks.push((t) => {
    if (tool.active) tool.refresh()
    sync()
    for (const [r, obj] of drops) {
      obj.visible = !w.vault && w.player.position.distanceToSquared(r) < 54 ** 2
      if (!obj.visible) continue
      obj.position.y = r.y + 0.12 + 0.05 * Math.sin(t * 2.5 + r.z)
      obj.rotation.y = t * 1.5
    }
  })
  w.clean.push(() => {
    grip.removeFromParent()
    for (const obj of drops.values()) obj.removeFromParent()
    bar.dispose()
    dispose(library)
    dispose(fallback)
  })
}
