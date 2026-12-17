import { readFileSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { performance } from 'node:perf_hooks'
import assert from 'node:assert/strict'
import { spatialKernel } from '@niumaverse/engine/compute/bindings/spatial.js'
import { sampleHeight } from '@niumaverse/engine/terrain/height.js'
import hunt from '../content/tables/hunt.json' with { type: 'json' }

const grid = await spatialKernel(readFileSync('build/wasm/engine.wasm'))
const terrain = gunzipSync(readFileSync('content/terrain/survey.gzdata'))
const start = 4 + terrain.readUInt32LE(0)
const meta = JSON.parse(terrain.toString('utf8', 4, start))
grid.loadSurvey(terrain.subarray(start), meta.tiles)
const sites = [...hunt.beasts, ...hunt.chests, ...hunt.resources]
const positions = new Float32Array(sites.flatMap(([, x, z]) => [x, z]))
grid.loadPoints(positions)
const searches = sites.map(([, x, z]) => [Math.fround(x), Math.fround(z)])
function baseline(x, z, result) {
  let count = 0
  for (let i = 0; i < positions.length; i += 2) {
    const dx = positions[i] - x,
      dz = positions[i + 1] - z
    if (dx * dx + dz * dz <= 180 ** 2) {
      count++
      if (result) result.push(i / 2)
    }
  }
  return result ?? count
}
for (const [x, z] of searches) {
  assert.deepEqual(Array.from(grid.nearby(x, z, 180).sort()), baseline(x, z, []))
  assert.equal(grid.nearbyCount(x, z, 180), baseline(x, z))
  assert.ok(Number.isFinite(sampleHeight(grid, x, z, 4)))
}
function run(label, fn) {
  const times = []
  let checksum = 0
  for (let sample = 0; sample < 9; sample++) {
    const begin = performance.now()
    for (let i = 0; i < 10000; i++) {
      const [x, z] = searches[i % searches.length]
      checksum += fn(x, z)
    }
    if (sample > 1) times.push(performance.now() - begin)
  }
  times.sort((a, b) => a - b)
  console.log(label + ' 10000 queries, median ' + times[3].toFixed(2) + ' ms')
  return checksum
}
console.log('Verified ' + sites.length + ' live spawn, chest and resource sites')
const js = run('JS radius count', (x, z) => baseline(x, z))
const copied = run('Zig WASM radius count with ID copy', (x, z) => grid.nearby(x, z, 180).length)
assert.equal(js, copied)
const wasm = run('Zig WASM radius count', (x, z) => grid.nearbyCount(x, z, 180))
assert.equal(js, wasm)
run('Zig WASM terrain height', (x, z) => sampleHeight(grid, x, z, 4))
