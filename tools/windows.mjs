import { readdirSync, cpSync, mkdirSync, renameSync, writeFileSync, existsSync, unlinkSync } from 'node:fs'
import { build } from 'esbuild'
import { pruneWebChunks } from './content.mjs'
import { createRequire } from 'node:module'
import { dirname } from 'node:path'

if (process.platform !== 'win32' || process.arch !== 'x64') throw Error('请在 Windows x64 上打包桌面版')
const require = createRequire(import.meta.url)
const out = 'build/desktop/windows-x64'
const app = out + '/resources/app'
mkdirSync(app, { recursive: true })
cpSync(dirname(require('electron')), out, { recursive: true })
if (existsSync(out + '/resources/default_app.asar')) unlinkSync(out + '/resources/default_app.asar')
renameSync(out + '/electron.exe', out + '/牛马宇宙.exe')
const { name, version } = require('../package.json')
writeFileSync(app + '/package.json', JSON.stringify({ name, version, main: 'desktop.cjs' }))
// Bundle the main process and sandbox preload separately. Follow imported
// shared rules and data automatically when the save format changes.
await build({
  entryPoints: { desktop: 'apps/desktop/src/main.cjs', preload: 'apps/desktop/src/preload.cjs' },
  bundle: true,
  platform: 'node',
  format: 'cjs',
  external: ['electron'],
  outdir: app,
  outExtension: { '.js': '.cjs' },
  legalComments: 'eof',
})
pruneWebChunks(app + '/web', new Set(readdirSync('build/web/modules')))
cpSync('build/web', app + '/web', { recursive: true })
// The embedded process reads the same terrain and WASM as the local renderer.
for (const file of ['embedded.cjs', 'simulation.cjs', 'data/collision'])
  cpSync('build/server/' + file, app + '/server/' + file, { recursive: true })
console.log(out + '/牛马宇宙.exe')
