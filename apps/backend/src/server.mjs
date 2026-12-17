import { createServer } from 'node:http'
import { createReadStream, statSync } from 'node:fs'
import { resolve, sep, extname } from 'node:path'
const mime = {
  '.js': 'text/javascript',
  '.css': 'text/css',
  '.html': 'text/html; charset=utf-8',
  '.wasm': 'application/wasm',
  '.glb': 'model/gltf-binary',
  '.webp': 'image/webp',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
}
export function httpService(dir, online = false) {
  return createServer((req, res) => {
    if (req.url === '/healthz') {
      res
        .writeHead(200, { 'Content-Type': 'application/json' })
        .end(JSON.stringify({ ok: true, online, compute: 'wasm' }))
      return
    }
    if (!dir || !['GET', 'HEAD'].includes(req.method)) return res.writeHead(404).end()
    try {
      const url = new URL(req.url, 'http://localhost')
      const file = resolve(
        dir,
        '.' + decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname)
      )
      if (!file.startsWith(dir + sep) || !statSync(file).isFile()) throw Error()
      res.setHeader('Content-Type', mime[extname(file)] || 'application/octet-stream')
      createReadStream(file).pipe(res)
    } catch {
      res.writeHead(404).end()
    }
  })
}
