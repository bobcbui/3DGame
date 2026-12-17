import { castle, castleYaw } from './island.js'
export function travel(w, trailMarks = () => [], otherMarks = () => []) {
  const {
    origin: [x0, z0],
    points,
    metresPerPixel: pitch,
    villages,
  } = w.atlas
  const destinations = [
    { name: '湖畔城堡', x: castle[0], z: castle[1], category: '营地', yaw: castleYaw },
    ...w.markers,
    ...villages.map(({ name, x, z }) => ({ name, x, z, category: '村庄' })),
    ...points.map(({ name, x, y, position }) => ({
      name,
      x: x0 + x * pitch,
      z: z0 + y * pitch,
      category: '地标',
      note: position,
    })),
  ]
  function jump({ x, z, yaw = 0, offset = 0, offsetX = 0, arrivals, height, pitch: viewPitch, focusY }) {
    w.visits?.leave()
    const start = w.start
    if (w.net?.connected && arrivals) {
      const slot = [...w.net.members.keys()].indexOf(w.net.self)
      if (arrivals[slot]) [offsetX, offset] = arrivals[slot]
    }
    x += offsetX
    z += offset
    w.stream(x, z)
    // Avoid dropping into walls, tree trunks and steep banks.
    for (let i = 0; i <= 96; i++) {
      const r = Math.ceil(i / 8) * 0.95,
        a = (i * Math.PI) / 4
      const tx = x + r * Math.cos(a),
        tz = z + r * Math.sin(a)
      const y = w.physics.ground(tx, height ?? w.elevation(tx, tz) + 0.1, tz, w.floor)
      if (y <= w.floor) continue
      if (!w.physics.canStand(tx, y, tz)) continue
      w.spawn(tx, tz, y)
      w.start = start
      w.yaw = yaw
      w.pitch = viewPitch ?? (yaw === castleYaw ? -0.145 : 0.09)
      if (focusY != null) {
        const dx = tx - x + offsetX,
          dz = tz - z + offset
        const orbit = { yaw, pitch: w.pitch }
        const eyes = {
          yaw: Math.atan2(dx, dz),
          pitch: Math.atan2(w.avatar.eyeY - focusY, Math.hypot(dx, dz)),
        }
        if (w.first) Object.assign(w, eyes)
        // Reframe only while the player is still looking at the exhibit.
        w.switchView = () => {
          const was = w.first ? orbit : eyes
          if (
            !w.near(tx, tz, 0.12) ||
            Math.abs(w.player.position.y - y) > 0.2 ||
            Math.abs(w.yaw - was.yaw) > 0.015 ||
            Math.abs(w.pitch - was.pitch) > 0.015
          ) {
            w.switchView = undefined
            return
          }
          Object.assign(w, w.first ? eyes : orbit)
        }
      }
      w.player.rotation.y = w.yaw
      return true
    }
    w.stream(w.player.position.x, w.player.position.z)
    return false
  }
  return {
    jump,
    open: (mark = w.commissions?.target()) =>
      w.panel({
        title: '世界地图',
        atlas: {
          ...w.atlas,
          party: w.net?.connected && !w.vault ? w.party : undefined,
          destinations: [
            ...new Set([...(mark ? [mark] : []), ...trailMarks(), ...destinations, ...otherMarks()]),
          ],
          x: w.visits?.outside().x ?? w.player.position.x,
          z: w.visits?.outside().z ?? w.player.position.z,
          jump,
        },
      }),
  }
}
