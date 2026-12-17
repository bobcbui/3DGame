import * as T from 'three/webgpu'
import { positionLocal, mix, smoothstep, vec3 } from 'three/tsl'
import { archive } from '@niumaverse/engine/assets/assets.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'

function tigerCloth() {
  const mat = new T.MeshStandardNodeMaterial({ roughness: 0.88 })
  const { x, y, z } = positionLocal
  const curl = z.mul(37).add(y.mul(21).sin().mul(1.5)).add(x.abs().mul(6))
  const stripes = smoothstep(0.56, 0.74, curl.cos()).mul(smoothstep(0.12, 0.39, x.abs()))
  const thread = z.mul(410).sin().mul(y.mul(390).sin()).mul(0.018)
  mat.colorNode = mix(vec3(0.8, 0.78, 0.67), vec3(0.07, 0.087, 0.13), stripes).add(thread)
  return mat
}
export async function ridingAssets(actor) {
  const bank = await archive('rigs/riding.rig')
  const saddle = (a) => decodeMotion({ meta: bank.meta[a.bank], read: bank.read }, a, 'ride')
  return {
    roads: bank.meta.roads,
    saddle,
    clip: saddle(actor),
  }
}
const smooth = T.MathUtils.smoothstep
const joints = ['ForeL', 'ForeR', 'HindL', 'HindR']
const trot = [0, Math.PI, 0.86 + Math.PI, 0.86]
const gallop = [0.44, 0, 3.46, 2.9]
export function horseRig(w, source, clip) {
  const root = new T.Group(),
    body = source.clone()
  root.name = '栗子'
  root.add(body)
  w.scene.add(root)
  const find = (name) => body.getObjectByName(name)
  const legs = joints.map(find),
    knees = joints.map((name) => find(name + 'Joint'))
  const ears = ['EarL', 'EarR'].map(find)
  const tail = find('Tail'),
    reins = find('Reins')
  const stripes = tigerCloth()
  const cloth = []
  body.traverse((node) => {
    if (node.material?.name === 'Burgundy weave') cloth.push([node, node.material])
  })
  let fold = 0,
    beat = 0,
    tiger = false
  function animate(dt, speed, mounted = false, clue = null) {
    const enabled = !!w.bag.白虎纹马毯 && w.progress.riding.tiger !== false
    if (enabled !== tiger) {
      tiger = enabled
      for (const [node, original] of cloth) node.material = enabled ? stripes : original
    }
    const moving = smooth(speed, 0.1, 2),
      run = smooth(speed, 4.9, 10)
    beat += dt * (3.7 + speed * 0.97)
    const bob = (-0.012 + 0.012 * Math.cos(2 * beat) + run * (0.026 * Math.cos(beat) - 0.012)) * moving
    body.position.y = bob
    fold = mounted ? T.MathUtils.damp(fold, w.grounded ? 0 : 1, w.grounded ? 24 : 14, dt) : 0
    if (legs[0]) {
      for (let i = 0; i < 4; i++) {
        const phase = beat + T.MathUtils.lerp(trot[i], gallop[i], run)
        legs[i].rotation.x = Math.sin(phase) * moving * (0.29 + 0.29 * run)
        knees[i].rotation.x =
          smooth(-Math.cos(phase), -0.12, 0.91) * moving * (0.42 + 0.46 * run) * (i < 2 ? 1 : -0.74)
        if (fold > 0.001) {
          const lead = T.MathUtils.clamp(w.vy / 7.2, -1, 1)
          legs[i].rotation.x = T.MathUtils.lerp(
            legs[i].rotation.x,
            i < 2 ? -0.82 + 0.14 * lead : 0.43 + 0.23 * lead,
            fold
          )
          knees[i].rotation.x = T.MathUtils.lerp(knees[i].rotation.x, i < 2 ? 1.23 : -0.67, fold)
        }
      }
      tail.rotation.x = Math.sin(beat + 0.8) * (0.045 + 0.14 * run) * moving
      tail.rotation.y = 0.12 * Math.sin(beat * 0.5)
      const yaw = clue
        ? Math.atan2(clue[0] - root.position.x, clue[1] - root.position.z) - root.rotation.y
        : 0
      const angle = T.MathUtils.clamp(Math.atan2(Math.sin(yaw), Math.cos(yaw)), -0.98, 0.98)
      for (const ear of ears) {
        ear.rotation.y = T.MathUtils.damp(ear.rotation.y, angle, clue ? 7 : 5, dt)
        ear.rotation.z = -ear.rotation.y * 0.38
      }
      reins.morphTargetInfluences[0] = Number(mounted)
    }
    if (mounted) w.avatar.ride?.(clip, dt, smooth(speed, 3.5, 10), bob)
  }
  w.clean.push(() => {
    root.removeFromParent()
    stripes.dispose()
  })
  return { root, animate }
}
