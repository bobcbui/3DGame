import { props, parts, title, isFarm, limit } from '../../shared/home/catalog.mjs'
import { estateStore, farmPrompt, cost, buy, sell } from './inventory.js'
import { aim, validate, removalError } from './plan.js'
import { kit } from './models.js'
import { sharing } from './sharing.js'
import { courtyard } from './residence.js'

export async function estate(w, book, herd, site) {
  const models = await kit(w, herd.model)
  let online,
    remote,
    stopped = false,
    version = 0
  const listeners = new Set()
  function changed() {
    version++
    for (const f of listeners) f()
  }
  const rows = () => remote ?? w.progress.home
  const edits = () => (online?.guest ? online : store)
  const writable = (id) => !online?.guest || (online.live() && !!props[id])
  function show(layout) {
    cancel()
    remote = layout
    models.sync(rows())
    changed()
  }
  function publish(layout) {
    models.sync(layout)
    online?.publish()
    changed()
  }
  const store = estateStore(w, publish)
  w.home = {
    rows,
    online(room) {
      cancel()
      store.clear()
      online = sharing(w, room, {
        rows,
        show,
        changed,
        message: (s) => book.message(s),
        bodies: (r) => models.placed.get(r)?.bodies ?? [],
        accept(layout) {
          store.clear()
          cancel()
          publish(layout)
        },
        restore() {
          online = undefined
          store.clear()
          if (!stopped) show(undefined)
        },
      })
      if (online.guest) show([])
      return online
    },
  }
  const state = w.progress
  const p = w.player.position
  if (!state.craftStock) {
    for (const [name, n] of Object.entries({ 木镐: 1, 斧头: 1, 木材: 8 })) w.bag[name] ??= n
    state.craftStock = true
  }
  models.sync(rows())
  let cursor = null
  function nearby() {
    return rows()
      .filter((r) => {
        const obj = models.placed.get(r)
        return (
          obj &&
          Math.abs(p.y - obj.root.position.y) < 2 &&
          w.near(r.x, r.z, props[r.id] ? props[r.id][2] + 2.4 : 4.6)
        )
      })
      .sort((a, b) => Math.hypot(a.x - p.x, a.z - p.z) - Math.hypot(b.x - p.x, b.z - p.z))
  }
  function cancel() {
    if (!cursor) return
    cursor.ghost.removeFromParent()
    const old = models.placed.get(cursor.original)
    if (old) old.root.visible = true
    w.placing = false
    cursor = null
  }
  function update() {
    if (!cursor) return
    const r = aim(w, rows(), cursor)
    const old = models.placed.get(cursor.original)
    if (old) old.root.visible = false
    cursor.ghost.position.set(r.x, r.y, r.z)
    cursor.ghost.rotation.y = r.yaw
    cursor.row = r
    cursor.issue = validate(w, rows(), r, cursor.original, old?.bodies)
    models.ghost.color.setHex(cursor.issue ? 0xff5148 : 0x4dffcb)
  }
  function start(id, original) {
    if (!writable(id) || (original && !rows().includes(original)))
      return book.message('请重新选择可布置的物品')
    cancel()
    const ghost = models.build(original ?? { id }, true)
    w.scene.add(ghost)
    cursor = { id, original, ghost, turn: 0, range: 0 }
    w.placing = true
    update()
  }
  const choice = (id) => {
    const [key, qty] = cost(id)
    const stock = w.bag[key] ?? 0
    return {
      id,
      name: title(id),
      note: props[id] ? '持有 ' + stock : '木板 ' + qty + ' / 持有 ' + stock,
      disabled: stock < qty || !writable(id),
      act: () => start(id),
    }
  }
  const edit = (row, action, value) => {
    if (!writable(row.id) || !rows().includes(row)) return book.message('请重新选择可布置的物品')
    let error
    if (action === 'move') {
      const blocked = removalError(rows(), row)
      if (blocked) return book.message(blocked)
      return start(row.id, row)
    } else if (action === 'rename') error = edits().rename(row, value)
    else error = edits().remove(row)
    book.message(
      error || (action === 'rename' ? '铭牌已更新' : row.owner ? '物品已退还原放置者' : '物品已收回背包')
    )
  }
  function open() {
    cancel()
    w.panel({
      title: '家园布置',
      estate: {
        subscribe(f) {
          listeners.add(f)
          return () => listeners.delete(f)
        },
        version: () => version,
        read: () => ({
          guest: !!online?.guest,
          note: online?.guest
            ? online.live()
              ? '共建房主的家园 · 使用自己的摆件，移除后归还原主'
              : online.allowed(w.net.self)
                ? '等待房主确认'
                : '正在参观房主的家园 · 需要房主在 N 面板允许共建'
            : '',
          count: rows().length,
          limit,
          furnishings: Object.keys(props).map(choice),
          parts: Object.keys(parts).map(choice),
          local: nearby().map((row) => ({
            disabled: !writable(row.id),
            name: title(row.id),
            position: row.upper ? '二楼' : Math.hypot(p.x - row.x, p.z - row.z).toFixed(1) + ' 米',
            plaque: row.stand === 'trophy' ? (row.plaque ?? '') : undefined,
            move: !!props[row.id],
            act: (action, value) => edit(row, action, value),
          })),
          finish: online?.guest && online.canUndo() ? () => book.message(online.finish()) : null,
          undo: edits().canUndo() ? () => book.message(edits().undo() || '已撤销上次布置') : null,
        }),
      },
    })
  }
  function confirm() {
    update()
    if (cursor.issue) return
    const { row, original } = cursor
    const error = edits().place(row, original)
    if (error) {
      cancel()
      return book.message(error)
    }
    cancel()
    book.message(title(row.id) + '　已保存　F9 管理家园')
  }
  function action(key) {
    if (key === 'F9') {
      open()
      return true
    }
    if (cursor) {
      switch (key) {
        case 'Escape':
          cancel()
          return true
        case 'KeyF':
        case 'Enter':
          confirm()
          return true
        case 'KeyR':
          cursor.turn++
          break
        case 'KeyQ':
          cursor.turn--
          break
        case 'Equal':
          cursor.range = Math.min(2, cursor.range + 0.25)
          break
        case 'Minus':
          cursor.range = Math.max(-1, cursor.range - 0.25)
          break
        default:
          return ['KeyM', 'End', 'KeyT', 'Home', 'KeyL', 'KeyG', 'Tab', 'KeyE', 'KeyI', 'Digit0'].includes(
            key
          )
      }
      update()
      return true
    }
    if (key === 'KeyF' && !online?.guest) {
      const row = nearby().find((r) => isFarm(r.id))
      if (row) {
        book.message(store.tend(row, w.keys.has('ShiftLeft') || w.keys.has('ShiftRight')))
        return true
      }
    }
    return false
  }
  function prompt() {
    if (cursor)
      return title(cursor.id) + '　' + (cursor.issue || 'F 确认') + '　Q / R 旋转　− / + 距离　Esc 取消'
    const near = nearby(),
      farm = near.find((r) => isFarm(r.id))
    if (farm) return online?.guest ? '房主的农场' : farmPrompt(farm)
    if (near.length) return (near[0].plaque || title(near[0].id)) + '　F9 管理家园'
    return ''
  }
  function gallery() {
    const row = rows().find((r) => r.stand === 'trophy')
    const actions = []
    if (row) {
      if (writable(row.id)) actions.push(['编辑铭牌与朝向', open], ['取回标本', () => edit(row, 'remove')])
    } else {
      for (const [id, [name, , , , stand]] of Object.entries(props)) {
        if (!writable(id) || stand !== 'trophy' || !w.bag[name]) continue
        actions.push([
          '陈列' + name,
          () => {
            if (rows().length >= limit) return book.message('家园已达布置上限')
            if (rows().some((r) => r.stand === 'trophy')) return
            if (!writable(id)) return book.message('请先申请共建')
            const error = edits().place({ id, x: 36, z: -2, yaw: 0, stand: 'trophy', upper: false })
            book.message(error || '已陈列' + name + '　L 领取委托')
          },
        ])
      }
    }
    w.panel({
      title: '收藏馆 · 标本展位',
      body: row
        ? title(row.id) + '　' + (row.plaque || '尚未题写铭牌')
        : '在风铃草原猎取角鹿双角，或带来溪蛇蜕鳞、赤岩晶簇、古岩核心。',
      actions,
    })
  }
  site(36, -2, '标本展位', '城堡', () => 'F 查看标本与铭牌', gallery)
  w.ticks.push(update)
  w.clean.unshift(() => {
    stopped = true
    cancel()
    listeners.clear()
  })
  courtyard(w, book, site, () =>
    w.panel({
      title: '水果店',
      market: {
        bag: w.bag,
        buy,
        sell,
        trade: store.trade,
        taste: () => {
          w.health = Math.min(100, w.health + 25)
          book.message('试吃苹果　生命恢复')
        },
      },
    })
  )
  return { action, prompt }
}
