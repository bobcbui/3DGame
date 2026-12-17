import { decodeMotion } from '@niumaverse/engine/animation/motion.js'
import * as T from 'three/webgpu'
import { archive } from '@niumaverse/engine/assets/assets.js'

export const actions = ['静立', '抬手', '转身', '迈步上坡', '行走', '奔跑', '跳跃', '走跑停']
export function fittingRoom(scene) {
  const deck = new T.Mesh(new T.BoxGeometry(1.42, 0.1, 1.6), new T.MeshBasicMaterial({ color: 0xc3ad99 }))
  deck.position.y = -0.064
  deck.rotation.x = -0.22
  deck.visible = false
  scene.add(deck)
  let actor,
    bank,
    source,
    track,
    revision = 0,
    clock = 0,
    angle = 0,
    zoom = 1,
    frame = 'full',
    notice = () => {}
  let selected = actions[0],
    paused = false,
    slow = false,
    rotate = false,
    comparing = false,
    shade = false
  let capture
  async function prepare() {
    const ticket = ++revision
    track = null
    if (!actor || selected === actions[0]) {
      notice('')
      return
    }
    notice('正在加载动作…')
    if (bank !== actor.bank) {
      bank = actor.bank
      source = archive('rigs/poses/' + bank + '.rig')
    }
    try {
      const data = await source
      if (ticket !== revision) return
      track = decodeMotion(data, actor, selected)
      notice('')
    } catch (e) {
      if (ticket !== revision) return
      bank = null
      notice('动作加载失败，请重新选择')
      console.warn(e)
    }
  }
  function bind(next) {
    actor = next
    prepare()
  }
  function set(options) {
    if (options.action !== undefined) {
      selected = options.action
      clock = 0
      paused = false
      rotate = false
      prepare()
    }
    if (options.angle !== undefined) {
      angle = options.angle
      rotate = false
    }
    if (options.frame) {
      frame = options.frame
      zoom = 1
    }
    if (options.wheel) zoom = T.MathUtils.clamp(zoom * Math.exp(options.wheel * 0.00085), 0.63, 1.45)
    if (options.drag) angle += options.drag * 0.01
    comparing = options.compare ?? comparing
    shade = options.shade ?? shade
    rotate = options.rotate ?? rotate
    slow = options.slow ?? slow
    paused = options.paused ?? paused
  }
  function reset() {
    set({ action: actions[0], frame: 'full', angle: 0, compare: false, shade: false, slow: false })
    deck.visible = false
    actor.group.position.y = 0
    actor.group.rotation.y = Math.PI
    actor.light.value.set(1, 1, 1)
    actor.pose(0, 0)
  }
  function update(dt, camera, w, h) {
    const step = paused || comparing ? 0 : slow ? dt * 0.5 : dt
    if (track || selected === actions[0]) clock += step
    if (rotate) angle += step * 0.35
    const turn = selected === '转身' ? T.MathUtils.smoothstep(clock % 4.3, 0, 3.2) * 2 * Math.PI : 0
    const group = actor.group
    group.rotation.y = Math.PI + angle + turn
    group.position.y = actor.fit(track, clock)
    if (shade) actor.light.value.set(0.53, 0.62, 0.74)
    else actor.light.value.set(1, 1, 1)
    deck.visible = selected === '迈步上坡' && !!track
    deck.rotation.order = 'YXZ'
    deck.rotation.y = group.rotation.y
    const y = actor.eyeY,
      peak = track?.peak ?? 0
    const focus =
      frame === 'face'
        ? y + group.position.y
        : frame === 'waist'
          ? y * 0.8 + group.position.y
          : y * 0.55 + peak * 0.5
    const range = frame === 'face' ? 0.63 : frame === 'waist' ? 1.26 : (y + 0.19 + peak) / 0.73
    camera.aspect = w / h
    camera.fov = 32
    camera.updateProjectionMatrix()
    camera.position.set(
      0,
      focus + 0.025,
      ((zoom * range) / (2 * Math.tan((Math.PI * 32) / 360))) * Math.max(1, 0.49 / camera.aspect)
    )
    camera.lookAt(0, focus, 0)
  }
  // Copy the just-rendered transparent viewport before the browser presents it.
  // This keeps exports independent of the DOM, OS scaling and the canvas back end.
  function snapshot() {
    if (capture) return Promise.reject(Error('正在保存立绘'))
    return new Promise((resolve, reject) => {
      capture = { resolve, reject }
    })
  }
  function present(canvas, w, h) {
    if (!capture) return
    const { resolve, reject } = capture
    capture = null
    try {
      const png = document.createElement('canvas')
      png.width = Math.round((canvas.width * w) / innerWidth)
      png.height = Math.round((canvas.height * h) / innerHeight)
      const ctx = png.getContext('2d')
      ctx.drawImage(
        canvas,
        0,
        canvas.height - png.height,
        png.width,
        png.height,
        0,
        0,
        png.width,
        png.height
      )
      png.toBlob((blob) => (blob?.size ? resolve(blob) : reject(Error('立绘编码失败'))), 'image/png')
    } catch (e) {
      reject(e)
    }
  }
  return {
    bind,
    set,
    reset,
    update,
    present,
    snapshot,
    subscribe(fn) {
      notice = fn
      return () => {
        notice = () => {}
      }
    },
  }
}
