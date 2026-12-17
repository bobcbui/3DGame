import * as T from 'three/webgpu'

export function followCamera(w, camera) {
  const p = w.player.position
  const riding = w.rider?.mounted
  const aim = p
    .clone()
    .add(
      new T.Vector3(
        0,
        riding ? 2.13 : w.ride ? 1.65 : (w.first ? w.avatar.eyeY : 1.24) - (w.crouched ? 0.34 : 0),
        0
      )
    )
  const pitch = riding
    ? Math.min(1.24, w.pitch + 0.15)
    : w.ride
      ? Math.max(0.22, w.pitch)
      : w.first
        ? w.pitch
        : (w.orbitPitch ?? w.pitch)
  const dir = new T.Vector3(
    Math.sin(w.yaw) * Math.cos(pitch),
    Math.sin(pitch),
    Math.cos(w.yaw) * Math.cos(pitch)
  )
  let d = w.transit?.active
    ? w.transit.distance
    : w.first
      ? 0.05
      : w.ride?.userData.vehicle === 'plane'
        ? 15
        : w.ride
          ? 7
          : (w.orbitDistance ?? w.distance)
  if (riding) d += 1.85
  if (w.shoulder && !w.transit?.active && !riding && !w.first && !w.ride) {
    const right = new T.Vector3(Math.cos(w.yaw), 0, -Math.sin(w.yaw))
    aim.addScaledVector(right, w.physics.distance(aim, right, w.shoulder))
  }
  d = w.physics.distance(aim, dir, d)
  camera.position.copy(aim).addScaledVector(dir, d)
  camera.lookAt(aim)
  camera.updateMatrixWorld()
  return d
}
