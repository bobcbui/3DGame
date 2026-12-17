import { Worker } from 'node:worker_threads'
import { join } from 'node:path'
import { once } from 'node:events'
import { readFile } from 'node:fs/promises'
import type { Command, Result } from '@niumaverse/shared/network/session.ts'

export async function simulationPool(dir: string, resources: string, database: string, count: number) {
  if (!Number.isInteger(count) || count < 1 || count > 16) throw Error('Invalid simulation worker count')
  const module = await WebAssembly.compile(await readFile(join(resources, 'engine.wasm')))
  const workers: Worker[] = []
  const pending = new Map<number, { worker: Worker; resolve: (result: Result) => void }>()
  let serial = 0,
    closed = false
  async function close() {
    if (closed) return
    closed = true
    await Promise.all(
      workers.map(async (w) => {
        if (w.threadId === -1) return
        const stop = once(w, 'exit').catch(() => {})
        w.postMessage(null)
        const timeout = setTimeout(() => w.terminate(), 2000)
        await stop
        clearTimeout(timeout)
      })
    )
  }
  try {
    for (let i = 0; i < count; i++) {
      const worker = new Worker(join(dir, 'simulation.cjs'), {
        workerData: { dir, resources, database, module },
      })
      workers.push(worker)
      worker.on('message', ({ ticket, result }) => {
        const task = pending.get(ticket)
        if (task?.worker === worker) {
          pending.delete(ticket)
          task.resolve(result)
        }
      })
      worker.on('error', (error) => console.error('Simulation:', error))
      worker.on('exit', () => {
        for (const [ticket, task] of pending)
          if (task.worker === worker) {
            pending.delete(ticket)
            task.resolve({ ok: false, reason: 'stopped' })
          }
      })
      const ready = await new Promise<boolean>((resolve, reject) => {
        function exit() {
          reject(Error('Simulation worker stopped during startup'))
        }
        worker.once('exit', exit)
        worker.once('message', (msg) => {
          worker.off('exit', exit)
          resolve(msg.ready)
        })
      })
      if (!ready) throw Error('Simulation failed to start')
    }
  } catch (error) {
    await close()
    throw error
  }
  return {
    close,
    run(key: number, command: Command): Promise<Result> {
      const worker = workers[key % count]
      if (closed || worker.threadId === -1 || (pending.size >= 4096 && command.action !== 'leave'))
        return Promise.resolve({ ok: false, reason: 'busy' })
      const ticket = ++serial
      return new Promise((resolve) => {
        pending.set(ticket, { worker, resolve })
        worker.postMessage({ key, ticket, command })
      })
    },
  }
}
