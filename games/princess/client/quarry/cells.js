import { blocks, defaults, options, supplies } from '../../shared/quarry/items.mjs'
import { writeStock } from '../home/inventory.js'
import { tileId } from '../terrain.js'

export const directions = [
  [0, -1, 0],
  [0, 1, 0],
  [-1, 0, 0],
  [1, 0, 0],
  [0, 0, -1],
  [0, 0, 1],
]
export const adjacent = ([x, y, z], [dx, dy, dz]) => [x + dx, y + dy, z + dz]
const above = (cell) => adjacent(cell, directions[1])
const below = (cell) => adjacent(cell, directions[0])
const depthLimit = 32
export function cells(w, seed, rebuild) {
  const state = w.progress
  const earth = () => state.earth
  state.earth ??= { cells: {}, drops: [], slots: [...defaults] }
  const tiles = new Map(),
    timers = new Map(),
    tops = new Map()
  const top = (x, z) => {
    const id = x + ',' + z
    if (!tops.has(id)) {
      if (tops.size >= 16384) tops.clear()
      tops.set(id, Math.floor(w.elevation(x + 0.5, z + 0.5) - 0.45))
    }
    return tops.get(id)
  }
  function original([x, y, z]) {
    const depth = top(x, z) - y
    if (depth < 0) return ''
    if (depth < 2) return 'soil'
    if (depth === 2) return 'stone'
    const signal = w.physics.compute.vein(seed, x, y, z)
    if (depth >= 5 && signal > 0.12) return 'iron_ore'
    return signal < -0.12 ? 'coal' : 'stone'
  }
  const at = (cell) => earth().cells[cell] ?? original(cell)
  const exposed = (x, z) => Object.hasOwn(earth().cells, [x, top(x, z), z])
  function check(cell) {
    const key = cell.join(',')
    if (at(cell) === 'soil' && !at(below(cell))) {
      if (!timers.has(key)) timers.set(key, { cell, delay: 2.4 })
    } else timers.delete(key)
  }
  function index(cell) {
    const [x, , z] = cell,
      id = tileId(x, z),
      key = cell.join(',')
    if (Object.hasOwn(earth().cells, key)) {
      if (!tiles.has(id)) tiles.set(id, new Map())
      tiles.get(id).set(key, cell)
    } else {
      tiles.get(id)?.delete(key)
      if (!tiles.get(id)?.size) tiles.delete(id)
    }
  }
  for (const key of Object.keys(earth().cells)) {
    const cell = key.split(',').map(Number)
    if (Math.abs(cell[1] - top(cell[0], cell[2])) > depthLimit) delete earth().cells[key]
    else index(cell)
  }
  for (const chunk of tiles.values())
    for (const cell of chunk.values()) {
      check(cell)
      check(above(cell))
    }
  function commit(edits, delta = {}, drops = earth().drops) {
    const newCuts = new Set()
    const updated = edits.length ? { ...earth().cells } : earth().cells
    for (const [cell, id] of edits) {
      const [x, y, z] = cell
      if (y === top(x, z) && !exposed(x, z)) newCuts.add(tileId(x, z))
      if (cell[1] !== top(cell[0], cell[2]) && original(cell) === id) delete updated[cell]
      else updated[cell] = id
    }
    const error = writeStock(w, delta, 'earth', { ...earth(), cells: updated, drops, changed: true })
    if (error) return error
    const dirty = new Set()
    for (const [cell] of edits) {
      index(cell)
      check(cell)
      check(above(cell))
      const [x, , z] = cell
      dirty.add(tileId(x, z))
      for (const [dx, , dz] of directions) {
        const key = tileId(x + dx, z + dz)
        if (tiles.has(key)) dirty.add(key)
      }
    }
    if (dirty.size) rebuild(dirty, newCuts)
    return ''
  }
  function assign(i, id) {
    if (!Number.isInteger(i) || i < 0 || i >= 9 || !Object.hasOwn(options, id)) return '无法设置快捷栏'
    const slots = [...earth().slots]
    slots[i] = id
    return writeStock(w, {}, 'earth', { ...earth(), slots, changed: true })
  }
  function dig(cell, tool) {
    const [x, y, z] = cell
    if (tool && !w.bag[supplies[tool]]) return '背包中没有' + supplies[tool]
    const id = at(cell)
    if (!id) return '这里已经挖空'
    if (top(x, z) - y >= depthLimit) return '已到达矿坑底部'
    if (tool !== 'pickaxe' && (!['', 'spade', 'shovel'].includes(tool) || id !== 'soil'))
      return '请用木镐挖掘'
    const drop = { x: x + 0.5, y: y + 0.17, z: z + 0.5, item: id, amount: 1 }
    return commit([[cell, '']], {}, [...earth().drops, drop])
  }
  function place(cell, id) {
    if (!Object.hasOwn(blocks, id)) return '请选择建材'
    if (at(cell)) return '位置已被占用'
    if (Math.abs(top(cell[0], cell[2]) - cell[1]) > depthLimit) return '超出建造高度'
    if (!directions.some((d) => at(adjacent(cell, d)))) return '需要紧贴地面或已有方块'
    return commit([[cell, id]], { [supplies[id]]: -1 })
  }
  function blocked([x, y, z]) {
    const p = w.player.position
    return Math.abs(p.x - x - 0.5) < 0.9 && Math.abs(p.z - z - 0.5) < 0.9 && p.y > y - 1.8 && p.y < y + 1
  }
  function settle(dt) {
    if (!timers.size || w.vault) return
    const edits = []
    for (const row of timers.values()) {
      row.delay -= dt
      if (row.delay > 0) continue
      row.delay = 0.45
      const cell = row.cell
      let dest = cell
      while (!at(below(dest)) && dest[1] > top(cell[0], cell[2]) - depthLimit) {
        dest = below(dest)
        if (blocked(dest)) {
          dest = cell
          break
        }
      }
      if (dest !== cell) edits.push([cell, ''], [dest, 'soil'])
    }
    if (edits.length) return commit(edits)
  }
  function pickup() {
    const delta = {},
      rest = []
    for (const row of earth().drops) {
      if (w.player.position.distanceToSquared(row) > 3.2 ** 2) rest.push(row)
      else {
        const name = supplies[row.item]
        delta[name] = (delta[name] ?? 0) + row.amount
      }
    }
    if (rest.length === earth().drops.length) return
    return (
      commit([], delta, rest) ||
      '拾取　' +
        Object.entries(delta)
          .map(([k, n]) => k + ' ×' + n)
          .join('　')
    )
  }
  function edited(x, z, r) {
    for (let a = Math.floor(x - r); a <= x + r; a++)
      for (let b = Math.floor(z - r); b <= z + r; b++)
        if ((exposed(a, b) && at([a, top(a, b), b]) !== 'soil') || at([a, top(a, b) + 1, b])) return true
    return false
  }
  return { earth, top, original, at, exposed, edited, tiles, dig, place, pickup, assign, blocked, settle }
}
