import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three/webgpu'
import { sunCycle } from '@niumaverse/games/princess/client/sky.js'
import { travel } from '@niumaverse/games/princess/client/travel.js'

test('outdoor lamp budget, dawn and night lighting, room changes and unloaded lamps', (t) => {
  let hour = 12,
    label
  const prev = globalThis.document
  globalThis.document = {
    createElement: () => ({
      remove() {
        label = null
      },
    }),
    getElementById: () => ({
      after(el) {
        label = el
      },
    }),
  }
  t.after(() => {
    globalThis.document = prev
  })
  const w = {
    clock: { hours: () => hour },
    ticks: [],
    clean: [],
    ambient: new T.HemisphereLight(),
    sun: new T.DirectionalLight(),
    scene: new T.Scene(),
    player: new T.Group(),
  }
  w.scene.fog = new T.Fog(0xffffff, 95, 385)
  const cycle = sunCycle(w)
  const glass = new T.MeshStandardMaterial()
  glass.name = 'Honey lantern glass'
  const lamps = Array.from({ length: 10 }, (_, i) => {
    const mesh = new T.Mesh(new T.BoxGeometry(), glass)
    mesh.position.x = i
    cycle.bindGlass(mesh)
    cycle.mountLamp(mesh)
    return mesh
  })
  const lights = () => w.scene.children.filter((o) => o.isPointLight && o.intensity > 0)
  cycle.refresh()
  assert.equal(glass.emissiveIntensity, 0)
  assert.equal(lights().length, 0)
  assert.equal(w.sun.intensity, 2.1)
  hour = 6
  cycle.refresh()
  assert.match(label.textContent, /清晨/)
  assert.ok(glass.emissiveIntensity > 0 && glass.emissiveIntensity < 1.55)
  hour = 0
  cycle.refresh()
  assert.equal(w.sun.intensity, 0)
  assert.equal(glass.emissiveIntensity, 1.55)
  assert.equal(lights().length, 6)
  assert.ok(cycle.water.value.r < cycle.water.value.b)
  const fog = w.scene.fog.color.clone()
  w.vault = true
  w.sun.intensity = 0.36
  hour = 12
  cycle.refresh()
  assert.equal(w.sun.intensity, 0.36)
  assert.equal(lights().length, 0)
  assert.ok(w.scene.fog.color.equals(fog))
  w.vault = false
  hour = 22
  for (const lamp of lamps.slice(0, 9)) cycle.unmountLamp(lamp)
  cycle.refresh()
  assert.equal(lights().length, 1)
  assert.equal(lights()[0].position.x, 9)
  w.clean[0]()
  assert.equal(label, null)
})

test('castle displays reframe on V, retaining manual camera movement', () => {
  const w = {
    atlas: { origin: [0, 0], points: [], villages: [] },
    markers: [],
    avatar: { eyeY: 1.56 },
    player: new T.Group(),
    physics: { ground: () => 16, canStand: () => true },
    floor: 0,
    stream() {},
    elevation: () => 16,
    spawn(x, z, h) {
      this.player.position.set(x, h, z)
    },
    near: () => true,
  }
  const map = travel(w)
  const mark = { x: 0, z: 0, offset: -1, focusY: 0.86, yaw: 1, pitch: 0.31 }
  assert.ok(map.jump(mark))
  w.first = true
  w.switchView()
  assert.ok(Math.abs(w.yaw) === Math.PI)
  assert.ok(Math.abs(w.pitch - Math.atan(0.7)) < 1e-6)
  w.first = false
  w.switchView()
  assert.equal(w.yaw, mark.yaw)
  w.yaw += 0.2
  w.first = true
  w.switchView()
  assert.equal(w.yaw, 1.2)
  assert.equal(w.switchView, undefined)
  assert.ok(map.jump(mark))
  assert.ok(Math.abs(w.yaw) === Math.PI)
})
