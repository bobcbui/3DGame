import { MathUtils, Vector3 } from 'three/webgpu'
const withers = new Vector3(0, 0.8, 0.24)
const axis = new Vector3(1, 0, 0)

export function habitats(pack, area) {
  if (area === 0) {
    pack[0].habitat = 'drink'
    pack[0].obj.rotation.y = Math.atan2(6, -3)
  }
  if (area === 1) {
    pack[1].habitat = 'bask'
    const a = pack[0],
      b = pack[3]
    const middle = a.home.clone().lerp(b.home, 0.5)
    for (const f of [a, b]) {
      f.habitat = 'greet'
      f.partner = f === a ? b : a
      f.meeting = middle.clone().addScaledVector(f.home.clone().sub(middle).normalize(), 1.35)
    }
  }
}

export function observe(f, dt, d, move, dir) {
  const p = f.obj.position
  f.clock = (f.clock ?? 0) + dt
  f.observation = ''
  f.drinking = false
  if (f.health !== f.max) return false
  if (f.habitat === 'drink') {
    if (d <= 4.5 || p.distanceTo(f.home) >= 3.5 || f.clock % 8.5 >= 6) return false
    f.drinking = true
    f.obj.rotation.y = Math.atan2(29 - p.x, -612 - p.z)
    if (f.pose > 0.85 || (f.simulated && !f.ready)) f.observation = 'drink'
    return true
  }
  if (d <= 7.5) return false
  if (f.habitat === 'bask' && p.distanceTo(f.home) < 1.25) {
    f.observation = 'bask'
    return true
  }
  const wolf = f.partner
  if (wolf && (wolf.dead || wolf.health !== wolf.max || (!wolf.ready && !wolf.simulated))) return false
  const gather = wolf && f.clock % 17 < 12
  const goal = gather ? f.meeting : f.home
  dir.subVectors(goal, p).y = 0
  if (gather && dir.length() < 1.5 && p.distanceTo(wolf.obj.position) < 3.35) {
    f.observation = 'greet'
    dir.subVectors(wolf.obj.position, p).y = 0
  } else if (dir.length() > 0.3) move(f, dir.setLength(Math.min(dt, dir.length())))
  else return true
  const diff = Math.atan2(dir.x, dir.z) - f.obj.rotation.y
  f.obj.rotation.y += Math.atan2(Math.sin(diff), Math.cos(diff)) * (1 - Math.exp(-dt * 4))
  return true
}

// Apply local poses after the shared gait animation. Never mutate a cached model.
export function poseAnimal(f, dt) {
  if (!f.habitat) return
  const m = f.mount
  if (f.habitat === 'greet') {
    m.rotation.z = f.observation ? 0.055 * Math.sin(f.clock * 1.8) : 0
    return
  }
  const stag = f.habitat === 'drink'
  const rest = stag
    ? f.drinking
      ? 0.97 + 0.025 * Math.sin(f.clock * 3)
      : 0
    : Number(f.observation === 'bask')
  f.pose = MathUtils.damp(f.pose ?? 0, rest, 5, dt)
  if (!f.poseRig) {
    const joint = m.getObjectByName(stag ? 'Head' : 'Neck')
    if (!joint) return
    f.poseRig = { joint, origin: joint.position.clone(), coat: m.getObjectByName('Flanks') }
  }
  const { joint, origin, coat } = f.poseRig
  if (stag) {
    const a = 1.48 * f.pose
    joint.position.copy(origin).sub(withers).applyAxisAngle(axis, a).add(withers)
    joint.rotation.x = a
    if (coat?.morphTargetInfluences) coat.morphTargetInfluences[0] = f.pose
  } else {
    joint.rotation.x = 0.88 * f.pose
    m.position.y = (f.bottom ?? 0) + (f.lift || 0) + 0.25 * f.pose
  }
}
