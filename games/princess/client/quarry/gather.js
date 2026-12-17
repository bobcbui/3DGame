import { Vector3, BoxGeometry, EdgesGeometry, LineSegments, LineBasicMaterial } from 'three/webgpu'
import { adjacent } from './cells.js'
import { options, blocks } from '../../shared/quarry/items.mjs'
import { inHall, props } from '../../shared/home/catalog.mjs'
import { protectedArea } from '../home/plan.js'
import { roadDistance, tileId } from '../terrain.js'
import { provisions } from '../provisions.js'

const reach = 5.5
function restriction(w, [a, b, c]) {
  const x = a + 0.5,
    z = c + 0.5
  if (x < w.bounds[0] || x > w.bounds[1] || z < w.bounds[2] || z > w.bounds[3]) return '已到地图边界'
  const [, water, , kind] = w.physics.compute.survey(x, z)
  if ((kind && water >= w.elevation(x, z) - 0.1) || w.elevation(x, z) < 0.4) return '水域内无法施工'
  if (
    inHall(x, z, true) ||
    protectedArea({ x, z }, 0.72) ||
    roadDistance(w.roadTiles.get(tileId(x, z)), x, z) < 3.2
  )
    return '请避开道路、桥梁和城堡'
  if (w.woodland.rooted(x, z, 0.85)) return '请避开树根'
  if (
    (w.home?.rows() ?? w.progress.home).some(
      (r) => Math.hypot(x - r.x, z - r.z) < (props[r.id]?.[2] ?? 1.7) + 0.72
    ) ||
    w.markers.some((r) => Math.hypot(x - r.x, z - r.z) < (r.category === '营地' ? 3 : 1.4))
  )
    return '请避开建筑和交互点'
  const top = w.groundDB.top(a, c)
  if (
    b === top &&
    !w.groundDB.exposed(a, c) &&
    !w.physics.vacant(x, w.elevation(x, z) + 0.91, z, 0.96, 1.2, 0.96)
  )
    return '上方有障碍物'
  return ''
}
export function gathering(w, book) {
  const db = w.groundDB,
    p = w.player.position
  const { food, eat } = provisions(w, book.grant, book.message)
  let target = null,
    nextUse = 0,
    active = false,
    slot = 0
  const cube = new BoxGeometry(1.014, 1.014, 1.014)
  const outline = new LineSegments(
    new EdgesGeometry(cube),
    new LineBasicMaterial({ color: 0x81ffec, transparent: true, opacity: 0.94 })
  )
  cube.dispose()
  const edges = outline.geometry.attributes.position
  const rest = edges.array.slice()
  let previous
  function highlight({ cell, surface }) {
    const [x, y, z] = cell
    const key = cell + ':' + !!surface
    if (key === previous) return
    previous = key
    outline.position.set(x + 0.5, y + 0.5, z + 0.5)
    edges.array.set(rest)
    if (surface) {
      for (let i = 0; i < edges.count; i++) {
        const dx = edges.getX(i),
          dz = edges.getZ(i)
        const h = w.elevation(x + (dx > 0 ? 1 : 0), z + (dz > 0 ? 1 : 0))
        edges.setY(i, h - y - 0.5 + (rest[3 * i + 1] > 0 ? 0.024 : -0.035))
      }
    }
    edges.needsUpdate = true
    outline.geometry.computeBoundingSphere()
  }
  outline.visible = false
  w.scene.add(outline)
  w.clean.push(() => {
    outline.geometry.dispose()
    outline.material.dispose()
  })
  const dir = new Vector3()
  function trace(camera) {
    camera.getWorldDirection(dir)
    const hit = w.physics.pick(camera.position, dir, camera.position.distanceTo(p) + reach)
    if (!hit || p.distanceToSquared(hit.point) > reach ** 2) return
    const label = w.groundKind(hit.collider)
    if (!label) return
    if (typeof label === 'object') return { tree: label }
    const { point, normal } = hit
    if (label === 'ground') {
      const x = Math.floor(point.x),
        z = Math.floor(point.z)
      return { cell: [x, db.top(x, z), z], side: [0, 1, 0], surface: true }
    }
    const side = [normal.x, normal.y, normal.z].map((n) => Math.round(n))
    const cell = ['x', 'y', 'z'].map((key, i) => Math.floor(point[key] - side[i] * 0.02))
    // The lip of a hole is fitted to the continuous slope. Its top may be
    // above the neighbouring column's nominal cell.
    if (!side[1] && !db.at(cell)) cell[1] = Math.min(cell[1], db.top(cell[0], cell[2]))
    return { cell, side }
  }
  function item() {
    return db.earth().slots[slot]
  }
  function stocked() {
    return !item() || !!w.bag[options[item()]]
  }
  function stop() {
    if (!active) return
    w.pitch = Math.max(-0.22, Math.min(0.98, w.pitch))
    active = false
    target = null
    outline.visible = false
    w.keys.delete('Mouse')
    tool.refresh?.()
  }
  function select(index) {
    slot = (index + 9) % 9
    w.keys.delete('Mouse')
    nextUse = 0
    tool.refresh?.()
  }
  function action(key) {
    if (key === 'F8' && !w.placing) {
      if (active) stop()
      else if (!w.swim && !w.vault) {
        w.combat?.reset()
        active = true
        w.target = null
        w.keys.delete('Mouse')
        w.pitch = Math.max(0.68, w.pitch)
        nextUse = 0
        tool.refresh?.()
      } else book.message('请先回到陆地')
      return true
    }
    if (key === 'KeyF' && !w.placing) {
      const result = db.pickup()
      if (result) {
        book.message(result)
        return true
      }
    }
    if (!active) return false
    if (/^Digit[1-9]$/.test(key)) {
      select(Number(key.at(-1)) - 1)
      return true
    }
    if (['End', 'Home', 'KeyM', 'F9', 'KeyL'].includes(key)) stop()
    return ['KeyE', 'Tab', 'KeyG'].includes(key)
  }
  function use(place) {
    if (!active || w.swim || w.vault || w.placing) return
    if (!place && w.elapsed < nextUse) return
    nextUse = w.elapsed + 0.5
    const id = item()
    if (!stocked()) return book.message('背包中没有' + options[id])
    if (place && food[options[id]]) return eat(options[id])
    if (!target) return book.message('请对准 5.5 米内的地面、树干或方块')
    if (target.tree) {
      if (id !== 'axe' || place) return book.message('选择斧头伐木')
      book.message(w.woodland.harvest(target.tree) ?? '树木尚未长成')
      tool.swing?.()
      target = null
      return
    }
    const cell = place ? adjacent(target.cell, target.side) : target.cell
    const [x, y, z] = cell
    const error = restriction(w, cell)
    if (error) return book.message(error)
    if (place) {
      if (db.blocked(cell)) return book.message('请离开要放置的方格')
      if (id === 'sapling') {
        if (y !== db.top(x, z) + 1) return book.message('请对准地面种植')
        return book.message(w.woodland.plant({ x: x + 0.5, z: z + 0.5 }))
      }
      if (!w.physics.vacant(x + 0.5, y + 0.5, z + 0.5, 0.95, 0.9, 0.95) && y !== db.top(x, z) + 1)
        return book.message('位置已被占用')
    }
    const issue = place ? db.place(cell, id) : db.dig(cell, id)
    if (issue) return book.message(issue)
    tool.swing?.()
    book.message(place ? '放置了' + options[id] : '靠近掉落物按 F 拾取')
    target = null
  }
  function aim(camera) {
    if (!active) return
    target = trace(camera)
    outline.visible = !!target?.cell
    if (outline.visible) {
      highlight(target)
      outline.material.color.setHex(restriction(w, target.cell) ? 0xff8868 : 0x70ffdf)
    }
    if (w.keys.has('Mouse') && w.elapsed >= nextUse) use(false)
  }
  function prompt() {
    if (!active) return ''
    const detail = target?.tree ? '树干' : target?.cell ? blocks[db.at(target.cell)]?.[0] : ''
    return (detail ? detail + '　' : '') + '左键采集　右键放置　F 拾取　F8 退出'
  }
  const tool = {
    action,
    select,
    use,
    aim,
    prompt,
    item,
    stocked,
    get slot() {
      return slot
    },
    get active() {
      return active
    },
    get target() {
      return target
    },
    bar: () => ({
      slots: db.earth().slots,
      active: slot,
      assign(i, id) {
        const issue = db.assign(i, id)
        if (!issue) select(i)
        return issue
      },
    }),
  }
  w.ticks.push((_time, dt) => {
    if (active && (w.swim || w.vault || w.placing)) stop()
    const error = db.settle(dt)
    if (error) book.message(error)
  })
  return tool
}
