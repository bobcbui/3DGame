import { readRoute } from '../../shared/riding/library.mjs'

type Position = { x: number; y: number; z: number }
type Member = { ready: boolean; name: string; mode: string; target: Position }
type Time = { name: string; ms: number }
type Result = Time & { runner: string }
type Route = {
  name: string
  revision: number
  mode: number
  gates: number[][]
  jumps: number[]
  trial?: boolean
  best?: number
  scores?: Result[]
}
type Entry = Route & { top: Time[] }
type Height = (x: number, z: number) => number
type Room = {
  hosting: boolean
  self: number
  members: Map<number, Member>
  broadcast: (msg: object) => void
  request: (msg: object) => void
}
type Session = {
  courses: () => Route[]
  commit: (index: number, scores: Result[]) => boolean
  advance: (slot: number, next: number, text: string) => void
  height: Height
  clock: () => number
}
type Command =
  | { course: 'read'; slot: number }
  | { course: 'start'; slot: number; runner: string }
  | { course: 'cancel' }
type Update =
  | { course: 'entry'; to?: number; slot: number; count: number; row: Route; top: Time[] }
  | { course: 'flag'; to: number; slot: number; next: number; text: string }
type Attempt = { slot: number; runner: string; start: number; index: number; x: number; z: number }
const validMs = (ms: unknown): ms is number => typeof ms === 'number' && Number.isSafeInteger(ms) && ms > 0
const validName = (s: unknown): s is string => typeof s === 'string' && s.length > 0 && s.length <= 64
export const runnerId = (s: unknown): s is string => typeof s === 'string' && /^[a-f0-9]{32}$/.test(s)
function mode(m: Member) {
  if (!m.ready) return -1
  switch (m.mode) {
    case 'swim':
    case 'walk':
    case 'jump':
      return 0
    case 'horse':
      return 1
    case 'car':
    case 'kart':
      return 2
    default:
      return -1
  }
}

export function atStart(row: Route, p: Position, vehicle: number) {
  const [x, z] = row.gates[0]
  return row.mode === vehicle && Math.hypot(p.x - x, p.z - z) <= 6
}

// Use the same horizontal thresholds for the local player and remote poses.
// Jump gates additionally require clearance from the ground at the actual crossing.
export function checkpoint(
  row: Route,
  index: number,
  last: Pick<Position, 'x' | 'z'>,
  p: Position,
  vehicle: number,
  height: Height
) {
  if (vehicle !== row.mode || Math.hypot(last.x - p.x, last.z - p.z) > 25) return -1
  const [x, z] = row.gates[index]
  const jumping = row.jumps.includes(index)
  if (Math.hypot(x - p.x, z - p.z) > (jumping ? 2 : 4)) return index
  if (jumping && p.y - height(p.x, p.z) < 0.32) return index
  return index + 1
}

export function podium(row: Route, owner: string): Time[] {
  const records: Time[] = (row.scores ?? []).map(({ name, ms }) => ({ name, ms }))
  if (row.best) records.push({ name: owner, ms: row.best })
  return records.sort((a, b) => a.ms - b.ms).slice(0, 8)
}
function finish(row: Route, runner: string, name: string, ms: number) {
  const current = row.scores ?? []
  const prior = current.find((t) => t.runner === runner)
  if (prior && prior.ms <= ms) return
  return [...current.filter((t) => t.runner !== runner), { name, ms, runner }]
}

