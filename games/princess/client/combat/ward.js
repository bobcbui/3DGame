import * as T from 'three/webgpu'
import { disengage } from './foes.js'
import { sparkle } from '../treasure.js'

export function ward(w, book, source) {
  let giant, next, until
  const group = new T.Group()
  group.visible = false
  const shell = new T.Mesh(
    new T.SphereGeometry(2.15, 32, 20),
    new T.MeshBasicMaterial({
      color: 0xffc075,
      transparent: true,
      opacity: 0.22,
      depthWrite: false,
    })
  )
  shell.scale.y = 0.9
  const wires = new T.Mesh(
    new T.IcosahedronGeometry(2.16, 2),
    new T.MeshBasicMaterial({
      color: 0xffdb93,
      transparent: true,
      opacity: 0.28,
      depthWrite: false,
      wireframe: true,
    })
  )
  shell.add(wires)
  group.add(shell)
  const points = [-1, 1].map((sign, i) => {
    const stone = source.clone()
    const glow = new T.MeshBasicMaterial({ color: 0x71f1dc })
    stone.traverse((part) => {
      if (/inlay/i.test(part.material?.name)) part.material = glow
    })
    const rim = new T.Mesh(new T.RingGeometry(1.04, 1.14, 48), glow)
    rim.rotation.x = -Math.PI / 2
    rim.position.y = 0.16
    stone.add(rim)
    group.add(stone)
    return { stone, glow, rim, sign, name: i ? '东符石' : '西符石' }
  })
  w.scene.add(group)
  w.clean.push(() => {
    for (const mesh of [shell, wires, ...points.map((p) => p.rim)]) {
      mesh.geometry.dispose()
      mesh.material.dispose()
    }
  })
  function reset() {
    if (!giant) return
    giant.shielded = false
    giant = null
    group.visible = false
  }
  function raise(f, elevation = w.elevation) {
    giant = f
    f.shielded = f.usedWard = true
    disengage(f)
    f.burning = null
    next = until = 0
    const p = f.obj.position
    shell.position.copy(p).y += 1.56
    for (const { sign, stone } of points) {
      const x = p.x + 9 * sign
      const base = elevation(x, p.z + 2)
      stone.position.set(x, base, p.z + 2)
      for (const dz of [2, -3, 5, -6]) {
        const z = p.z + dz,
          y = elevation(x, z)
        if (y <= base + 0.25 && Math.abs(y - p.y) < 3.5 && w.physics.canStand(x, y, z)) {
          stone.position.set(x, y, z)
          break
        }
      }
    }
    group.visible = !w.sharedHunt || (f.obj.visible && !w.vault)
  }
  const near = () =>
    giant && group.visible && w.near(points[next].stone.position.x, points[next].stone.position.z, 3.4)
  function take() {
    if (!near()) return false
    if (w.sharedHunt) w.sharedHunt.rune(giant, next)
    else activate()
    return true
  }
  function activate() {
    if (group.visible) sparkle(w, points[next].stone, 0x71f1dc)
    if (!next) {
      next = 1
      until = w.elapsed + 24
    } else {
      giant.stagger = w.elapsed + 3
      if (group.visible) sparkle(w, giant.obj, 0x85efe3)
      reset()
      if (!w.vault) book.message('岩盾已碎　巨像倒伏 3 秒')
    }
    return true
  }
  w.ticks.push((t) => {
    if (!giant) return
    if (giant.dead) return reset()
    if (w.sharedHunt) group.visible = giant.obj.visible && !w.vault
    else if (!giant.obj.visible || w.vault) return reset()
    if (next && t >= until && !w.sharedHunt) next = 0
    wires.rotation.y = t * 0.28
    shell.material.opacity = 0.2 + 0.05 * Math.sin(4 * t)
    points.forEach(({ glow, rim }, i) => {
      glow.color.setHex(next === i ? 0xffda76 : i < next ? 0x60fff3 : 0x41818a)
      rim.scale.setScalar(i === next ? 1.12 + 0.12 * Math.sin(t * 5) : 1)
    })
  })
  function marks() {
    if (!giant) return []
    const {
      name,
      stone: {
        position: { x, z },
      },
    } = points[next]
    return [{ category: '追踪', name, x, z, offset: 1.5, note: '古岩巨像　先西后东，按 F 激活符石' }]
  }
  function prompt() {
    if (!giant || !group.visible) return ''
    const {
      name,
      stone: {
        position: { x, z },
      },
    } = points[next]
    const p = w.player.position
    return (
      '岩盾　' +
      (near() ? 'F 激活' : 'M 追踪　') +
      name +
      '　' +
      Math.ceil(Math.hypot(p.x - x, p.z - z)) +
      ' 米　' +
      (next ? '剩余 ' + Math.ceil(until - w.elapsed) + ' 秒' : '先西后东')
    )
  }
  function expire() {
    if (giant && next && w.elapsed >= until) next = 0
  }
  function accept(f, index, p) {
    expire()
    if (!giant || f !== giant || index !== next || points[index].stone.position.distanceTo(p) > 3.4)
      return false
    return activate()
  }
  function snapshot() {
    if (!giant) return null
    return {
      uid: giant.uid,
      next,
      left: Math.max(0, until - w.elapsed),
      stones: points.map((p) => p.stone.position.toArray()),
      center: shell.position.toArray(),
    }
  }
  function apply(f, row) {
    if (!row) {
      if (giant?.obj.visible) sparkle(w, giant.obj, 0x85efe3)
      reset()
      return
    }
    if (
      !f ||
      f.kind !== 6 ||
      ![0, 1].includes(row.next) ||
      !Number.isFinite(row.left) ||
      row.left < 0 ||
      row.left > 24 ||
      !Array.isArray(row.stones) ||
      row.stones.length !== 2 ||
      ![...row.stones, row.center].every(
        (a) => Array.isArray(a) && a.length === 3 && a.every(Number.isFinite)
      )
    )
      return
    if (giant === f && !next && row.next && group.visible) sparkle(w, points[0].stone, 0x71f1dc)
    giant = f
    f.shielded = f.usedWard = true
    next = row.next
    until = w.elapsed + row.left
    shell.position.fromArray(row.center)
    points.forEach(({ stone }, i) => stone.position.fromArray(row.stones[i]))
    group.visible = f.obj.visible && !w.vault
  }
  return { raise, take, marks, prompt, reset, expire, accept, snapshot, apply }
}
