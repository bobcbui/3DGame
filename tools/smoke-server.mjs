import { spawn } from 'node:child_process'
import { resolve } from 'node:path'

// Keep QA traffic and saves separate from a developer's configured game service.
export async function startTestServer(port, online = false) {
  const url = 'http://127.0.0.1:' + port
  const env = {
    ...process.env,
    HOST: '127.0.0.1',
    PORT: String(port),
    PUBLIC_ORIGIN: online ? url : '',
    NIUMA_SERVER: online ? url : '',
    NIUMA_LOOPBACK: '1',
    NIUMA_DB: ':memory:',
    WEB_ROOT: resolve('build/web'),
  }
  const child = spawn(process.execPath, ['build/server/server.cjs'], { env, windowsHide: true })
  child.stderr.pipe(process.stderr)
  try {
    await new Promise((ready, reject) => {
      const timer = setTimeout(() => fail(Error('Server start timeout')), 20000)
      function fail(error) {
        clearTimeout(timer)
        reject(error)
      }
      function exited(code) {
        fail(Error('Server exited with ' + code))
      }
      child.once('error', fail)
      child.once('exit', exited)
      child.stdout.once('data', () => {
        clearTimeout(timer)
        child.off('exit', exited)
        ready()
      })
    })
  } catch (error) {
    child.kill()
    throw error
  }
  return { url, env, stop: () => child.kill() }
}
