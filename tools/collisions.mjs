import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { gunzipSync, gzipSync } from 'node:zlib'
import { cover } from '../games/tanks/shared/field.mjs'
import layout from '../content/rules/layout.json' with { type: 'json' }
import scenery from '../content/tables/scenery.json' with { type: 'json' }

// Extract just the collision primitives from the same assets the renderer loads.
function scene(file) {
  const buf = gunzipSync(readFileSync('content/scenes/' + file))
  const offset = 4 + buf.readUInt32LE(0)
  const meta = JSON.parse(buf.toString('utf8', 4, offset))
  return { meta, read: ([start, size]) => buf.subarray(offset + start, offset + start + size) }
}
export function buildCollisions(dir) {
  const target = dir + '/collision/'
  mkdirSync(target, { recursive: true })
  function boxes(game, rows) {
    if (rows.some((row) => row.length < 6 || !row.every(Number.isFinite)))
      throw Error('Invalid collider in ' + game)
    writeFileSync(target + game + '.json', JSON.stringify(rows))
  }
  boxes('stargate', scene('stargate.stage').meta.boxes)
  boxes('tanks', cover)
  boxes('princess', scenery.boxes)
  boxes(
    'shooter',
    [...layout.walls, ...layout.cover, ...layout.supports].map(([x, z, w, d, h]) => [x, h / 2, z, w, h, d])
  )
  boxes(
    'defense',
    [-18, 18].map((x) => [x, 2, 18, 5, 4, 4])
  )
  const fog = scene('district.fog')
  writeFileSync(target + 'fogharbor.gzdata', gzipSync(fog.read(fog.meta.walls)))
}
