const fs = require('node:fs/promises')
const path = require('node:path')
async function readProgress(folder) {
  const { files, decodeLegacy, marker } = await import('@niumaverse/games/princess/shared/legacy.mjs')
  const rows = []
  let complete = true
  for (const name of files) {
    try {
      const file = path.join(folder, name)
      if ((await fs.stat(file)).size > 16 * 1024 * 1024) {
        complete = false
        continue
      }
      const row = decodeLegacy(name, JSON.parse(await fs.readFile(file, 'utf8')))
      if (row) rows.push(row)
      else complete = false
    } catch (error) {
      if (error.code !== 'ENOENT') complete = false
    }
  }
  try {
    const list = await fs.readdir(path.join(folder, 'character.cosmetics'))
    rows.push(...list.map(marker).filter(Boolean))
  } catch (error) {
    if (error.code !== 'ENOENT') complete = false
  }
  return { rows, complete }
}
module.exports = { readProgress }
