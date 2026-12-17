import hunt from '../../../content/tables/hunt.json' with { type: 'json' }
import type { spatialKernel } from '@niumaverse/engine/compute/bindings/spatial.js'

const sites = hunt.resources.map(([id, x, z, item, count]) => ({
  id: String(id),
  x: Number(x),
  z: Number(z),
  item: String(item),
  count: Number(count),
}))
export const mapPoints = new Float32Array(
  [
    ...sites.map((s) => [s.x, s.z]),
    ...hunt.beasts.map((r) => [Number(r[1]), Number(r[2])]),
    ...hunt.chests.map((r) => [Number(r[1]), Number(r[2])]),
  ].flat()
)

export function gather(
  kernel: Awaited<ReturnType<typeof spatialKernel>>,
  x: number,
  z: number,
  id: string
) {
  for (const index of kernel.nearby(x, z, 2.7)) {
    const site = sites[index]
    if (site?.id === id && Math.hypot(x - site.x, z - site.z) < 2.7) {
      return { item: site.item, count: site.count, xp: 18, cooldown: hunt.cooldown * 1000 }
    }
  }
}
