import { settings as princessSettings } from '@niumaverse/games/princess/shared/settings.ts'
import test from 'node:test'
import assert from 'node:assert/strict'
import { Group, PerspectiveCamera, Vector3 } from 'three/webgpu'
import { photography, subject } from '@niumaverse/games/princess/client/wildlife/camera.js'
import { crop, legacyPhotos, validPrint } from '@niumaverse/games/princess/shared/wildlife/album.mjs'
import { habitats, observe, poseAnimal } from '@niumaverse/games/princess/client/wildlife/habitats.js'
import { migrate } from '@niumaverse/frontend/features/profile/progress.js'
import { simulation } from '@niumaverse/engine/physics/physics.js'
import { compute } from '@niumaverse/engine/compute/index.js'
import { readFileSync } from 'node:fs'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'

const camera = () => new PerspectiveCamera(43, 16 / 9, 0.045, 650)
const air = { clear: () => true }
function animal(key, x, z) {
  const obj = new Group()
  obj.position.set(x, -0.55, z)
  const mount = new Group()
  obj.add(mount)
  return { obj, mount, observation: key, home: obj.position.clone(), max: 55, health: 55, ready: true }
}
test('the shutter rejects occlusion, off-frame, inactive, nearby and distant subjects', async (t) => {
  const grid = await compute(new Response(readFileSync('build/wasm/engine.wasm')))
  const physics = await simulation(grid, princessSettings.physics)
  t.after(() => physics.destroy())
  const lens = camera()
  const deer = animal('drink', 0, -10)
  const blocked = animal('', 0, -6)
  assert.equal(subject(lens, [deer], physics), 'drink')
  assert.equal(subject(lens, [deer, blocked], physics), '')
  for (const z of [-4, -44, 7]) assert.equal(subject(lens, [animal('drink', 0, z)], physics), '')
  assert.equal(subject(lens, [animal('drink', 6, -10)], physics), '')
  assert.equal(subject(lens, [animal('', 0, -9)], physics), '')
  physics.prop(0, 0, -5, 1, 3, 0.2)
  assert.equal(subject(lens, [deer], physics), '')
})
test('a wolf pair must be visible together and closer to centre than alternative subjects', () => {
  const lens = camera()
  const a = animal('greet', -1.4, -10),
    b = animal('greet', 1.4, -10)
  assert.equal(subject(lens, [a], air), '')
  assert.equal(subject(lens, [a, b, animal('bask', 3, -10)], air), 'greet')
  b.health = 0
  assert.equal(subject(lens, [a, b], air), '')
  assert.deepEqual(crop(1920, 1080), [0, 0, 1920, 1080])
  assert.deepEqual(crop(720, 1280), [0, 437, 720, 405])
  assert.deepEqual(crop(2560, 1080), [320, 0, 1920, 1080])
  lens.aspect = 3
  lens.updateProjectionMatrix()
  assert.equal(subject(lens, [animal('bask', 6, -10)], air), '')
})
test('drink and bask use the real model joints and the stag coat morph, then relax on disturbance', async () => {
  for (const [i, key, file] of [
    [0, 'drink', 'outing_stag'],
    [1, 'bask', 'serpent'],
  ]) {
    const src = readFileSync('content/models/fauna/' + file + '.glb')
    const rig = (
      await new GLTFLoader().parseAsync(
        src.buffer.slice(src.byteOffset, src.byteOffset + src.byteLength),
        ''
      )
    ).scene
    const f = animal('', 23, -609)
    f.mount.add(rig)
    f.habitat = key
    for (let n = 0; n < 48; n++) {
      assert.ok(observe(f, 1 / 60, 10))
      poseAnimal(f, 1 / 60)
    }
    const joint = rig.getObjectByName(i ? 'Neck' : 'Head')
    assert.equal(f.observation, key)
    assert.ok(joint.rotation.x > (i ? 0.8 : 1.2))
    if (!i) assert.ok(rig.getObjectByName('Flanks').morphTargetInfluences[0] > 0.85)
    for (let n = 0; n < 75; n++) {
      assert.equal(observe(f, 1 / 60, 3), false)
      poseAnimal(f, 1 / 60)
    }
    assert.ok(joint.rotation.x < 0.01)
    assert.ok(Math.abs(f.mount.position.y) < 0.01)
    assert.equal(f.observation, '')
  }
})
test('wolves approach each other, part after 12 seconds and cannot greet an injured partner', () => {
  const a = animal('', -4, -10),
    b = animal('', 4, -10)
  habitats([a, {}, {}, b], 1)
  const move = (f, v) => f.obj.position.add(v)
  const tick = () => [a, b].forEach((f) => observe(f, 0.05, 11, move, new Vector3()))
  for (let i = 0; i < 90; i++) tick()
  assert.equal(a.observation, 'greet')
  assert.equal(b.observation, 'greet')
  b.health--
  tick()
  assert.equal(a.observation, '')
  b.health++
  for (let i = 0; i < 210; i++) tick()
  assert.equal(a.observation, '')
  assert.ok(a.obj.position.distanceTo(b.obj.position) > 7)
})
test('camera rechecks the subject after rendering and rolls back a failed save without losing the framed photo', () => {
  const deer = animal('drink', 0, -10),
    lens = camera()
  const w = {
    scene: new Group(),
    player: new Group(),
    avatar: { playerName: '林' },
    progress: {},
    near: () => false,
    first: false,
    combat: { reset() {} },
    keys: new Set(),
    enemies: [deer],
    physics: air,
    clean: [],
    cameraUpdates: [],
    rider: {},
    gather: {},
    angling: {},
    elevation: () => 0,
    elapsed: 0,
    save() {},
  }
  const photo = photography(w, { message() {} }, {}, {}, new Group(), (canvas) => canvas)
  const render = (canvas) => {
    w.cameraUpdates[0](lens)
    photo.present(canvas)
  }
  photo.action('F4')
  assert.ok(w.first)
  render()
  photo.shutter()
  deer.observation = ''
  render('missed')
  assert.equal(w.progress.photos, undefined)
  deer.observation = 'drink'
  render()
  photo.shutter()
  render('first')
  w.progress.photos.frame = w.progress.photos.album.drink
  photo.shutter()
  render('second')
  assert.equal(w.progress.photos.album.drink.jpeg, 'second')
  assert.equal(w.progress.photos.frame.jpeg, 'first')
  w.save = () => {
    throw Error('quota')
  }
  photo.shutter()
  render('third')
  assert.equal(w.progress.photos.album.drink.jpeg, 'second')
  assert.match(photo.prompt(), /保存失败/)
  photo.action('F4')
  assert.equal(w.first, false)
})
test('rejects invalid legacy images and preserves new photos when supplementing old journals', () => {
  for (const value of [undefined, 12, 'data:image/png;base64,123', '/9j/' + 'a'.repeat(190000), '/9j/AAAA'])
    assert.ok(!validPrint(value))
  assert.equal(legacyPhotos({ study_photo: { subject: 'bask', jpeg: '/9j/' } }), undefined)
  const profile = {
    imported: ['space'],
    games: { princess: { photos: { album: { drink: 2 }, frame: 2 } } },
  }
  const row = { kind: 'space', state: {}, bag: {}, photos: { album: { drink: 1, bask: 3 }, frame: 1 } }
  migrate(profile, [row])
  assert.deepEqual(profile.games.princess.photos, { album: { drink: 2, bask: 3 }, frame: 2 })
  delete profile.games.princess.photos.album.bask
  migrate(profile, [row])
  assert.equal(profile.games.princess.photos.album.bask, undefined)
})
