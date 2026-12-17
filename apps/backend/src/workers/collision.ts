import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { gunzipSync } from 'node:zlib'
import { staticWorld } from '@niumaverse/engine/physics/static.ts'
import type { GameId } from '@niumaverse/games/server.ts'

export function collisions(dir: string) {
  const cache = new Map<GameId, ReturnType<typeof staticWorld>>()
  function load(game: GameId) {
    const base = join(dir, 'data', 'collision', game)
    if (game === 'fogharbor') {
      const buf = gunzipSync(readFileSync(base + '.gzdata'))
      return staticWorld([], new Float32Array(buf.buffer, buf.byteOffset, buf.byteLength / 4))
    }
    return staticWorld(JSON.parse(readFileSync(base + '.json', 'utf8')))
  }
  return {
    scene(game: GameId) {
      const cached = cache.get(game)
      if (cached) return cached
      const scene = load(game)
      cache.set(game, scene)
      return scene
    },
    dispose() {
      for (const scene of cache.values()) scene.dispose()
      cache.clear()
    },
  }
}
