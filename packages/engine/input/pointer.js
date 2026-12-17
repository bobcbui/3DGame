import * as T from 'three/webgpu'
export function bindPointer(canvas, state, stage, hint, pause) {
  let drag = false
  addEventListener('keyup', (e) => {
    const { world, paused } = state()
    if (e.code.startsWith('Alt')) world?.controls?.setAlt(false)
    const code = world?.controls ? world.controls.resolve(e.code) : e.code
    world?.keys.delete(code)
    if (!paused) world?.combat?.release(code)
  })
  function clearInput() {
    const { world } = state()
    world?.controls?.reset()
    world?.combat?.cancel()
    world?.keys.clear()
    drag = false
  }
  addEventListener('blur', clearInput)
  canvas.addEventListener('contextmenu', (e) => {
    if (state().world) e.preventDefault()
  })
  canvas.addEventListener('pointerdown', (e) => {
    const { world, paused, busy } = state()
    if (paused || busy) return
    if (world?.controls) return world.controls.down(e)
    drag = true
    if (!world) return
    if (document.pointerLockElement !== canvas) canvas.requestPointerLock()?.catch(() => {})
    if (e.button === 0) {
      world.cast()
      world.keys.add('Mouse')
    }
  })
  document.addEventListener('pointerlockchange', () => {
    const { world, paused, busy } = state()
    if (world?.controls) return world.controls.onLock()
    hint.hidden = !!document.pointerLockElement
    if (!document.pointerLockElement) {
      world?.keys.clear()
      drag = false
      if (world?.releasing) world.releasing = false
      else if (world && !paused && !busy) pause()
    }
  })
  addEventListener('pointercancel', () => state().world?.controls?.reset())
  addEventListener('pointerup', (e) => {
    const { world } = state()
    if (world?.controls) return world.controls.up(e)
    drag = false
    world?.keys.delete('Mouse')
  })
  addEventListener('mousemove', (e) => {
    const { world, paused, busy } = state()
    if (world?.controls) {
      if (!busy && !paused) world.controls.move(e, canvas)
      return
    }
    if (busy || paused || (!drag && !document.pointerLockElement)) return
    if (!world) {
      stage.set({ drag: e.movementX })
      return
    }
    world.yaw -= e.movementX * 0.003
    world.pitch = T.MathUtils.clamp(
      world.pitch + e.movementY * 0.003,
      world.gather?.active ? -1.42 : -0.22,
      world.gather?.active ? 1.5 : 0.98
    )
  })
  canvas.addEventListener('wheel', (e) => {
    const { world, paused } = state()
    if (!paused && world?.gather?.active) {
      e.preventDefault()
      world.gather.select(world.gather.slot + Math.sign(e.deltaY))
      return
    }
    if (world?.controls) {
      if (!paused) world.controls.zoom(Math.sign(e.deltaY) * 0.42)
      return
    }
    if (world) world.distance = T.MathUtils.clamp(world.distance + e.deltaY * 0.004, 2, 9)
    else if (document.querySelector('.fitting')) stage.set({ wheel: e.deltaY })
  })
  return {
    clearInput,
    reset() {
      drag = false
    },
  }
}
