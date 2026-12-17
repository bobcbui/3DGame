// Only data and headless rules can enter the server graph.
import { settings as princess } from './princess/shared/settings.ts'
import { settings as tanks } from './tanks/shared/settings.ts'
import { settings as fogharbor } from './fogharbor/shared/settings.ts'
import { settings as stargate } from './stargate/shared/settings.ts'
import { settings as shooter } from './shooter/shared/settings.ts'
import { settings as defense } from './defense/shared/settings.ts'

export const games = { princess, tanks, fogharbor, stargate, shooter, defense }
export type GameId = keyof typeof games
export const isGame = (id: unknown): id is GameId => typeof id === 'string' && Object.hasOwn(games, id)
export const rooms = { princess: princess.room }
