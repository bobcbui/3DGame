// Limit catch-up work so a slow room cannot monopolise a worker.
export function fixedStep(hz: number, step: (dt: number) => void) {
  let last = performance.now(),
    accumulated = 0
  const interval = 1000 / hz
  return setInterval(() => {
    const now = performance.now()
    accumulated = Math.min(interval * 4, accumulated + now - last)
    last = now
    while (accumulated >= interval) {
      step(1 / hz)
      accumulated -= interval
    }
  }, interval)
}
