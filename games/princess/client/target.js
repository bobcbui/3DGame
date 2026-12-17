import { Vector3 } from 'three/webgpu'

export function targeting(w) {
  let order = [],
    until = 0,
    automatic = false
  const p = w.player.position
  const eye = new Vector3()
  const alive = (f) =>
    f && !f.shielded && f.obj.visible && f.health > 0 && p.distanceToSquared(f.obj.position) <= 44 * 44
  function clear() {
    w.target = null
    order = []
    automatic = false
  }
  function select(f) {
    clear()
    if (alive(f)) {
      w.target = f
      w.controls?.lock()
    }
  }
  function cycle() {
    if (w.swim) return
    const step = w.keys.has('ShiftLeft') || w.keys.has('ShiftRight') ? -1 : 1
    eye.copy(p).y += 1
    const near = w.enemies
      .concat(w.practice ?? [])
      .filter((f) => alive(f) && w.physics.clear(eye, f.obj.position))
    // Preserve the order while the pack moves during quick Tab presses.
    if (w.elapsed > until || !w.target) order = []
    order = order.filter((f) => near.includes(f))
    order.push(
      ...near
        .filter((f) => !order.includes(f))
        .sort((a, b) => p.distanceToSquared(a.obj.position) - p.distanceToSquared(b.obj.position))
    )
    until = w.elapsed + 1.4
    const i = order.indexOf(w.target)
    w.target = order.length
      ? order[((i < 0 ? (step > 0 ? -1 : 0) : i) + step + order.length) % order.length]
      : null
    automatic = false
    w.controls?.lock()
  }
  function toggle() {
    if (!alive(w.target)) return w.cast()
    automatic = !automatic
    if (automatic) w.cast(w.target)
  }
  w.onPulse = (f) => {
    f.hurt = w.elapsed
    if (f === w.target && f.health <= 0) clear()
  }
  w.ticks.push(() => {
    if (!w.target) return
    if (!alive(w.target) || w.swim || !(w.target.practice ? w.practice : w.enemies).includes(w.target))
      return clear()
    if (automatic && !w.combat?.preview) w.cast(w.target)
  })
  return {
    select,
    cycle,
    toggle,
    clear,
    stop() {
      automatic = false
    },
    get automatic() {
      return automatic
    },
  }
}

function phase(f, time) {
  if (f.shielded) return '岩盾 · 激活符石'
  if (f.stagger > time) return '破盾 ' + (f.stagger - time).toFixed(1) + ' 秒'
  if (f.exposed > time) return '破绽 ×1.5　' + (f.exposed - time).toFixed(1) + ' 秒'
  if (f.pounce) return '飞扑'
  if (f.warning)
    return (
      (f.warning.angry ? '狂暴 · ' : '') + f.warning.title + '　' + (f.warning.at - time).toFixed(1) + ' 秒'
    )
  return ''
}

// Project only the six most recent contacts. Use the actual camera after
// Rapier has shortened its orbit near walls.
export function enemyBars(w, host) {
  const top = new Vector3()
  const entries = new Map()
  function remove(f) {
    entries.get(f)?.remove()
    entries.delete(f)
  }
  w.clean.push(() => {
    for (const f of entries.keys()) remove(f)
  })
  w.cameraUpdates.push((camera) => {
    if (!w.vault) w.sight(camera.position)
    const visible = w.enemies
      .concat(w.practice ?? [])
      .filter(
        (f) =>
          f.obj.visible &&
          f.health > 0 &&
          (f === w.encounter || f === w.target || w.elapsed - f.hurt < 4.2 || phase(f, w.elapsed))
      )
      .sort(
        (a, b) =>
          Number(b === w.encounter) - Number(a === w.encounter) ||
          Number(b === w.target) - Number(a === w.target) ||
          b.hurt - a.hurt
      )
      .slice(0, 6)
    for (const f of entries.keys()) if (!visible.includes(f)) remove(f)
    if (!visible.length) return
    camera.updateMatrixWorld()
    for (const f of visible) {
      const p = f.obj.position
      const boss = f === w.encounter
      top.copy(p).y += f.size * (f.tier === 2 ? 1.5 : 1) + 0.18
      top.project(camera)
      if (
        !boss &&
        (Math.abs(top.z) > 1 ||
          Math.abs(top.x) > 1 ||
          Math.abs(top.y) > 1 ||
          !w.physics.clear(camera.position, p))
      ) {
        remove(f)
        continue
      }
      let bar = entries.get(f)
      if (!bar) {
        bar = document.createElement('div')
        bar.className = 'beast-health'
        bar.append(document.createElement('span'), document.createElement('b'), document.createElement('i'))
        entries.set(f, bar)
        host.append(bar)
      }
      bar.classList.toggle('locked', f === w.target)
      bar.classList.toggle('encounter', boss)
      bar.style.left = boss ? '50%' : 50 + top.x * 50 + '%'
      bar.style.top = boss ? '3%' : 50 - top.y * 50 + '%'
      bar.firstChild.textContent = f.practice
        ? f.name
        : f.name + '　Lv.' + f.level + '　' + Math.ceil(f.health) + ' / ' + f.max
      const status = bar.children[1]
      status.textContent = phase(f, w.elapsed)
      status.style.color = f.warning ? '#' + f.warning.color : f.pounce ? '#ff9356' : '#93fff1'
      bar.lastChild.hidden = !!f.practice
      if (!f.practice) bar.lastChild.style.transform = 'scaleX(' + f.health / f.max + ')'
    }
  })
}
