import { isFarm, props, parts, title, plaque } from '../../shared/home/catalog.mjs'
import { removalError } from './plan.js'

export const buy = { 麦种: 2, 母鸡: 12, 野果: 4, 小麦: 5, 煤块: 6, 树苗: 7 }
export const sell = { 木材: 2, 小麦: 3, 鸡蛋: 5, 麦香面包: 9, 野果蛋派: 22, 石块: 1, 铁矿石: 6 }
const failed = '存档写入失败，本次操作已撤回'
export function cost(id) {
  return props[id] ? [title(id), 1] : ['木板', parts[id][1]]
}
export function writeStock(w, change, field, next, extra = {}) {
  const { bag, progress: state } = w,
    values = { [field]: next, ...extra },
    previous = Object.fromEntries(Object.keys(values).map((k) => [k, state[k]]))
  const keys = Object.keys(change)
  const old = {}
  for (const k of keys) {
    old[k] = bag[k]
    const n = (bag[k] ?? 0) + change[k]
    if (n < 0) return '缺少' + k
    if (n > 1000000) return '背包里的' + k + '已达到上限'
  }
  function set(k, n) {
    if (n) bag[k] = n
    else delete bag[k]
  }
  for (const k of keys) set(k, (bag[k] ?? 0) + change[k])
  Object.assign(state, values)
  try {
    w.save()
  } catch {
    for (const k of keys) set(k, old[k])
    Object.assign(state, previous)
    return failed
  }
  return ''
}
export function estateStore(w, refresh) {
  const state = w.progress
  state.home ??= []
  const history = []
  function commit(rows, change = {}, record = false, extra = {}) {
    const previous = state.home
    const earned = !state.displayed && [...previous, ...rows].some((r) => r.stand === 'trophy')
    const error = writeStock(w, change, 'home', rows, earned ? { ...extra, displayed: true } : extra)
    if (error) return error
    const keys = Object.keys(change)
    if (record) {
      const reverse = Object.fromEntries(keys.map((k) => [k, -change[k]]))
      history.push({ rows: previous, reverse })
      if (history.length > 20) history.shift()
    }
    if (previous !== rows) refresh(rows)
    return ''
  }
  function place(row, before) {
    const rows = state.home.slice()
    if (before) {
      const i = rows.indexOf(before)
      if (i < 0) return '摆件已变更'
      rows[i] = row
      return commit(rows, {}, true)
    }
    const [key, n] = cost(row.id)
    rows.push(row)
    return commit(rows, { [key]: -n }, true)
  }
  function remove(row) {
    const message = removalError(state.home, row)
    if (message) return message
    if (!state.home.includes(row)) return '摆件已变更'
    if (row.owner && row.loan) {
      const returns = { ...state.returns, [row.loan]: { owner: row.owner, id: row.id } }
      const error = commit(
        state.home.filter((r) => r !== row),
        {},
        false,
        { returns }
      )
      if (!error) history.length = 0
      return error
    }
    const [key, n] = cost(row.id)
    return commit(
      state.home.filter((r) => r !== row),
      { [key]: n },
      true
    )
  }
  function undo() {
    const prev = history.at(-1)
    if (!prev) return '暂无可撤销的操作'
    for (const r of prev.rows) {
      if (state.home.includes(r)) continue
      if (w.groundDB?.edited(r.x, r.z, props[r.id]?.[2] ?? 1.6)) return '原位置有矿坑或方块'
      if (w.woodland?.rooted(r.x, r.z, (props[r.id]?.[2] ?? 1.6) + 0.45)) return '原位置已有树木'
      if (w.near(r.x, r.z, (props[r.id]?.[2] ?? 1.6) + 0.34)) return '请先离开原位置'
    }
    const message = commit(prev.rows, prev.reverse)
    if (!message) history.pop()
    return message
  }
  function trade(key, buying) {
    const prices = buying ? buy : sell
    if (!Object.hasOwn(prices, key)) return '没有这件商品'
    const n = buying ? 1 : -1
    return commit(state.home, { [key]: n, 港币: -n * prices[key] })
  }
  function tend(row, recover = false, now = Date.now()) {
    if (!state.home.includes(row) || !isFarm(row.id)) return '请靠近菜畦或鸡舍'
    const next = { ...row },
      crop = row.id === 'garden'
    let delta, caption
    if (row.ready) {
      if (now < row.ready) return farmPrompt(row, now)
      delta = crop ? { 小麦: 5, 麦种: 1 } : { 鸡蛋: 2 }
      caption = crop ? '收获小麦 ×5　麦种 ×1' : '收获鸡蛋 ×2'
      next.ready = 0
    } else if (crop) {
      delta = { 麦种: -1 }
      next.ready = now + 60000
      caption = '已播种'
    } else if (!row.hen || recover) {
      delta = { 母鸡: row.hen ? 1 : -1 }
      next.hen = !row.hen
      caption = next.hen ? '已放养母鸡' : '已收回母鸡'
    } else {
      delta = { 小麦: -1 }
      next.ready = now + 45000
      caption = '已喂食'
    }
    const error = commit(
      state.home.map((r) => (r === row ? next : r)),
      delta
    )
    if (error) return error
    history.length = 0
    return caption
  }
  return {
    place,
    remove,
    undo,
    trade,
    tend,
    clear: () => {
      history.length = 0
    },
    canUndo: () => history.length > 0,
    rename: (row, text) => place({ ...row, plaque: plaque(text) }, row),
  }
}
export function farmPrompt(row, now = Date.now()) {
  const garden = row.id === 'garden'
  if (row.ready) {
    const wait = Math.ceil((row.ready - now) / 1000)
    return wait > 0
      ? (garden ? '小麦生长' : '母鸡产蛋') + '　' + wait + ' 秒'
      : garden
        ? 'F　收割小麦'
        : 'F　收取鸡蛋'
  }
  return garden ? 'F　播种 · 麦种 ×1' : row.hen ? 'F　喂麦　Shift+F 收回母鸡' : 'F　放养母鸡'
}
