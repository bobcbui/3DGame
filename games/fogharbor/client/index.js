import { archive } from '@niumaverse/engine/assets/assets.js'
import { street } from '@niumaverse/gameplay/neon.js'
export async function create(world) {
  world.action = (k) => {
    if (k !== 'KeyT') return false
    world.freezeTraffic = !world.freezeTraffic
    return true
  }
  await street(world, await archive('scenes/district.fog'), false)
}
