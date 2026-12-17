import { loot } from '../loot.js'

// Validate a late delivery against the same formations even after the trail
// has been unloaded. Never accept a list of items or arbitrary XP from a peer.
function entry(herd, uid, rank) {
  const permanent = herd.animals.find((f) => !f.run && !f.trail && f.uid === uid)
  if (permanent) return permanent
  const found = typeof uid === 'string' && /^trail\/([0-3])\/([0-3])\/0$/.exec(uid)
  if (!found || !Number.isInteger(rank) || rank < 1 || rank > 20) return
  const area = +found[1],
    index = +found[2],
    row = herd.packs[area][index]
  if (row) return { kind: row[0], level: herd.packLevel(area, index, rank), home: { z: row[2] } }
}

function grant(w, f, msg) {
  const state = w.progress,
    previous = state.huntReceipts ?? []
  if (previous.includes(msg.stamp)) return
  const guard = w.herd.guards.get(f.site)
  const before = {
    hunt: state.hunt,
    boss: state.boss,
    credits: state.credits,
    xp: state.xp,
    crystalReward: state.crystalReward,
    huntReceipts: previous,
    beasts: { ...state.beasts },
    guards: { ...state.guards },
  }
  const bag = { ...w.bag }
  try {
    if (guard != null && msg.cleared === true) state.guards[guard] = true
    state.huntReceipts = [...previous.slice(-255), msg.stamp]
    loot(w, w.herd.book, f)
  } catch (error) {
    Object.assign(state, before)
    for (const key of Object.keys(w.bag)) if (!(key in bag)) delete w.bag[key]
    Object.assign(w.bag, bag)
    throw error
  }
  w.unlock('pine_water_hat')
}

export function spoils(w, room) {
  const pending = new Map()
  let report
  function receive(msg) {
    if (msg.to !== room.self || typeof msg.stamp !== 'string' || !/^[0-9a-f]{32}$/.test(msg.stamp)) return
    const f = entry(w.herd, msg.uid, msg.rank)
    if (!f) return
    grant(w, f, msg)
    if (!room.hosting) room.request({ hunt: 'ack', stamp: msg.stamp })
  }
  function show(msg) {
    if (
      typeof msg.name !== 'string' ||
      msg.name.length > 48 ||
      !Array.isArray(msg.players) ||
      msg.players.length > 128 ||
      !msg.players.every(
        (p) =>
          typeof p?.name === 'string' &&
          p.name.length <= 48 &&
          Number.isSafeInteger(p.hits) &&
          p.hits >= 0 &&
          [0, 1, 2].includes(p.runes)
      )
    )
      return
    report = { name: msg.name, players: msg.players }
    room.changed()
  }
  function settle(f, rank, cleared) {
    const players = [...f.contributors.values()].map(({ name, hits, mask }) => ({
      name,
      hits,
      runes: (mask & 1) + (mask >> 1),
    }))
    const summary = { hunt: 'report', name: f.name, players }
    show(summary)
    room.broadcast(summary)
    const stamp = Array.from(crypto.getRandomValues(new Uint32Array(4)), (v) =>
      v.toString(16).padStart(8, '0')
    ).join('')
    for (const to of f.contributors.keys()) {
      const msg = { hunt: 'reward', to, stamp, uid: f.uid, rank, cleared }
      if (to === room.self) receive(msg)
      else {
        const queue = pending.get(to) ?? new Map()
        queue.set(stamp, msg)
        if (queue.size > 128) queue.delete(queue.keys().next().value)
        pending.set(to, queue)
        if (room.members.has(to)) room.broadcast(msg)
      }
    }
    if (pending.size > 128) pending.delete(pending.keys().next().value)
  }
  return {
    get report() {
      return report
    },
    receive,
    show,
    settle,
    joined(id) {
      if (report) room.broadcast({ hunt: 'report', ...report })
      for (const msg of pending.get(id)?.values() ?? []) room.broadcast(msg)
    },
    ack(id, stamp) {
      const queue = pending.get(id)
      if (queue?.delete(stamp) && !queue.size) pending.delete(id)
    },
  }
}
