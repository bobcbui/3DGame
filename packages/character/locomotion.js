import { MathUtils, Vector3 } from 'three/webgpu'
import { bendLeg } from './leg.js'

// The walk and run clips pass over the left foot at different frames.
// Align those instants so changing pace never swaps the supporting foot.
export function groundMotion(group, { idle, walk, run }, sample) {
  const legs = ['L', 'R'].map((side) =>
    ['UpperLeg', 'LowerLeg', 'Foot', 'ToeBase', 'ToeBase_end'].map((part) =>
      group.getObjectByName('J_Bip_' + side + '_' + part)
    )
  )
  const rest = (bone, axis) => idle.data[group.children.indexOf(bone) * 12 + 9 + axis]
  const [hip, , ankle] = legs[0]
  const scale = group.scale.y
  const legScale = ((rest(hip, 1) - rest(ankle, 1)) * scale) / 0.82
  const contacts = legs.map(([, , foot, toe]) => ({
    ankle: rest(foot, 1),
    y: rest(toe, 1),
    z: rest(toe, 2),
  }))
  const offset = new Vector3()
  let phase = 0,
    transition = 0,
    pace = 0

  function plant(index, cycle, stride, weight) {
    const leg = legs[index],
      contact = contacts[index]
    // While supporting weight, the toe travels backwards at world speed.
    // Ease out before heel lift and leave the swing and shoe pitch to the clip.
    const travel = (cycle * stride) / legScale
    const support =
      weight *
      (1 - MathUtils.smoothstep(Math.abs(travel), 0.23, 0.55)) *
      (1 - MathUtils.smoothstep(Math.abs(cycle), 0.28, 0.42))
    if (support <= 0) return
    const toe = leg[3].matrix.elements
    const lift = Math.max(contact.ankle - leg[2].matrix.elements[13], contact.y - toe[13])
    // Round the forward reach into heel strike instead of snapping a straight knee.
    const reach = travel < -0.23 ? -0.23 + 0.12 * Math.tanh((travel + 0.23) / 0.12) : travel
    offset.set(0, lift, contact.z + (reach * legScale * weight) / scale - toe[14]).multiplyScalar(support)
    bendLeg(leg, null, offset)
  }

  return function ground(dt, speed, clock, reset) {
    const moving = speed > 0.1
    if (reset || !transition) {
      phase = reset ? 0 : (Math.round(phase * 2) % 2) / 2
      pace = speed
    } else if (moving) pace = MathUtils.damp(pace, speed, 15, dt)
    const target = moving ? Math.min(1, speed / 1.3) : 0
    const step = dt / 0.16
    transition = reset ? target : transition + MathUtils.clamp(target - transition, -step, step)
    const weight = MathUtils.smoothstep(transition, 0, 1)
    // Give walking about 1.12 two-step cycles per second. Limit the extra
    // reach so faster movement still follows the original running stride.
    const walkStride = Math.min(1.86, pace / 1.12) * Math.sqrt(legScale)
    const stride = Math.max(walkStride, (0.86 + 0.38 * pace) * legScale)
    if (weight) {
      if (moving) phase = (phase + (dt * speed) / stride) % 1
      const running = MathUtils.smoothstep(pace, 1.65, 5.65)
      if (running < 1) sample(walk, ((phase + 0.22) % 1) * walk.frames, 1)
      if (running > 0) sample(run, ((phase + 0.095) % 1) * run.frames, running)
    }
    if (weight < 1) sample(idle, ((clock / idle.duration) % 1) * idle.frames, 1 - weight)
    if (weight) {
      plant(0, phase - Math.round(phase), stride, weight)
      plant(1, phase - 0.5, stride, weight)
    }
  }
}
