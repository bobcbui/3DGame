import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { Texture } from 'three/webgpu'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import zlib from 'node:zlib'
import { Box3, Vector3 } from 'three/webgpu'
import { motions, poseLibrary } from '@niumaverse/games/princess/client/motion.js'
import { dispose } from '@niumaverse/engine/assets/assets.js'

test('All 59 procedural rigs bind to the original GLBs and remain in scale during play', async () => {
  const { species } = JSON.parse(fs.readFileSync('content/tables/hunt.json'))
  const b = zlib.gunzipSync(fs.readFileSync('content/rigs/fauna.rig'))
  const off = 4 + b.readUInt32LE(0)
  const meta = JSON.parse(b.toString('utf8', 4, off))
  const get = poseLibrary({
    meta,
    read: ([start, len]) =>
      new Float32Array(b.buffer.slice(b.byteOffset + off + start, b.byteOffset + off + start + len)),
  })
  assert.equal(meta.length, 59)
  const loader = new GLTFLoader()
  loader.register(() => ({ name: 'HeadlessTexture', loadTexture: async () => new Texture() }))
  for (let i = 0; i < meta.length; i++) {
    const [name, file] = species[i]
    const src = fs.readFileSync('content/models/' + file + '.glb')
    const { scene } = await loader.parseAsync(
      src.buffer.slice(src.byteOffset, src.byteOffset + src.byteLength),
      ''
    )
    scene.animations = get(i)
    assert.equal(scene.animations.length, 3)
    for (const clip of scene.animations) {
      assert.ok(clip.validate() && clip.tracks.length, name + ' ' + clip.name)
      for (const track of clip.tracks) {
        const part = track.name.split('.')[0]
        if (part) assert.ok(scene.getObjectByName(part), name + ' ' + part)
      }
    }
    const size = () => new Box3().setFromObject(scene).getSize(new Vector3()).length()
    const original = size()
    const controller = motions(scene)
    for (const [move, hit, label] of [
      [false, false, 'Idle'],
      [true, false, 'Run'],
      [false, true, 'Punch'],
    ]) {
      for (let t = 0; t < 8; t++) {
        assert.equal(controller.step(0.12, move, hit, false), label)
        const ratio = size() / original
        assert.ok(ratio > 0.37 && ratio < 2.1, name + ' ' + ratio)
      }
    }
    controller.dispose()
    dispose(scene)
  }
})

test('Quaternius and KayKit clips drive independent clones of all animated species', async () => {
  const { species } = JSON.parse(fs.readFileSync('content/tables/hunt.json'))
  const loader = new GLTFLoader()
  loader.register(() => ({ name: 'HeadlessTexture', loadTexture: async () => new Texture() }))
  let total = 0
  for (const [, name] of species) {
    if (!/quaternius-|kaykit-/.test(name)) continue
    const b = fs.readFileSync('content/models/' + name + '.glb')
    const { scene, animations } = await loader.parseAsync(
      b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength),
      ''
    )
    scene.animations = animations
    const model = clone(scene)
    const controller = motions(model)
    function pose(object) {
      const values = []
      object.traverse((o) => {
        if (o.isBone) values.push(...o.position.toArray(), ...o.quaternion.toArray())
      })
      return values
    }
    const initial = pose(scene)
    assert.ok(initial.length, name)
    const idle = controller.step(0.2, false, false, false)
    assert.match(idle, /^(Idle|Flying_Idle|\w+_(Idle|Flying))$/i, name)
    if (name.includes('kaykit')) assert.equal(idle, 'Idle', name)
    const bones = pose(model)
    assert.ok(bones.every(Number.isFinite))
    assert.notDeepEqual(bones, initial, name)
    assert.deepEqual(pose(scene), initial, name)
    for (const args of [
      [true, false, false],
      [false, true, false],
      [false, true, true],
    ]) {
      assert.ok(controller.step(0.2, ...args), name)
      assert.ok(pose(model).every(Number.isFinite))
    }
    controller.dispose()
    dispose(model)
    total++
  }
  assert.equal(total, 25)
})
