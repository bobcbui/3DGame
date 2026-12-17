import { cpSync, existsSync, lstatSync, readdirSync, unlinkSync } from 'node:fs'
import { basename, join } from 'node:path'

// Rules are imported by the bundles. Design references, raw exports and
// local Studio files must never become public HTTP resources.
const runtimeTypes = [
  'covers',
  'icons',
  'licenses',
  'maps',
  'models',
  'rigs',
  'scenes',
  'tables',
  'terrain',
  'textures',
]

// Only remove obsolete esbuild chunks. Hand-authored files and other outputs stay intact.
export function pruneWebChunks(web, keep) {
  const dir = join(web, 'modules')
  if (!existsSync(dir)) return
  for (const file of readdirSync(dir)) {
    if (/^[a-zA-Z0-9_]+-[A-Z0-9]{8}\.js$/.test(file) && !keep.has(file)) unlinkSync(join(dir, file))
  }
}

export function copyContent(source, destination) {
  for (const type of runtimeTypes) {
    cpSync(join(source, type), join(destination, type), {
      recursive: true,
      filter: (file) =>
        basename(file) !== 'source' && !/\.vrm$/i.test(file) && !lstatSync(file).isSymbolicLink(),
    })
  }
}
