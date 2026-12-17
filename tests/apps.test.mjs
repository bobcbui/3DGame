import test from 'node:test'
import assert from 'node:assert/strict'
import { build } from 'esbuild'
import manifest from '../package.json' with { type: 'json' }

const entries = {
  frontend: ['app/bootstrap.js', 'style.css'],
  backend: ['bootstrap/standalone.ts', 'bootstrap/embedded.ts', 'workers/simulation.ts'],
  desktop: ['main.cjs', 'preload.cjs'],
}

for (const [app, files] of Object.entries(entries)) {
  test(app + ' bundle respects application, engine and game boundaries', async () => {
    const {
      metafile: { inputs },
    } = await build({
      entryPoints: files.map((f) => 'apps/' + app + '/src/' + f),
      bundle: true,
      loader: { '.svg': 'dataurl' },
      write: false,
      metafile: true,
      outdir: 'build/test',
      external: [...Object.keys(manifest.dependencies), 'electron'],
      platform: app === 'frontend' ? 'browser' : 'node',
    })
    const paths = Object.keys(inputs)
    assert.ok(paths.some((p) => p.startsWith('apps/shared/src/')))
    if (app === 'backend') assert.ok(paths.includes('packages/engine/compute/bindings/spatial.js'))
    if (app === 'frontend')
      assert.equal(paths.filter((p) => /^games\/[^/]+\/manifest.ts$/.test(p)).length, 6)
    for (const [file, input] of Object.entries(inputs)) {
      const source = file.split('/')
      if (source[0] === 'apps') assert.ok([app, 'shared'].includes(source[1]), file)
      if (app !== 'frontend') {
        assert.doesNotMatch(
          file,
          /^(packages\/(character|ui|gameplay|engine\/(scene|renderer|environment|assets))|games\/[^/]+\/client\/)/
        )
      }
      if (app !== 'backend') assert.doesNotMatch(file, /^games\/([^/]+\/server\/|server\.ts)/)
      for (const dep of input.imports) {
        const message = file + ' imports ' + dep.path
        if (dep.external) {
          if (app === 'frontend') assert.doesNotMatch(dep.path, /^(electron|ws|node:)/, message)
          if (app !== 'frontend') assert.doesNotMatch(dep.path, /^(three|react)(\/|$)/, message)
          if (app === 'backend') assert.notEqual(dep.path, 'electron')
          if (file.startsWith('apps/shared/')) assert.fail(message)
          continue
        }
        if (file.startsWith('apps/shared/')) assert.match(dep.path, /^apps\/shared\//, message)
        if (file.startsWith('packages/engine/')) assert.match(dep.path, /^packages\/engine\//, message)
        if (['packages', 'games'].includes(source[0]))
          assert.doesNotMatch(dep.path, /^apps\/(?!shared\/)/, message)
        if (source[0] === 'games' && source.length >= 3 && dep.path.startsWith('games/')) {
          assert.equal(dep.path.split('/')[1], source[1], message)
          if (source[2] === 'shared') assert.equal(dep.path.split('/')[2], 'shared', message)
        }
      }
    }
  })
}
