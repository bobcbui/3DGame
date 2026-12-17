export const sessionVersion = 1
export type Position = { x: number; y: number; z: number }
export type Command =
  | { action: 'enter'; game: string; identity: string; version: number }
  | { action: 'move'; position: Position }
  | { action: 'gather'; id: string; position: Position }
  | { action: 'defense'; op: 'build'; pad: number; choice: string }
  | { action: 'defense'; op: 'start' | 'pause' }
  | { action: 'defense'; op: 'poll'; rate: 1 | 2 }
  | { action: 'leave' }

export type Result = {
  ok: boolean
  reason?: string
  position?: Position
  ground?: number
  nearby?: number
  defense?: { state: unknown; shots: number[][] }
  reward?: { item: string; count: number; xp: number; until: number }
}
export type SessionPacket = { kind: 'simulation'; seq: number; command: Command }
export type Reply = { kind: 'simulation'; seq: number; result: Result }
export function validPosition(p: Position | null | undefined) {
  return !!p && [p.x, p.y, p.z].every(Number.isFinite) && Math.abs(p.y) < 5000
}
