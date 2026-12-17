import { MathUtils, Raycaster, Vector2, Vector3 } from 'three/webgpu'
import { stance } from './stance.js'
import { describe, label, resolve } from './bindings.mjs'

export function controls(w, targets, book) {
  const posture = stance(w.avatar)
  const settings = w.progress.controls ?? { keys: {}, sensitivity: 1 }
  const ray = new Raycaster()
  const mouse = new Vector2()
  let camera,
    gesture,
    cursor,
    lockedAt,
    alt = false
  w.cameraUpdates.push((cam) => {
    camera = cam
  })
  function options() {
    w.panel({
      title: '操作设置',
      controls: {
        ...settings,
        save(next) {
          const before = w.progress.controls
          w.progress.controls = next
          try {
            w.save()
          } catch (error) {
            w.progress.controls = before
            throw error
          }
          Object.assign(settings, next)
        },
      },
    })
  }
  function turn(dx, dy) {
    w.yaw -= dx * 0.0034 * settings.sensitivity
    w.pitch = MathUtils.clamp(
      w.pitch + dy * 0.0031 * settings.sensitivity,
      w.gather.active ? -1.42 : -0.58,
      w.gather.active ? 1.5 : 1.18
    )
  }
  function zoom(delta) {
    w.distance = MathUtils.clamp(w.distance + delta, 3, 10)
  }
  function stand() {
    if (!w.crouched) return true
    const { x, y, z } = w.player.position
    if (!w.physics.canStand(x, y, z)) {
      book.message('上方空间不足，无法站起')
      return false
    }
    w.crouched = false
    return true
  }
  function key(k) {
    if (/^(Key[WASD]|Arrow)/.test(k)) w.autoRun = false
    if (k === 'F11') {
      options()
      return true
    }
    if (k === 'PageUp' || k === 'PageDown') {
      zoom(k === 'PageUp' ? -0.5 : 0.5)
      return true
    }
    if (k === 'F7') {
      if (w.angling.active || w.transit.active || w.photos.active) return true
      w.first = !w.first
      w.switchView?.()
      return true
    }
    if (k === 'F10' && w.ride) {
      w.garage.startRace()
      return true
    }
    if (k === 'Digit8' || k === 'NumLock') {
      if (w.gather.active && k === 'Digit8') return false
      if (!w.ride && !w.transit.active && !w.placing && !w.angling.active && !w.photos.active)
        w.autoRun = !w.autoRun
      return true
    }
    if (k === 'KeyB') {
      if (w.crouched) stand()
      else if (!w.swim && !w.ride && !w.transit.active && !w.rider.mounted && !w.placing && w.grounded)
        w.crouched = true
      return true
    }
    if (w.crouched && ['ShiftLeft', 'ShiftRight', 'Space', 'KeyF', 'F6'].includes(k) && !stand())
      return true
    if (w.combat.preview) {
      if (['Tab', 'KeyF', 'KeyZ', 'KeyQ', 'Backquote', 'F1', 'F2', 'F3'].includes(k)) w.combat.cancel()
      else if (/^(Key[ERTXC]|Digit[1-5])$/.test(k)) return true
    }
    if (k === 'Escape' && !w.combat.preview && !w.photos.active && !w.placing) {
      if (w.combat.pending) {
        w.combat.cancel()
        return true
      }
      if (w.target) {
        targets.clear()
        return true
      }
    }
    if (k === 'Digit7' && !w.gather.active) {
      if (w.keys.has('ShiftLeft') || w.keys.has('ShiftRight')) w.press('KeyG')
      else if (w.party) {
        const f = w.party.marked()
        if (f) targets.select(f)
        else book.message('附近没有队友标记的猎物')
      }
      return true
    }
    return false
  }
  function continuous() {
    return (
      w.gather.active || w.photos.active || w.angling.active || w.transit.active || !!w.ride || w.placing
    )
  }
  function release() {
    const g = gesture
    gesture = null
    g?.canvas.classList.remove('orbit-drag')
    if (g?.canvas.hasPointerCapture(g.id)) g.canvas.releasePointerCapture(g.id)
    if (globalThis.document?.pointerLockElement) document.exitPointerLock()
  }
  function reset() {
    release()
    w.autoRun = false
    cursor = lockedAt = clicks = null
    alt = false
    w.keys.clear()
    w.combat.cancel()
  }
  function point(e) {
    return new Vector2(e.clientX, e.clientY)
  }
  function aimRay() {
    if (!camera || !cursor) return
    mouse.set((cursor.x / innerWidth) * 2 - 1, 1 - (cursor.y / innerHeight) * 2)
    ray.setFromCamera(mouse, camera)
    return ray.ray
  }
  function aimPoint() {
    if (w.target && (!cursor || (lockedAt && lockedAt.distanceToSquared(cursor) <= 4))) return
    const r = aimRay()
    if (!r) return
    const hit = w.physics.pick(r.origin, r.direction, 90)
    if (hit) return new Vector3().copy(hit.point)
    return r.at(60, new Vector3())
  }
  function pick(attack) {
    const r = aimRay()
    if (!r || !w.combat.available()) return
    const origin = w.player.position
    ray.far = w.physics.pick(r.origin, r.direction, 60)?.distance ?? 60
    let selected
    for (const f of w.enemies.concat(w.practice ?? [])) {
      if (!f.obj.visible || !f.health || f.shielded || origin.distanceToSquared(f.obj.position) > 44 ** 2)
        continue
      const hit = ray.intersectObject(f.obj, true).find((h) => h.object.isMesh && h.object.visible)
      if (hit && hit.distance < ray.far) {
        selected = f
        ray.far = hit.distance
      }
    }
    targets.select(selected)
    if (w.combat.store.current().equipped !== 2) {
      if (!selected) w.cast()
      else if (attack) targets.toggle()
    }
  }
  function down(e) {
    if (alt || !e.isPrimary) return
    if (w.combat.preview) {
      if (e.button === 2) w.combat.cancel()
      return
    }
    if (continuous()) {
      if (!document.pointerLockElement) e.currentTarget.requestPointerLock?.()?.catch(() => {})
      if (e.button === 0) {
        if (w.photos.active) w.photos.shutter()
        else if (w.gather.active) {
          w.gather.use(false)
          w.keys.add('Mouse')
        } else if (w.angling.active) {
          w.angling.state.press()
          w.keys.add('Mouse')
        }
      } else if (e.button === 2 && w.gather.active) w.gather.use(true)
      return
    }
    if (gesture || ![0, 2].includes(e.button)) return
    const canvas = e.currentTarget
    canvas.setPointerCapture(e.pointerId)
    gesture = {
      canvas,
      id: e.pointerId,
      button: e.button,
      press: point(e),
      delta: new Vector2(),
      drag: false,
    }
    // Lock at the press, before the drag threshold. The browser restores that
    // screen position on unlock. Pointer capture still works if lock is denied.
    if (e.pointerType === 'mouse') canvas.requestPointerLock?.()?.catch(() => {})
  }
  let clicks
  function up(e) {
    w.keys.delete('Mouse')
    const g = gesture
    if (!g || e.pointerId !== g.id) return
    release()
    if (g.drag || e.button !== g.button || g.press.distanceTo(point(e)) > 5 || alt) return
    cursor = g.press
    const double = clicks && e.timeStamp - clicks.at < 350 && clicks.point.distanceTo(cursor) < 5
    clicks = { point: cursor, at: e.timeStamp }
    pick(g.button === 2 || double)
  }
  function move(e, canvas) {
    if (alt) return
    const g = gesture
    if (!g) {
      if (continuous()) {
        cursor = null
        if (e.target === canvas && (document.pointerLockElement === canvas || e.buttons))
          turn(e.movementX, e.movementY)
      } else cursor = e.target === canvas || w.combat.preview ? point(e) : null
      return
    }
    if (!g.drag) {
      const delta = g.delta
      if (globalThis.document?.pointerLockElement === canvas) {
        delta.x += e.movementX
        delta.y += e.movementY
      } else delta.copy(point(e)).sub(g.press)
      if (delta.length() <= 5) return
      delta.setLength(delta.length() - 5)
      g.drag = true
      canvas.classList.add('orbit-drag')
      cursor = clicks = null
      turn(delta.x, delta.y)
    } else turn(e.movementX, e.movementY)
  }
  w.ticks.push(() => {
    if (globalThis.document?.pointerLockElement && !gesture && !continuous()) document.exitPointerLock()
    if (w.ride || w.swim || w.rider.mounted || w.transit.active) w.crouched = false
    if (w.ride || w.transit.active) w.autoRun = false
  })
  w.clean.push(() => {
    reset()
    posture.undo()
  })
  return {
    key,
    panelKey(page) {
      if (page.controls) return 'F11'
      if (page.supplies) return page.supplies.craft ? 'KeyU' : 'KeyI'
      if (page.loadout?.page === 'skills') return 'KeyH'
      if (page.loadout?.page === 'attributes') return 'KeyO'
      if (page.title === '游戏帮助') return 'Minus'
      if (page.activities) return 'KeyJ'
      if (page.estate) return 'F9'
      return w.menuKey
    },
    options,
    down,
    move,
    up,
    reset,
    zoom,
    aimPoint,
    posture,
    onLock() {
      if (document.pointerLockElement) {
        if (gesture) gesture.locked = true
        else if (!continuous()) document.exitPointerLock()
      } else if (gesture?.locked) release()
    },
    lock() {
      lockedAt = cursor?.clone()
    },
    get alt() {
      return alt
    },
    setAlt(value) {
      if (value) reset()
      alt = value
    },
    resolve: (code) => resolve(settings.keys, code),
    label: (code) => label(settings.keys[code] ?? code),
    get dragging() {
      return !!gesture
    },
    describe: (text) => describe(settings.keys, text),
    get bindings() {
      return settings.keys
    },
  }
}
