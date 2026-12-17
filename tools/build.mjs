import { copyContent, pruneWebChunks } from './content.mjs'
import { basename } from 'node:path'
import { build } from 'esbuild'
import { cpSync, readFileSync, mkdirSync, writeFileSync } from 'node:fs'

const web = 'build/web'
mkdirSync(web + '/data', { recursive: true })
cpSync('apps/frontend/src/index.html', web + '/index.html')
cpSync('build/wasm/engine.wasm', web + '/engine.wasm')
copyContent('content', web + '/data')
const bundle = await build({
  metafile: true,
  entryPoints: {
    portrait: 'packages/engine/compute/workers/portrait.js',
    app: 'apps/frontend/src/app/bootstrap.js',
    style: 'apps/frontend/src/style.css',
  },
  outdir: web,
  loader: { '.svg': 'dataurl' },
  splitting: true,
  chunkNames: 'modules/[name]-[hash]',
  jsx: 'automatic',
  define: { 'process.env.NODE_ENV': '"production"' },
  bundle: true,
  format: 'esm',
  target: 'es2022',
  minify: true,
  legalComments: 'eof',
  logLevel: 'info',
})
pruneWebChunks(web, new Set(Object.keys(bundle.metafile.outputs).map((file) => basename(file))))
writeFileSync(
  web + '/version.json',
  JSON.stringify({ version: JSON.parse(readFileSync('package.json')).version })
)
