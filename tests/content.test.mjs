import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdirSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { copyContent, pruneWebChunks } from '../tools/content.mjs'

test('web and desktop cleanup only removes expired hashed chunks', (t) => {
  const web = mkdtempSync(join(tmpdir(), 'niumaverse-chunks-'))
  t.after(() => rmSync(web, { recursive: true, force: true }))
  const dir = join(web, 'modules')
  const current = 'client-ABCD1234.js'
  const keep = new Set([current])
  pruneWebChunks(web, keep)
  mkdirSync(dir)
  for (const file of [current, 'chunk-EFGH5678.js', 'custom.js', 'notes.txt'])
    writeFileSync(join(dir, file), '')
  pruneWebChunks(web, keep)
  assert.deepEqual(readdirSync(dir).sort(), [current, 'custom.js', 'notes.txt'])
})

test('public content includes runtime files only, even when local source models are present', (t) => {
  const root = mkdtempSync(join(tmpdir(), 'niumaverse-content-'))
  t.after(() => rmSync(root, { recursive: true, force: true }))
  const source = join(root, 'content')
  const destination = join(root, 'data')
  const runtime = [
    'covers/card.webp',
    'icons/skills/example.svg',
    'licenses/LICENSE.md',
    'maps/chart.png',
    'models/fauna/example.glb',
    'rigs/poses/example.rig',
    'scenes/example.stage',
    'tables/catalog.json',
    'terrain/survey.gzdata',
    'textures/characters/example.webp',
  ]
  const offline = [
    'models/source/local/avatars/player.vrm',
    'models/extra.VRM',
    'models/source/mesh.glb',
    'references/design.png',
    'textures/source/paint.png',
    'tables/source/plan.json',
    'rules/layout.json',
  ]
  for (const name of [...runtime, ...offline]) {
    const file = join(source, name)
    mkdirSync(dirname(file), { recursive: true })
    writeFileSync(file, name)
  }
  copyContent(source, destination)
  const files = readdirSync(destination, { recursive: true, withFileTypes: true })
    .filter((file) => file.isFile())
    .map((file) => join(file.parentPath, file.name))
  assert.deepEqual(files.sort(), runtime.map((name) => join(destination, name)).sort())
})
