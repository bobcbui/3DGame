import * as T from 'three/webgpu'
import { routes } from './routes.js'

// Reuse the actual rail collision spans, including the opening at each berth.
export function docks(w, rail) {
  rail.updateMatrixWorld(true)
  for (const [bank, stop] of routes[0].stops.entries()) {
    const width = bank ? 21 : 23,
      center = bank ? -196.5 : -6267
    const bays = w.buildings.filter(
      ([x, y, z]) =>
        Math.abs(x - center) < width / 2 &&
        Math.abs(y - 2.8) < 0.01 &&
        Math.abs(Math.abs(z - stop.z) - 3.06) < 0.01
    )
    const group = new T.Group()
    group.position.set(center, stop.height, stop.z)
    rail.traverse((o) => {
      if (!o.isMesh || !bays.length) return
      const rows = new T.InstancedMesh(o.geometry, o.material, bays.length)
      bays.forEach(([x, , z, span], i) => {
        const m = new T.Matrix4()
          .makeScale(span / 3, 1.08 / 1.028, 1)
          .setPosition(x - center, 0, z - stop.z)
        rows.setMatrixAt(i, m.multiply(o.matrixWorld))
      })
      group.add(rows)
    })
    const count = Math.round(width / 0.32)
    const beams = new T.InstancedMesh(new T.BoxGeometry(), new T.MeshLambertMaterial(), count + 8)
    const timber = new T.Color()
    const board = new T.Matrix4().makeScale(width / count - 0.008, 0.24, 6.4)
    for (let i = 0; i < count; i++) {
      beams.setMatrixAt(i, board.setPosition(((i + 0.5) / count - 0.5) * width, -0.058, 0))
      beams.setColorAt(i, timber.setHex(0xb68055).multiplyScalar(0.97 + 0.08 * Math.cos(i * 7)))
    }
    let n = count
    for (let i = 0; i < 4; i++)
      for (const side of [-1, 1]) {
        const x = (i / 3 - 0.5) * (width - 1.2),
          z = side * 2.92
        const depth = stop.height - w.elevation(center + x, stop.z + z)
        if (depth < 0.3) continue
        beams.setMatrixAt(
          n,
          new T.Matrix4().makeScale(0.31, depth + 0.3, 0.31).setPosition(x, -depth / 2 - 0.08, z)
        )
        beams.setColorAt(n++, timber.setHex(0x6e5344))
      }
    beams.count = n
    group.add(beams)
    w.scene.add(group)
  }
}
