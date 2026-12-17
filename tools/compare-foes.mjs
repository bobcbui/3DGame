// Fixed reference cases captured from the original combat simulation.
import { readFileSync } from 'node:fs'
import { strict as assert } from 'node:assert'
import { Vector3 } from 'three/webgpu'
import hunt from '../content/tables/hunt.json' with { type: 'json' }
import { pattern } from '@niumaverse/games/princess/client/combat/pattern.js'

const reference = JSON.parse(
  readFileSync(new URL('../tests/fixtures/foe-reference.json', import.meta.url), 'utf8')
)
let worst = 0
const counts = new Map()
for (const [kind, x, z, rage, surge, duration, zones] of reference) {
  const [name, , max, size, , tier] = hunt.species[kind]
  const f = {
    kind,
    tier,
    size,
    level: 1,
    max,
    health: rage ? max / 2 : max,
    surge: !surge,
    obj: { position: new Vector3() },
  }
  const cast = pattern(f, new Vector3(x, 0, z), 0)
  assert.equal(cast.zones.length, zones.length, name)
  assert.equal(cast.angry, rage, name)
  assert.equal(cast.surge, surge, name)
  const errors = [Math.abs(cast.duration - duration)]
  for (const [i, zone] of cast.zones.entries()) {
    const values = [zone.x, zone.z, zone.radius, zone.inner]
    errors.push(...values.map((v, col) => Math.abs(v - zones[i][col])))
  }
  const largest = Math.max(...errors)
  assert.ok(largest < 1e-5, name + ' ' + largest)
  worst = Math.max(worst, largest)
  counts.set(kind, (counts.get(kind) ?? 0) + 1)
}
for (let i = 10; i < hunt.species.length; i++) assert.equal(counts.get(i), 4, hunt.species[i][0])
console.log(reference.length + ' casts checked, maximum absolute error ' + worst)
