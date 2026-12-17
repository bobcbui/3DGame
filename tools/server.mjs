import { build } from 'esbuild'
import { buildCollisions } from './collisions.mjs'
import { cpSync, mkdirSync } from 'node:fs'
const dir = 'build/server'
mkdirSync(dir + '/data/terrain', { recursive: true })
await build({
  entryPoints: {
    server: 'apps/backend/src/bootstrap/standalone.ts',
    embedded: 'apps/backend/src/bootstrap/embedded.ts',
    simulation: 'apps/backend/src/workers/simulation.ts',
  },
  bundle: true,
  platform: 'node',
  target: 'node24',
  format: 'cjs',
  outdir: dir,
  outExtension: { '.js': '.cjs' },
  legalComments: 'eof',
  logLevel: 'info',
})
buildCollisions(dir + '/data')
cpSync('build/wasm/engine.wasm', dir + '/engine.wasm')
cpSync('content/terrain/survey.gzdata', dir + '/data/terrain/survey.gzdata')
