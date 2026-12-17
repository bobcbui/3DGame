import {
  props,
  parts,
  stands,
  isFarm,
  plaque,
  limit,
  inHall,
  castleY,
  level,
} from '../../shared/home/catalog.mjs'
import { ground, support } from './plan.js'

type Item = keyof typeof props
type Part = keyof typeof parts
export type Piece = {
  id: Item | Part
  x: number
  z: number
  y?: number
  upper?: boolean
  yaw: number
  stand?: keyof typeof stands
  plaque?: string
  pattern?: number
  ready?: number
  hen?: boolean
  owner?: string
  loan?: string
}
export type Point = { x: number; y: number; z: number }
export const furniture = (id: unknown): id is Item => typeof id === 'string' && Object.hasOwn(props, id)
export const validKey = (s: unknown): s is string => typeof s === 'string' && /^[0-9a-f]{32}$/.test(s)
export const key = () =>
  Array.from(crypto.getRandomValues(new Uint8Array(16)), (n) => n.toString(16).padStart(2, '0')).join('')

// Only visual fields cross the room boundary. One bounded frame fits even
// 200 exhibits with 24 four-byte characters on every plaque.
export function pack(rows: Piece[]) {
  return rows.map((r) => [
    r.id,
    r.x,
    r.y ?? null,
    r.z,
    r.yaw,
    !!r.upper,
    r.stand ?? null,
    plaque(r.plaque),
    r.pattern ?? 0,
    r.ready ?? 0,
    !!r.hen,
  ])
}
export function unpack(data: unknown): Piece[] | undefined {
  if (!Array.isArray(data) || data.length > limit) return
  const rows: Piece[] = []
  for (const values of data) {
    if (!Array.isArray(values) || values.length !== 11) return
    const [id, x, y, z, yaw, upper, stand, text, pattern, ready, hen] = values
    if (
      (!furniture(id) && (typeof id !== 'string' || !Object.hasOwn(parts, id))) ||
      ![x, z, yaw, ready].every(Number.isFinite) ||
      x < -38303 ||
      x > 19297 ||
      z < -21031 ||
      z > 17369 ||
      Math.abs(yaw) > 1e6 ||
      typeof upper !== 'boolean' ||
      typeof hen !== 'boolean' ||
      (y === null ? !furniture(id) : !Number.isFinite(y) || Math.abs(y) > 1500) ||
      (upper && (!furniture(id) || !inHall(x, z, true))) ||
      (stand !== null && (!furniture(id) || !Object.hasOwn(stands, stand) || props[id][4] !== stand)) ||
      typeof text !== 'string' ||
      text.length > 48 ||
      ![0, 1, 2].includes(pattern) ||
      ready < 0 ||
      ready > Number.MAX_SAFE_INTEGER
    )
      return
    const row: Piece = { id: id as Item | Part, x, z, yaw, upper }
    if (y !== null) row.y = y
    if (stand) row.stand = stand
    if (furniture(id) && props[id][4] === 'trophy') {
      row.plaque = plaque(text)
      row.pattern = pattern
    }
    if (isFarm(id)) {
      row.ready = ready
      row.hen = id === 'coop' && hen
    }
    rows.push(row)
  }
  return rows
}

export function reachable(p: Point, row: Piece) {
  return (
    Math.hypot(p.x - row.x, p.z - row.z) <= 9 &&
    (row.y === undefined || Math.abs(p.y - row.y) <= 3) &&
    !!row.upper === (inHall(p.x, p.z, true) && p.y >= castleY + level - 0.23)
  )
}

// Rebuild a guest placement from the host's terrain, storey and exhibit stands.
// Never trust guest height, ownership, crop timers or specimen properties.
export function placement(
  w: { elevation: (x: number, z: number) => number },
  rows: Piece[],
  input: Piece,
  prior?: Piece
) {
  if (!input || !furniture(input.id) || (prior && input.id !== prior.id)) return
  const { x, z, yaw, id } = input
  if (
    ![x, z, yaw].every(Number.isFinite) ||
    x < -555 ||
    x > 175 ||
    z < -560 ||
    z > 262 ||
    Math.abs(yaw) > 1e6
  )
    return
  const upper = input.upper === true
  const row: Piece = { ...prior, id, x, z, yaw, upper, stand: undefined }
  const slot = props[id][4] as keyof typeof stands | undefined
  if (slot && !upper && Math.hypot(x - stands[slot], z + 2) < 0.1) {
    row.stand = slot
    row.x = stands[slot]
    row.z = -2
  }
  const base = rows.find((r) => r.id === 'floor' && support({ ...row, y: r.y }, r))
  row.y = (base?.y ?? ground(w, row.x, row.z, upper)) + (row.stand === 'trophy' ? 1 : 0.04)
  return row
}
