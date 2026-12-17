import { Matrix4, Vector3 } from 'three/webgpu'
import { bendLeg } from '@niumaverse/character/leg.js'

// Studio stores absolute bone transforms. Bend the two leg segments against
// the sampled ankle positions so the walking clip still plants each foot.
export function stance(actor) {
  const bones = actor.group.children.filter((b) => b.isBone)
  const bone = (name) => actor.group.getObjectByName('J_Bip_' + name)
  const hip = bone('C_Hips')
  const legs = ['L_', 'R_'].map((side) => ['UpperLeg', 'LowerLeg', 'Foot'].map((name) => bone(side + name)))
  const upper = bones.filter((b) => !/_(UpperLeg|LowerLeg|Foot|Toe)/.test(b.name))
  const originals = bones.map(() => new Matrix4())
  const torso = new Matrix4(),
    origin = new Vector3(),
    offset = new Vector3(),
    pivot = new Vector3()
  let applied = false,
    blend = 0
  function undo() {
    if (!applied) return
    bones.forEach((b, i) => {
      b.matrix.copy(originals[i])
      b.matrixWorldNeedsUpdate = true
    })
    applied = false
  }
  function pose(active, dt) {
    blend += (Number(active) - blend) * (1 - Math.exp(-dt * 22))
    if (blend < 0.002) return
    applied = true
    bones.forEach((b, i) => {
      originals[i].copy(b.matrix)
      b.matrixWorldNeedsUpdate = true
    })
    origin.setFromMatrixPosition(hip.matrix)
    offset.set(0, -0.34, 0.15).multiplyScalar(blend / actor.group.scale.y)
    torso.makeRotationX(-0.36 * blend)
    torso.setPosition(pivot.copy(origin).applyMatrix4(torso).negate().add(origin).add(offset))
    for (const b of upper) b.matrix.premultiply(torso)
    for (const leg of legs) bendLeg(leg, offset)
  }
  return { undo, pose }
}
