export type Profile = {
  owned: string[]
  games?: { princess?: { xp?: number }; tanks?: { wins?: number }; shooter?: { best?: number } }
  quality: number
  xp: number
  bag?: Record<string, number>
  backend?: string
  stars?: string[]
  recent?: string[]
  [key: string]: unknown
}