// Public slots stay stable when the owner removes a private draft or publishes
// it after a trial. Save identities never appear in the public course book.
export function competition(room: Room, session: Session) {
  const runs = new Map<number, Attempt>()
  const identities = new Map<number, string>()
  const published: number[] = []
  const entries: Entry[] = []
  const listeners = new Set<() => void>()
  let expected = 1,
    lastRequest = -Infinity,
    waiting = -1
  const notify = () => listeners.forEach((fn) => fn())
  if (room.hosting)
    session.courses().forEach((row, i) => {
      if (!row.trial) published.push(i)
    })
  function discarded(index: number) {
    for (let i = 0; i < published.length; i++) if (published[i] > index) published[i]--
  }
  const localIndex = (slot: number) => published[slot]
  function share(slot: number, to?: number) {
    const row = session.courses()[localIndex(slot)]
    if (!row || row.trial) return
    const { name, revision, mode, gates, jumps } = row
    const top = podium(row, room.members.get(room.self)?.name ?? '房主')
    room.broadcast({
      course: 'entry',
      to,
      slot,
      count: published.length,
      row: { name, revision, mode, gates, jumps },
      top,
    })
  }
  function update(index: number) {
    if (!room.hosting || session.courses()[index]?.trial) return
    let slot = published.indexOf(index)
    if (slot < 0) slot = published.push(index) - 1
    share(slot)
    notify()
  }
  function send(id: number, slot: number, next: number, text = '') {
    room.broadcast({ course: 'flag', to: id, slot, next, text })
  }
  function cancel(id: number, text = '已结束本次路线挑战') {
    const run = runs.get(id)
    if (!run) return
    runs.delete(id)
    send(id, run.slot, -1, text)
  }
  // Evaluate every received pose, including while the host has a menu open.
  // Only the room clock and host's persisted course can decide a finish.
  function pose(id: number) {
    const run = runs.get(id)
    if (!run) return
    const m = room.members.get(id),
      index = localIndex(run.slot)
    const row = session.courses()[index]
    if (!m || !row) return cancel(id)
    const next = checkpoint(row, run.index, run, m.target, mode(m), session.height)
    if (next < 0) return cancel(id)
    run.x = m.target.x
    run.z = m.target.z
    if (next === run.index) return
    run.index = next
    if (next < row.gates.length) return send(id, run.slot, next)
    const ms = Math.max(1, Math.round(session.clock() - run.start))
    const scores = finish(row, run.runner, m.name, ms)
    if (scores && !session.commit(index, scores)) return cancel(id, '房主保存失败，请回到起点重试')
    if (scores) share(run.slot)
    notify()
    cancel(id, row.name + '　完赛 ' + (ms / 1000).toFixed(2) + ' 秒')
  }
  function request(id: number, msg: Command) {
    const m = room.members.get(id)
    if (!room.hosting || id === room.self || !m) return
    if (msg.course === 'cancel') return cancel(id)
    const slot = msg.slot
    if (!Number.isSafeInteger(slot) || slot < 0 || slot >= published.length) return
    if (msg.course === 'read') return share(slot, id)
    if (msg.course !== 'start' || !runnerId(msg.runner) || runs.has(id)) return
    const row = session.courses()[localIndex(slot)]
    if (!row || row.trial || !atStart(row, m.target, mode(m)))
      return send(id, slot, -1, '请按指定方式回到起点 6 米内')
    if (identities.has(id) && identities.get(id) !== msg.runner)
      return send(id, slot, -1, '本次连接的参赛身份已改变，请重新进房')
    identities.set(id, msg.runner)
    const { x, z } = m.target
    runs.set(id, { slot, runner: msg.runner, x, z, index: 1, start: session.clock() })
    send(id, slot, 1)
  }
  function apply(msg: Update) {
    if (room.hosting || (msg.to != null && msg.to !== room.self)) return
    const { slot } = msg
    if (!Number.isSafeInteger(slot) || slot < 0) return
    if (msg.course === 'entry') {
      const { count, top } = msg
      if (
        !Number.isSafeInteger(count) ||
        count < expected ||
        count > 65536 ||
        slot >= count ||
        !Array.isArray(top) ||
        top.length > 8 ||
        !top.every((t) => validName(t?.name) && validMs(t.ms)) ||
        !Number.isSafeInteger(msg.row?.revision) ||
        msg.row.revision < 1
      )
        return
      const row = readRoute(msg.row, msg.row.revision)
      if (!row) return
      expected = count
      if (slot > entries.length) return
      entries[slot] = { ...row, top: top.map(({ name, ms }) => ({ name, ms })) }
      if (slot === waiting) waiting = -1
      notify()
    } else if (msg.course === 'flag') {
      const { next } = msg
      if (
        msg.to === room.self &&
        entries[slot] &&
        Number.isSafeInteger(next) &&
        (next === -1 || (next > 0 && next < entries[slot].gates.length)) &&
        typeof msg.text === 'string' &&
        msg.text.length <= 120
      ) {
        session.advance(slot, next, msg.text)
      }
    }
  }
  function sync() {
    // One bounded revision per message. Do not overflow the bridge by
    // pushing every route and hundreds of gates together when a player joins.
    if (room.hosting || entries.length >= expected) return
    const now = session.clock()
    if (waiting === entries.length && now - lastRequest < 1200) return
    waiting = entries.length
    lastRequest = now
    room.request({ course: 'read', slot: waiting })
  }
  return {
    entries,
    request,
    apply,
    pose,
    sync,
    update,
    discarded,
    leave(id: number) {
      runs.delete(id)
      identities.delete(id)
    },
    subscribe(fn: () => void) {
      listeners.add(fn)
      return () => {
        listeners.delete(fn)
      }
    },
    get ready() {
      return room.hosting || entries.length === expected
    },
    close() {
      identities.clear()
      runs.clear()
      listeners.clear()
    },
  }
}
