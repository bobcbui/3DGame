import * as T from 'three/webgpu'

// Keep the island approach, then extend the original route west to the
// port's scaled location. Equal-length samples give a steady cruise speed.
const channel = [
  [-6264, 804],
  [-6234, 804],
  [-6170, 804],
  [-6060, 796],
  [-5470, 719],
  [-3100, 500],
  [-1240, 296],
  [-770, 259],
  [-729, 259],
  [-710, 260],
  [-652, 244],
  [-492, 219],
  [-330, 222],
  [-247, 234],
  [-222, 244],
  [-203, 246],
]
const path = new T.CatmullRomCurve3(
  channel.map(([x, z]) => new T.Vector3(x, 0.4, z)),
  false,
  'centripetal'
)
path.arcLengthDivisions = 4096
const length = path.getLength()
const a = new T.Vector3(9884.5, 15.15, 9231.5),
  b = new T.Vector3(11984.5, 18.35, 10694)
const heading = Math.atan2(a.x - b.x, a.z - b.z)
const stop = (name, x, height, z, yaw) => ({ name, x, height, z, yaw, pitch: 0.16, category: '公共交通' })
export const routes = [
  {
    title: '渡船',
    duration: length / 18.5 + 3.1,
    radius: 3.05,
    ramp: 0.12,
    stops: [stop('暮色湖港', -6264, 2.35, 794, Math.PI), stop('湖心岛渡口', -203, 2.35, 241, Math.PI)],
    position: (t, out) => path.getPointAt(t, out),
    heading(t) {
      const dir = path.getTangentAt(t)
      return Math.atan2(-dir.x, -dir.z)
    },
  },
  {
    title: '缆车',
    duration: a.distanceTo(b) / 14.2 + 1.8,
    radius: 2.64,
    ramp: 0.1,
    stops: [stop('群岛高索道', a.x, a.y, a.z, heading), stop('晚晴礁岛', b.x, b.y, b.z, heading + Math.PI)],
    position(t, out) {
      out.lerpVectors(a, b, t)
      out.y -= 4 * 2.15 * t * (1 - t)
      return out
    },
    heading: () => heading,
  },
]
export const stops = routes.flatMap((route) =>
  route.stops.map((s, i) => ({ ...s, note: '按 F 搭乘' + route.title + '前往' + route.stops[1 - i].name }))
)
export function cableClearance(x, z) {
  if (x < a.x - 12 || x > b.x + 12) return false
  return Math.abs(z - a.z - ((x - a.x) * (b.z - a.z)) / (b.x - a.x)) < 6
}
export function fraction(t, ramp) {
  const end = 1 - ramp
  if (t < ramp) return (t * t) / (2 * ramp * end)
  if (t > end) return 1 - (1 - t) ** 2 / (2 * ramp * end)
  return (t - ramp * 0.5) / end
}
export function cables() {
  const mesh = new T.InstancedMesh(
    new T.CylinderGeometry(0.043, 0.043, 1, 7),
    new T.MeshStandardMaterial({ color: 0x4e5559, metalness: 0.51, roughness: 0.54 }),
    146
  )
  const up = new T.Vector3(0, 1, 0),
    cross = b.clone().sub(a).cross(up).setLength(0.29)
  const pos = (t) => routes[1].position(t, new T.Vector3()).addScaledVector(up, 5.14)
  const obj = new T.Object3D()
  for (let i = 0; i < 73; i++) {
    const from = pos(i / 73),
      to = pos((i + 1) / 73)
    obj.scale.y = from.distanceTo(to) + 0.026
    obj.quaternion.setFromUnitVectors(up, to.clone().sub(from).normalize())
    for (const j of [0, 1]) {
      obj.position.lerpVectors(from, to, 0.5).addScaledVector(cross, j ? 1 : -1)
      obj.updateMatrix()
      mesh.setMatrixAt(2 * i + j, obj.matrix)
    }
  }
  return mesh
}
