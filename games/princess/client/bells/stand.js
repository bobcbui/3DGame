import { samples } from '@niumaverse/engine/audio/samples.js'
import * as T from 'three/webgpu'
import { notes } from './trial.mjs'

export const site = [-38.1, 29]
const tints = [0xf5bf74, 0x77dccc, 0xc4a4ef]
const frequencies = [523.25, 659.25, 783.99]

// Reproduce the original half-second, three-partial bronze bell sample.
export function tone(hz) {
  const samples = new Float32Array(8000)
  for (let i = 0; i < samples.length; i++) {
    const t = i / 16000,
      phase = Math.PI * 2 * hz * t
    samples[i] =
      ((Math.sin(phase) + 0.36 * Math.sin(phase * 2.41) + 0.12 * Math.sin(phase * 4.12)) *
        Math.exp(-t * 8.5) *
        Math.min(1, t * 150) *
        10000) /
      32768
  }
  return samples
}
function chimes(w) {
  return samples(w.clean, (index) => tone(frequencies[index]), 16000, 46)
}
export function stand(w, plates, [arch, rail, bronze]) {
  const [x, z] = site,
    y = w.elevation(x, z)
  const frame = arch.clone()
  const scale = 0.65
  frame.position.set(x, y, z)
  frame.scale.setScalar(scale)
  frame.add(rail.clone())
  w.scene.add(frame)
  for (const side of [-1, 1]) {
    const box = [x + side * 3.65 * scale, y + 1.12, z, 0.32, 2.24, 0.38, 0]
    w.physics.prop(...box)
    w.buildings.push(box)
  }
  const play = chimes(w)
  const rings = [],
    hinges = [],
    since = [-1, -1, -1]
  const rim = new T.TorusGeometry(0.58, 0.04, 8, 32)
  const bells = notes.map((note, i) => {
    const hinge = new T.Group(),
      bell = bronze.clone()
    hinge.position.set((i - 1) * 1.16, 2.33, 0)
    bell.position.y = -0.91
    hinge.add(bell)
    frame.add(hinge)
    hinges.push(hinge)
    const ring = new T.Mesh(rim, new T.MeshBasicMaterial({ color: tints[i] }))
    ring.position.z = 0.12
    ring.visible = false
    plates[i].disc.add(ring)
    rings.push(ring)
    // Aim queries operate in world coordinates. Leave the sight point fixed
    // while the actual bronze mesh swings on its hinge.
    const obj = new T.Group()
    obj.position.set(x + hinge.position.x * scale, y + 1.86 * scale - 0.56, z)
    return { obj, health: 1, size: 1, practice: true, bell: true, index: i, name: note + '钟' }
  })
  function ring(i) {
    since[i] = w.elapsed
    play(i, bells[i].obj.position.distanceTo(w.player.position))
  }
  function update(t, next) {
    frame.visible = !w.vault && w.near(x, z, 140)
    hinges.forEach((hinge, i) => {
      const elapsed = t - since[i]
      const swing = elapsed < 0.09 ? elapsed / 0.09 : Math.max(0, 1 - (elapsed - 0.09) / 0.32)
      hinge.rotation.x = 0.26 * swing
      rings[i].visible = i === next
    })
  }
  return { bells, ring, update }
}
