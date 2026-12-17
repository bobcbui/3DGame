// Transfer whole morph banks in a single message. The worker shares compiled
// instructions, never the foreground terrain grid or its scratch buffer.
export function portraitQueue(module, portrait) {
  let worker,
    serial = 0,
    idle,
    unavailable = false
  const pending = new Map()
  function stop() {
    clearTimeout(idle)
    worker?.terminate()
    worker = undefined
    for (const task of pending.values()) {
      clearTimeout(task.timeout)
      task.reject(Error('Portrait worker stopped'))
    }
    pending.clear()
  }
  function fail() {
    unavailable = true
    stop()
  }
  function start() {
    worker = new Worker(new URL('./portrait.js', location.href), { type: 'module' })
    worker.onmessage = ({ data }) => {
      const task = pending.get(data.id)
      if (!task) return
      clearTimeout(task.timeout)
      pending.delete(data.id)
      if (data.error) task.reject(Error(data.error))
      else task.resolve(data.arrays)
      if (!pending.size) idle = setTimeout(stop, 30000)
    }
    worker.onerror = fail
    worker.onmessageerror = fail
    worker.postMessage({ module })
  }
  return async function transform(read, marks, appearance, brow) {
    if (!unavailable && typeof Worker !== 'undefined') {
      try {
        clearTimeout(idle)
        if (!worker) start()
        const id = ++serial,
          arrays = read()
        return await new Promise((resolve, reject) => {
          const timeout = setTimeout(fail, 10000)
          pending.set(id, { resolve, reject, timeout })
          worker.postMessage(
            { id, arrays, marks, appearance, brow },
            arrays.map((a) => a.buffer)
          )
        })
      } catch {
        fail()
      }
    }
    return read().map((points) => portrait(points, marks, appearance, brow))
  }
}
