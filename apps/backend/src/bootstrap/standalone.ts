import { resolve } from 'node:path'
import { homedir } from 'node:os'
import { httpService } from '../server.mjs'
import gateway from '../gateway.cjs'
import { createGameServer } from '../core/server.ts'

async function start() {
  const env = process.env
  const host = env.HOST || '127.0.0.1'
  const port = Number(env.PORT ?? 4173)
  const online = host !== '127.0.0.1' || !!env.PUBLIC_ORIGIN
  if (online && (!env.PUBLIC_ORIGIN || new URL(env.PUBLIC_ORIGIN).origin !== env.PUBLIC_ORIGIN))
    throw Error('Set PUBLIC_ORIGIN to the exact browser origin before exposing the server')
  const database = env.NIUMA_DB || resolve(homedir(), '.niumaverse', 'server.sqlite')
  const backend = await createGameServer({
    dir: __dirname,
    database,
    online,
    workers: Number(env.NIUMA_WORKERS || 1),
  })
  const root = env.WEB_ROOT || (process.argv.includes('--web') ? resolve(__dirname, '../web') : undefined)
  const http = httpService(root && resolve(root), online)
  const bridge = gateway.attachWeb(http, backend, env.PUBLIC_ORIGIN)
  let stopping = false
  async function stop() {
    if (stopping) return
    stopping = true
    http.close()
    for (const client of bridge.clients) client.terminate()
    bridge.close()
    await backend.close()
  }
  process.once('SIGINT', stop)
  process.once('SIGTERM', stop)
  http.once('error', (err) => {
    console.error(err)
    process.exitCode = 1
    void stop()
  })
  http.listen(port, host, () => {
    const address = http.address()
    if (address && typeof address === 'object') console.log('http://' + host + ':' + address.port)
  })
}
start().catch((e) => {
  console.error(e)
  process.exit(1)
})
