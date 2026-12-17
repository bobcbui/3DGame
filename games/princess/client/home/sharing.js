import { key, pack, unpack, validKey, furniture } from './layout.ts'
import { loans } from './loans.ts'
import { authority } from './authority.ts'
import { writeStock } from './inventory.js'
import { validate } from './plan.js'
import { plaque } from '../../shared/home/catalog.mjs'

// Authoritative layouts use per-visitor revisions. An index refers only to
// the exact snapshot the visitor was shown, never a newly inserted object.
export function sharing(w, room, view, now = () => performance.now()) {
  const state = w.progress
  const guest = !room.hosting
  const peers = new Map()
  let site,
    rev,
    book,
    allowed = false,
    undo = false,
    poll = 0,
    closed = false
  const live = () => !closed && (!guest || allowed) && !book?.read()?.pending
  if (!guest) {
    site = state.homestead
    if (!validKey(site)) {
      site = key()
      const error = writeStock(w, {}, 'homestead', site)
      if (error) throw Error(error)
    }
  }
  // Validation uses the visiting player's floor and the host's static bodies.
  const outside = Object.create(w)
  outside.elevation = w.encounters?.elevation ?? w.elevation
  function check(actor, row, before) {
    const context = Object.assign(Object.create(outside), {
      vault: false,
      grounded: true,
      swim: false,
      player: { position: actor.target },
    })
    const test = () => validate(context, state.home, row, before, view.bodies(before))
    return w.encounters ? w.encounters.around(row.x, row.z, 4, test) : test()
  }
  const server = guest ? null : authority(outside, check, view.accept)
  const send = (id, data) => room.direct(id, { build: { site, ...data } })
  function snapshot(id, advance = true) {
    const peer = peers.get(id)
    if (!peer) return
    if (advance) peer.rev = key()
    send(id, { rev: peer.rev, allowed: peer.allowed, undo: server.canUndo(id), rows: pack(state.home) })
  }
  function publish() {
    for (const id of peers.keys()) snapshot(id)
  }
  function joined(id) {
    if (guest || id === 1) return
    peers.set(id, { allowed: false })
    snapshot(id)
  }
  function authorize(id, on) {
    const peer = peers.get(id)
    if (!peer || peer.allowed === on) return
    peer.allowed = on
    if (!on) server.finish(id)
    snapshot(id)
    room.changed()
  }
  function dropped(id) {
    if (!guest) server.finish(id)
    peers.delete(id)
  }
  function request(id, { build: q }) {
    const peer = peers.get(id)
    if (!peer || q.site !== site) return
    peer.received = true
    if (q.order) {
      const order = q.order
      if (!validKey(order.owner) || !validKey(order.op)) return
      if (peer.owner && peer.owner !== order.owner) return
      peer.owner = order.owner
      const result = server.apply(id, room.members.get(id), order, peer.allowed, peer.rev === order.rev)
      if (!result) return
      if (result.reason && peer.rev === order.rev) snapshot(id)
      send(id, { result })
      return
    }
    if (q.rev !== peer.rev && !q.ack) snapshot(id, false)
    if (!validKey(q.owner) || (peer.owner && peer.owner !== q.owner)) return
    peer.owner = q.owner
    const returns = state.returns ?? {}
    if (validKey(q.ack) && returns[q.ack]?.owner === q.owner && !server.held(q.ack)) {
      const next = { ...returns }
      delete next[q.ack]
      writeStock(w, {}, 'returns', next)
      return
    }
    for (const [op, r] of Object.entries(returns)) {
      if (r.owner === q.owner && !server.held(op)) {
        send(id, { refund: op })
        break
      }
    }
  }
  function sync() {
    if (closed || now() < poll) return
    poll = now() + 900
    if (!guest) {
      for (const [id, p] of peers) if (!p.received) snapshot(id, false)
      return
    }
    if (!book) return
    const account = book.read()
    const order = account?.pending
    room.request({ build: { site, rev, owner: account?.owner, order } })
  }
  function apply({ build: m }) {
    if (!guest || closed || !validKey(m.site) || (site && site !== m.site)) return
    if (m.rows) {
      if (
        !validKey(m.rev) ||
        rev === m.rev ||
        typeof m.allowed !== 'boolean' ||
        typeof m.undo !== 'boolean'
      )
        return
      const rows = unpack(m.rows)
      if (!rows) return
      const initial = !book
      site = m.site
      book ??= loans(w, site)
      rev = m.rev
      if (allowed !== m.allowed)
        room.notify(m.allowed ? '房主已允许共建　F9 家园布置' : '房主已撤销共建权限')
      allowed = m.allowed
      undo = m.undo
      view.show(rows)
      room.changed()
      if (initial) {
        poll = 0
        sync()
      }
    } else if (m.result && book) {
      const text = book.settle(m.result)
      if (text) {
        view.message(text)
        view.changed()
        poll = 0
      }
    } else if (book && validKey(m.refund)) {
      const text = book.redeem(m.refund)
      if (text === undefined) return
      if (text) {
        view.message(text)
        view.changed()
      }
      room.request({ build: { site, owner: book.read().owner, ack: m.refund } })
    }
  }
  function submit(edit) {
    if (!live()) return allowed ? '请等待上次布置确认' : '需要房主允许共建'
    const error = book.reserve(edit, rev)
    if (error) return error
    poll = 0
    sync()
    view.changed()
    return '等待房主确认'
  }
  return {
    guest,
    live,
    joined,
    dropped,
    authorize,
    publish,
    apply,
    request,
    sync,
    allowed: (id) => id === 1 || (guest ? id === room.self && allowed : peers.get(id)?.allowed),
    canUndo: () => undo && live(),
    undo: () => submit({ action: 'undo' }),
    finish: () => submit({ action: 'finish' }),
    place(row, before) {
      if (!furniture(row.id)) return '仅房主可以拼建'
      const index = before ? view.rows().indexOf(before) : undefined
      if (index === -1) return '摆件已变更'
      const { id, x, z, yaw, upper, stand } = row
      return submit({ action: before ? 'move' : 'place', index, row: { id, x, z, yaw, upper, stand } })
    },
    remove: (row) => submit({ action: 'remove', index: view.rows().indexOf(row) }),
    rename: (row, text) =>
      submit({ action: 'rename', index: view.rows().indexOf(row), text: plaque(text) }),
    dispose() {
      closed = true
      peers.clear()
      view.restore()
    },
  }
}
