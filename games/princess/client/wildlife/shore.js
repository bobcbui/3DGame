import { InstancedMesh, Matrix4, Vector3 } from 'three/webgpu'

// The original pool is centred at (29,-612). Its water level comes from
// the same survey as the walkable ground. Reuse the authored shoreline layout.
export function shoreline(w, library) {
  const stone = library.getObjectByName('StoneCluster')
  const grass = library.getObjectByName('FieldGrass')
  const willow = library.getObjectByName('LakesideWillow')
  if (!stone || !grass || !willow) return
  const tufts = [],
    rocks = [],
    trees = []
  function layout(x, z, angle, sx, sy, sz) {
    return new Matrix4()
      .makeRotationY(angle)
      .scale(new Vector3(sx, sy, sz))
      .setPosition(x, w.elevation(x, z), z)
  }
  function batch(source, rows) {
    if (!rows.length) return
    const mesh = new InstancedMesh(source.geometry, source.material, rows.length)
    rows.forEach((m, i) => mesh.setMatrixAt(i, m))
    w.scene.add(mesh)
    return mesh
  }
  for (let i = 0; i < 40; i++) {
    const a = (i * Math.PI) / 20
    const x = 29 + Math.cos(a) * (10.8 + Math.sin(i)),
      z = -612 + Math.sin(a) * (7.2 + Math.cos(i * 1.7))
    if (w.elevation(x, z) < 2.47) continue
    if (i % 5 === 0) rocks.push(layout(x, z, a, 0.55, 0.38, 0.48))
    else if (i % 3 !== 0) tufts.push(layout(x, z, a, 0.78, 1.22, 0.82))
  }
  for (const [x, z] of [
    [42, -618],
    [25, -626],
  ]) {
    trees.push(layout(x, z, x, 0.82, 0.82, 0.82))
    const box = [x, w.elevation(x, z) + 1.62, z, 0.56, 3.24, 0.56, 0]
    w.physics.prop(...box)
    w.buildings.push(box)
  }
  batch(grass, tufts)
  batch(stone, rocks)
  batch(willow, trees)
  const shelf = stone.clone()
  shelf.applyMatrix4(layout(-265, -1566, 0.42, 1.4, 0.32, 1.18))
  w.scene.add(shelf)
  w.fixedSurface(shelf)
}
