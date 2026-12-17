import { test } from 'node:test'
import assert from 'node:assert/strict'
import { Group, PerspectiveCamera, Mesh, BoxGeometry } from 'three/webgpu'
import { actions, bind, describe, direction, resolve } from '@niumaverse/games/princess/client/bindings.mjs'
import { controls } from '@niumaverse/games/princess/client/controls.js'
import { provisions } from '@niumaverse/games/princess/client/provisions.js'
import { targeting } from '@niumaverse/games/princess/client/target.js'

test('remaps cannot consume a skill or two actions, and the HUD follows the new keys', () => {
  const keys = bind(bind({}, 'KeyW', 'BracketRight'), 'KeyM', 'KeyW')
  assert.equal(actions.length, 9)
  assert.equal(resolve(keys, 'KeyM'), '')
  assert.equal(resolve(keys, 'KeyW'), 'KeyM')
  assert.equal(resolve(keys, 'BracketRight'), 'KeyW')
  assert.equal(describe(keys, 'WASD 移动 · M 地图 · F11 设置'), ']ASD 移动 · W 地图 · F11 设置')
  assert.throws(() => bind(keys, 'KeyG', 'KeyW'))
  assert.throws(() => bind(keys, 'KeyG', 'KeyR'))
  assert.deepEqual(direction(new Set(['ArrowRight']), true), [1, -1])
  assert.deepEqual(direction(new Set(['KeyS', 'ArrowLeft'])), [-1, 1])
})

test('the two consumable slots swap, preserve empty assignments and restore stamina without wasting food', () => {
  const w = {
    bag: { 野果蛋派: 1, 麦香面包: 1 },
    combat: { endurance: 70 },
    health: 100,
    progress: {},
    save() {},
  }
  const bar = provisions(
    w,
    (_, items) => {
      for (const k in items) w.bag[k] += items[k]
    },
    () => {}
  )
  assert.deepEqual(bar.quickSlots(), ['野果蛋派', '麦香面包'])
  bar.assign(1, '野果蛋派')
  bar.quick(1)
  assert.equal(w.combat.endurance, 100)
  assert.equal(w.bag.野果蛋派, 0)
  bar.quick(0)
  assert.equal(w.bag.麦香面包, 1)
  w.save = () => {
    throw Error('disk')
  }
  assert.equal(bar.assign(0, '野果'), false)
  assert.deepEqual(bar.quickSlots(), ['麦香面包', '野果蛋派'])
})

test('scene clicks, occlusion, drag threshold, target cycling and Escape use different paths', (t) => {
  const old = { innerWidth: globalThis.innerWidth, innerHeight: globalThis.innerHeight }
  Object.assign(globalThis, { innerWidth: 800, innerHeight: 600 })
  t.after(() => Object.assign(globalThis, old))
  const targets = [0, 1].map((x) => {
    const obj = new Mesh(new BoxGeometry(1, 1, 1))
    obj.position.set(x, 1, -4)
    obj.updateMatrixWorld()
    return { obj, health: 1 }
  })
  let blocked = false,
    shots = 0
  const w = {
    avatar: { group: new Group() },
    player: new Group(),
    progress: {},
    ticks: [],
    clean: [],
    cameraUpdates: [],
    keys: new Set(),
    enemies: targets,
    yaw: 0,
    pitch: 0,
    elapsed: 0,
    physics: {
      pick: () => (blocked ? { distance: 2 } : null),
      clear: () => !blocked,
      canStand: () => !blocked,
    },
    combat: { available: () => true, cancel() {}, store: { current: () => ({ equipped: 0 }) } },
    cast() {
      shots++
    },
    rider: {},
    photos: {},
    angling: {},
    gather: {},
    transit: {},
  }
  const select = targeting(w)
  const c = (w.controls = controls(w, select, { message() {} }))
  const cam = new PerspectiveCamera(60, 4 / 3, 0.01, 100)
  cam.position.set(0, 1, 3)
  cam.updateMatrixWorld()
  w.cameraUpdates[0](cam)
  const classes = new Set()
  const canvas = {
    classList: { add: (name) => classes.add(name), remove: (name) => classes.delete(name) },
    setPointerCapture() {},
    hasPointerCapture() {
      return false
    },
  }
  const e = {
    button: 0,
    isPrimary: true,
    timeStamp: 0,
    pointerId: 1,
    clientX: 400,
    clientY: 300,
    currentTarget: canvas,
  }
  c.down(e)
  c.up(e)
  assert.equal(w.target, targets[0])
  assert.equal(shots, 0)
  e.timeStamp = 150
  c.down(e)
  c.up(e)
  assert.equal(shots, 1)
  assert.equal(select.automatic, true)
  select.cycle()
  assert.equal(w.target, targets[1])
  w.keys.add('ShiftLeft')
  select.cycle()
  assert.equal(w.target, targets[0])
  assert.ok(c.key('Escape'))
  assert.equal(w.target, null)
  assert.equal(c.key('Escape'), false)
  c.down(e)
  c.move({ ...e, clientX: 404 }, canvas)
  assert.equal(w.yaw, 0)
  c.move({ ...e, clientX: 457 }, canvas)
  assert.ok(classes.has('orbit-drag'))
  c.up({ ...e, clientX: 457 })
  assert.ok(!classes.has('orbit-drag'))
  assert.ok(w.yaw < 0)
  assert.equal(shots, 1)
  blocked = true
  c.down(e)
  c.up(e)
  assert.equal(w.target, null)
  w.grounded = true
  c.key('KeyB')
  assert.ok(w.crouched)
  assert.ok(c.key('Space'))
  assert.ok(w.crouched)
  blocked = false
  c.key('ShiftLeft')
  assert.equal(w.crouched, false)
  c.key('NumLock')
  assert.ok(w.autoRun)
  c.key('ArrowLeft')
  assert.equal(w.autoRun, false)

  // Under pointer lock, absolute coordinates stay fixed even while the mouse moves.
  const original = globalThis.document
  t.after(() => {
    globalThis.document = original
  })
  globalThis.document = {
    pointerLockElement: null,
    exitPointerLock() {
      this.pointerLockElement = null
    },
  }
  canvas.requestPointerLock = () => {
    document.pointerLockElement = canvas
  }
  const shotsBeforeDrag = shots
  for (const button of [0, 2]) {
    const press = { ...e, button, pointerType: 'mouse' }
    const yaw = w.yaw
    c.down(press)
    c.onLock()
    assert.equal(document.pointerLockElement, canvas)
    c.move({ ...press, movementX: 4, movementY: 0 }, canvas)
    assert.equal(w.yaw, yaw)
    c.move({ ...press, movementX: 4, movementY: 0 }, canvas)
    assert.ok(w.yaw < yaw)
    assert.ok(classes.has('orbit-drag'))
    c.up(press)
    assert.equal(document.pointerLockElement, null)
    assert.equal(c.dragging, false)
    assert.equal(classes.size, 0)
  }
  assert.equal(shots, shotsBeforeDrag)
})
