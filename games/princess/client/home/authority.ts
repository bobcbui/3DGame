import { furniture, placement, reachable, validKey, type Piece, type Point } from './layout.ts'
import { amount, type Order, type World } from './loans.ts'
import { writeStock } from './inventory.js'
import { plaque } from '../../shared/home/catalog.mjs'
import { removalError } from './plan.js'

type Actor = { ready: boolean; mode: string; target: Point }
type Trial = { before?: Piece; after?: Piece }
type Check = (actor: Actor, row: Piece, prior?: Piece) => string
export function authority(
  w: World & { elevation: (x: number, z: number) => number },
  check: Check,
  refresh: (rows: Piece[]) => void
) {
  const trials = new Map<number, Trial>()
  const state = w.progress
  const expired = '摆件已变更，请重新选择'
  const reach = '请步行至摆件旁，在同一楼层操作'
  function held(op: string) {
    for (const trial of trials.values()) if (!trial.after && trial.before?.loan === op) return true
    return false
  }

  function apply(peer: number, actor: Actor, order: Order, allowed: boolean, current: boolean) {
    if (!order || !validKey(order.op) || !validKey(order.owner)) return
    const { op, owner, action } = order
    const saved = state.receipts?.[owner]
    if (saved?.op === op) return saved
    const home = state.home
    const trial = trials.get(peer)
    let before: Piece | undefined, after: Piece | undefined
    function plan(): string {
      if (!allowed) return '房主尚未授予共建权限'
      if (!current) return expired
      if (action === 'finish') return ''
      if (!actor?.ready || actor.mode !== 'walk') return reach
      if (action === 'undo') {
        if (!trial) return '没有可以撤销的操作'
        before = trial.after
        after = trial.before ? placement(w, home, trial.before, trial.before) : undefined
        if (trial.before && !after) return expired
        if (before && !home.includes(before)) return expired
        if (after?.loan && !before && !state.returns?.[after.loan]) return expired
      } else {
        if (action !== 'place') {
          if (!Number.isInteger(order.index)) return expired
          before = home[order.index!]
          if (!before || !furniture(before.id)) return expired
        }
        if (action === 'place' || action === 'move') {
          if (!order.row) return expired
          after = placement(w, home, order.row, before)
          if (!after) return '摆件或坐标无效'
          if (!before) {
            if (
              !Number.isSafeInteger(order.available) ||
              order.available! < 1 ||
              order.available! > 1000000
            )
              return '没有可用的摆件'
            if (home.some((r) => r.loan === op) || state.returns?.[op]) return expired
            after.owner = owner
            after.loan = op
          }
        } else if (action === 'rename' && before?.stand === 'trophy' && typeof order.text === 'string') {
          after = { ...before, plaque: plaque(order.text) }
        } else if (action !== 'remove') return expired
      }
      if (before) {
        if (!reachable(actor.target, before)) return reach
        const error = removalError(home, before)
        if (error) return error
      }
      if (after) {
        if (!reachable(actor.target, after)) return reach
        if (after.stand && home.some((r) => r !== before && r.stand === after!.stand)) return '展位已被占用'
        if (action !== 'rename') return check(actor, after, before)
      }
      return ''
    }
    const reason = plan()
    const receipt = { op, reason }
    // Refusals from unknown visitors do not create permanent records.
    if (reason) return receipt
    const next = home.slice(),
      returns = { ...state.returns }
    let delta = {}
    if (before && after) next[home.indexOf(before)] = { ...after }
    else if (before) {
      next.splice(home.indexOf(before), 1)
      if (before.owner && before.loan) returns[before.loan] = { owner: before.owner, id: before.id }
      else delta = amount(before.id, 1)
    } else if (after) {
      next.push({ ...after })
      if (after.loan) delete returns[after.loan]
      else delta = amount(after.id, -1)
    }
    const receipts = { ...state.receipts, [owner]: receipt }
    // Inventory, placement and replay receipt must survive or roll back together.
    const error = writeStock(w, delta, 'receipts', receipts, { home: next, returns })
    if (error) return { op, reason: error }
    if (action === 'finish' || action === 'undo') trials.delete(peer)
    else
      trials.set(peer, {
        before,
        after: after ? next[before ? home.indexOf(before) : next.length - 1] : undefined,
      })
    refresh(next)
    return receipt
  }
  return { apply, held, finish: (id: number) => trials.delete(id), canUndo: (id: number) => trials.has(id) }
}
