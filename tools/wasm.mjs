import { existsSync, mkdirSync, readdirSync } from 'node:fs'
import { spawnSync } from 'node:child_process'
import { join } from 'node:path'

const local =
  process.platform === 'win32' && existsSync('C:/Code')
    ? readdirSync('C:/Code')
        .filter((n) => /^zig-.*windows/.test(n))
        .sort()
        .reverse()
        .map((n) => join('C:/Code', n, 'zig.exe'))
        .find(existsSync)
    : null
const zig = process.env.ZIG || local || 'zig'
mkdirSync('build/wasm', { recursive: true })
const result = spawnSync(
  zig,
  [
    'build-exe',
    'packages/engine/compute/zig/spatial.zig',
    '-target',
    'wasm32-freestanding',
    '-O',
    'ReleaseFast',
    '-fstrip',
    '-fno-entry',
    '-rdynamic',
    '--export-memory',
    '-femit-bin=build/wasm/engine.wasm',
  ],
  { stdio: 'inherit' }
)
if (result.error) throw result.error
process.exitCode = result.status
