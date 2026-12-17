import { cost, writeStock } from './inventory.js'
import { key, validKey, furniture, type Piece } from './layout.ts'
import { title } from '../../shared/home/catalog.mjs'

type Edit = {
  action: 'place' | 'move' | 'remove' | 'rename' | 'undo' | 'finish'
  row?: Piece
  index?: number
  text?: string
}
export type Order = Edit & { rev: string; op: string; owner: string; available?: number }
type Account = {
  owner: string
  pending?: Order
  loans: Record<string, string>
}
type Return = { owner: string; id: string }
type Receipt = { op: string; reason: string }
export type World = {
  bag: Record<string, number>
  progress: {
    home: Piece[]
    homestead?: string
    workshops?: Record<string, Account>
    returns?: Record<string, Return>
    receipts?: Record<string, Receipt>
  }
  save: () => void
}
export function amount(id: string, sign: number) {
  const [k, n] = cost(id)
  return { [k]: sign * Number(n) }
}

// One in-flight edit per estate. Persist the reservation before sending it.
// Only its matching receipt can consume the deposit or restore the item.
export function loans(w: World, site: string) {
  const read = () => w.progress.workshops?.[site]
  function commit(data: Account, delta = {}, extra = {}) {
    return writeStock(w, delta, 'workshops', { ...w.progress.workshops, [site]: data }, extra)
  }
  function reserve(edit: Edit, rev: string) {
    const account = read() ?? { owner: key(), loans: {} }
    if (account.pending) return '请等待上次布置确认'
    const pending: Order = { ...edit, rev, op: key(), owner: account.owner }
    const item = edit.row?.id
    if (edit.action === 'place') {
      if (!furniture(item)) return '只有房主可以拼建房屋和农场'
      pending.available = w.bag[title(item)] ?? 0
      return commit({ ...account, pending }, amount(item, -1))
    }
    return commit({ ...account, pending })
  }
  function settle({ op, reason }: Receipt) {
    const account = read(),
      order = account?.pending
    if (!account || !order || order.op !== op || typeof reason !== 'string' || reason.length > 120) return
    const next = { ...account, pending: undefined, loans: { ...account.loans } }
    let delta = {},
      extra = {}
    if (order.action === 'place' && order.row) {
      if (reason) delta = amount(order.row.id, 1)
      else {
        next.loans[op] = order.row.id
        if (order.row.stand === 'trophy') extra = { displayed: true }
      }
    }
    const error = commit(next, delta, extra)
    if (error) return error
    return (
      reason ||
      {
        place: '已摆放',
        move: '已移动',
        remove: '已移除，结束试摆后归还原主',
        rename: '铭牌已更新',
        undo: '已撤销上次布置',
        finish: '已结束试摆',
      }[order.action]
    )
  }
  function redeem(op: string) {
    const account = read()
    if (!account || !validKey(op) || account.pending?.op === op) return
    const item = account.loans[op]
    if (!item) return '' // The previous acknowledgement may have been lost.
    const remaining = { ...account.loans }
    delete remaining[op]
    if (commit({ ...account, loans: remaining }, amount(item, 1))) return
    return '已收回' + title(item)
  }
  return { read, reserve, settle, redeem }
}
