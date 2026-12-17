import * as T from 'three/webgpu'
import rules from '../../../../content/rules/combat.json' with { type: 'json' }

// The three racks and post already belong to streamed scenery. Only the moving
// targets and the third display were procedural in the original scene.
function plate() {
  const stand = new T.Group(),
    disc = new T.Group()
  function mesh(parent, geo, color, x, y, z) {
    const piece = new T.Mesh(geo, new T.MeshLambertMaterial({ color }))
    piece.position.set(x, y, z)
    parent.add(piece)
    return piece
  }
  mesh(stand, new T.BoxGeometry(0.66, 0.12, 0.45), 0x647174, 0, 0.06, 0)
  mesh(stand, new T.BoxGeometry(0.1, 1.32, 0.12), 0x46565c, 0, 0.66, 0)
  for (const [r, d, z, c, n] of [
    [0.51, 0.084, 0, 0x293f49, 8],
    [0.425, 0.022, 0.047, 0xf0af59],
    [0.315, 0.015, 0.06, 0x233f4a],
    [0.205, 0.012, 0.07, 0xf9de9c],
    [0.089, 0.012, 0.079, 0xd16e48],
  ])
    mesh(disc, new T.CylinderGeometry(r, r, d, n ?? 32), c, 0, 0, z).rotation.x = Math.PI / 2
  stand.add(disc)
  disc.position.y = 1.32
  return { stand, disc }
}
export function practice(w, book) {
  const state = w.progress
  state.targets ??= 0
  state.swordHits ??= 0
  const objects = new T.Group(),
    entries = []
  const game = w.combat
  w.scene.add(objects)
  const post = new T.Group()
  post.position.set(-26, w.elevation(-26, 27), 27)
  const spot = (x, z, name, yaw = 0, offset = 0) =>
    w.markers.push({ x, z, yaw, offset, name, category: '城堡' })
  spot(-33, 31, '训练场')
  spot(-26, 29, '剑术练习')
  for (let i = 0; i < 3; i++) {
    const x = -33 + (i - 1) * 2.6,
      z = 23.6 - 0.8 * (i % 2)
    const { stand, disc } = plate()
    stand.position.set(x, w.elevation(x, z), z)
    objects.add(stand)
    entries.push({
      obj: stand,
      disc,
      size: 2.35,
      health: 1,
      practice: true,
      index: i,
      name: '靶盘 ' + (i + 1),
    })
  }
  entries.push({ obj: post, health: 1, practice: true, index: 3, size: 1.7, name: '练习木桩' })
  w.practice = []
  function inRange() {
    return !w.vault && w.near(-33, 30, 18) && Math.abs(w.player.position.y - 3) < 7
  }
  function station() {
    if (!inRange() || w.gather.active || w.placing) return -1
    const { x, z } = w.player.position
    const i = Math.round((x + 33) / 2.2) + 1
    return i >= 0 && i < 3 && Math.hypot(x + 33 - (i - 1) * 2.2, z - 37.5) < 1.85 ? i : -1
  }
  function take() {
    const index = station()
    if (index === -1) return false
    game.store.borrow(index)
    book.message('正在试用' + rules.titles[index] + '　离场自动归还')
    return true
  }
  function prompt() {
    const i = station()
    if (i >= 0) return 'F　试用' + rules.titles[i]
    return inRange() && !w.gather.active ? '训练场　Tab 选择目标　E 练习　修习点 ' + state.credits : ''
  }
  function strike(f, delay) {
    if (!inRange() || f.health !== 1) return
    if (w.bells?.strike(f) || f.bell) return
    const isPost = f.index === 3
    if (isPost && game.store.current().equipped !== 0) return book.message('木桩用于剑术练习')
    const before = { targets: state.targets, swordHits: state.swordHits, credits: state.credits }
    if (isPost) state.swordHits++
    else state.targets |= 1 << f.index
    state.credits = Math.min(99999, state.credits + 1)
    try {
      w.save()
    } catch {
      Object.assign(state, before)
      return book.message('练习进度未保存，请重试')
    }
    f.start = w.elapsed + delay
    if (!isPost) {
      f.reset = w.elapsed + 1.45
      f.health = 0
      w.onPulse(f)
    }
    const caption = isPost
      ? '剑术练习　有效命中 ' + state.swordHits
      : '靶盘命中　' + [1, 2, 4].filter((b) => b & state.targets).length + ' / 3'
    book.message(caption + '　修习点 ' + state.credits)
    game.number?.(f.obj.position, state.credits - before.credits, 'heal', delay)
  }
  w.ticks.push((t) => {
    const near = inRange()
    objects.visible = !w.vault && w.near(-33, 30, 140)
    w.practice = near ? entries : []
    if (!near && game.store.borrowing()) {
      game.store.borrow(null)
      book.message('已归还试用装备')
    }
    for (const f of entries) {
      if (f.start == null) continue
      const time = t - f.start
      if (f.disc) {
        const tilt = Math.min(
          T.MathUtils.smoothstep(time, 0, 0.24),
          T.MathUtils.smoothstep(f.reset - t, 0, 0.3)
        )
        f.disc.rotation.x = -1.48 * tilt
        f.disc.position.y = 1.32 - 0.22 * tilt
        if (t >= f.reset) {
          f.health = 1
          f.start = null
        }
      } else if (time >= 0) {
        if (w.post) w.post.rotation.x = -0.16 * Math.cos(time * 14) * Math.max(0, 1 - time / 0.32)
        if (time >= 0.32) f.start = null
      }
    }
  })
  function display(source) {
    const item = source.clone()
    item.getObjectByName('Glow').visible = false
    item.traverse((o) => {
      if (o.material) o.material = o.material.clone()
    })
    item.rotation.set(0, 0.1, Math.PI / 2)
    item.position.set(-30.8, w.elevation(-30.8, 37.5) + 1.12, 37.5)
    objects.add(item)
    w.clean.push(() => {
      item.removeFromParent()
      item.traverse((o) => o.material?.dispose())
    })
  }
  return { take, prompt, strike, display, plates: entries.slice(0, 3) }
}
