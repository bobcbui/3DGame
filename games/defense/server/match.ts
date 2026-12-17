import { battle } from '../shared/battle.js'
import rules from '../../../content/rules/waves.json' with { type: 'json' }
import type { Command, Result } from '@niumaverse/shared/network/session.ts'

// Simulation time belongs to the worker. Pause if a window is suspended and stops polling.
export function createMatch() {
  const sim = battle()
  const shots: number[][] = []
  let rate = 1,
    remaining = 0
  return {
    advance(dt: number) {
      if (remaining <= 0 || sim.state.phase !== 'wave') return
      remaining -= dt
      for (let i = 0; i < rate; i++)
        sim.tick(dt, (pad: number, unit: { x: number; z: number }, color: number) => {
          if (shots.length < 64) shots.push([pad, unit.x, unit.z, color])
        })
    },
    command(c: Extract<Command, { action: 'defense' }>): Result {
      if (c.op === 'start') sim.start()
      else if (c.op === 'build') {
        const { pad, choice } = c
        if (
          !Number.isInteger(pad) ||
          typeof choice !== 'string' ||
          !(choice === 'sell' || choice === 'draw' || Object.hasOwn(rules.TRAPS, choice)) ||
          !sim.build(pad, choice)
        )
          return { ok: false, reason: 'cost' }
      } else if (c.op === 'poll') {
        rate = c.rate === 2 ? 2 : 1
        remaining = 0.35
      } else if (c.op === 'pause') remaining = 0
      else return { ok: false, reason: 'command' }
      return { ok: true, defense: { state: sim.state, shots: shots.splice(0) } }
    },
  }
}
