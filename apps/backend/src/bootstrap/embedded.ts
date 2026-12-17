import { resolve } from 'node:path'
import { createGameServer } from '../core/server.ts'

type ParentPort = {
  postMessage: (data: unknown) => void
  on: (event: 'message', listener: (event: { data: any }) => void) => void
}
const port = (process as NodeJS.Process & { parentPort: ParentPort }).parentPort
async function run() {
  const server = await createGameServer({
    dir: __dirname,
    resources: resolve(__dirname, '../web'),
    database: process.argv[2],
  })
  let session: ReturnType<typeof server.connect> | undefined
  port.on('message', ({ data }) => {
    if (data.type === 'close') {
      session?.close()
      session = undefined
    } else if (data.type === 'stop') {
      server.close().then(() => process.exit(0))
    } else if (data.type === 'packet') {
      const generation = data.generation
      session ??= server.connect((msg) => port.postMessage({ type: 'packet', generation, msg }))
      session.write(data.msg)
    }
  })
  port.postMessage({ type: 'ready' })
}
run().catch((e) => {
  console.error(e)
  process.exit(1)
})
