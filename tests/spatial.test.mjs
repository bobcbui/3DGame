import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { compute } from '@niumaverse/engine/compute/index.js'

const binary = readFileSync('build/wasm/engine.wasm')
async function make() {
  const grid = await compute(new Response(binary))
  grid.reset()
  return grid
}
test('support heights, walls, step limit, overhead bridge and reset', async () => {
  const grid = await make()
  grid.box(0, -0.5, 0, 22, 1, 22)
  grid.box(1, 0.125, 0, 0.7, 0.25, 3)
  grid.box(-2, 1, 0, 0.2, 2, 4)
  grid.box(0, 5.5, 0, 8, 0.4, 4)
  assert.equal(grid.sample(0, 0, 0, 0.23, 1.6, -2), 0)
  assert.equal(grid.sample(1, 0, 0, 0.23, 1.6, -2), 0.25)
  assert.equal(grid.sample(-1.79, 0, 0, 0.23, 1.6, -2), -10000)
  assert.ok(Math.abs(grid.sample(0, 5.7, 0, 0.23, 1.6, -2) - 5.7) < 0.01)
  grid.reset()
  assert.equal(grid.size(), 0)
  assert.equal(grid.sample(0, 0, 0, 0.23, 1.6, -2), -2)
})
test('Fog Harbor street collision set and walking route', async () => {
  const grid = await make()
  const file = gunzipSync(readFileSync('content/scenes/district.fog'))
  const base = 4 + file.readUInt32LE(0)
  const {
    walls: [offset, bytes],
  } = JSON.parse(file.toString('utf8', 4, base))
  const data = new Float32Array(
    file.buffer.slice(file.byteOffset + base + offset, file.byteOffset + base + offset + bytes)
  )
  let expected
  for (const cellSize of [4, 1]) {
    grid.reset(cellSize)
    const start = performance.now()
    grid.insert(data)
    const inserted = performance.now()
    assert.equal(grid.size(), bytes / 36)
    for (let i = 0; i < 100; i++) assert.ok(grid.sample(0.94, 0, 10.25 - i * 0.06, 0.25, 1.5, 0) >= 0)
    const iterations = 10000
    const results = new Float32Array(iterations)
    function run() {
      const t = performance.now()
      for (let i = 0; i < iterations; i++) {
        results[i] = grid.sample((i % 100) * 0.15 - 7.5, 0, Math.floor(i / 100) * 0.3 - 17, 0.25, 1.55, 0)
      }
      return performance.now() - t
    }
    run()
    const medianMs = Array.from({ length: 5 }, run).sort((a, b) => a - b)[2]
    assert.ok(results.some((x) => x < 0) && results.some((x) => x >= 0))
    expected ??= results.slice()
    assert.deepEqual(results, expected)
    console.log({
      cellSize,
      triangles: grid.size(),
      buildMs: inserted - start,
      queries: iterations,
      medianMs,
    })
  }
})

test('Zig routes around a wall and returns the destination for open ground', async () => {
  const nav = await make()
  const a = { x: 0, y: 0, z: 0 },
    b = { x: 4, y: 0, z: 0 }
  assert.deepEqual(nav.waypoint(a, b, 0), { x: 4, z: 0 })
  nav.box(0.58, 1, 0, 0.24, 2, 3)
  const goal = nav.waypoint(a, b, 0)
  assert.ok(goal && Math.abs(goal.z) > 0.5 && goal.x === 0)
})
test('Zig follows a continuous slope in both directions, even when the goal is above a single step', async () => {
  const nav = await make()
  nav.insert(new Float32Array([0, 0, -2, 12, 3, -2, 12, 3, 2, 0, 0, -2, 12, 3, 2, 0, 0, 2]))
  const low = { x: 0, y: 0, z: 0 },
    high = { x: 12, y: 3, z: 0 }
  assert.deepEqual(nav.waypoint(low, high, -10), { x: 12, z: 0 })
  assert.deepEqual(nav.waypoint(high, low, -10), { x: 0, z: 0 })
})
