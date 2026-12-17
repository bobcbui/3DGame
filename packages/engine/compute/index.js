import { BoxGeometry, Matrix4, Vector3 } from 'three/webgpu'

import { portraitQueue } from './workers/portraits.js'
import { spatialKernel } from './bindings/spatial.js'
export async function compute(bin = fetch('./engine.wasm')) {
  bin = await bin
  if (!bin.ok) throw Error('缺少 engine.wasm')
  const module = await WebAssembly.compile(await bin.arrayBuffer())
  const { api, scratch, ...kernel } = await spatialKernel(module)
  const { insert } = kernel
  const cube = new BoxGeometry(),
    vec = new Vector3()
  function geometry(g, matrix, consume = insert) {
    const pos = g.getAttribute('position'),
      ix = g.index
    const data = new Float32Array((ix?.count ?? pos.count) * 3)
    for (let i = 0; i < data.length / 3; i++) {
      vec
        .fromBufferAttribute(pos, ix ? ix.getX(i) : i)
        .applyMatrix4(matrix)
        .toArray(data, i * 3)
    }
    consume(data)
  }
  function box(x, y, z, w, h, d, yaw = 0) {
    geometry(
      cube,
      new Matrix4()
        .makeRotationY(yaw)
        .scale(vec.set(w, h, d))
        .setPosition(x, y, z)
    )
  }
  function solid(obj, consume) {
    obj.updateWorldMatrix(true, true)
    obj.traverse((o) => {
      if (o.isMesh) geometry(o.geometry, o.matrixWorld, consume)
    })
  }
  return {
    ...kernel,
    portraits: portraitQueue(module, kernel.portrait),
    geometry,
    solid,
    box,
    roundedBox(width, height, depth, radius) {
      const g = new BoxGeometry(width, height, depth, 3, 3, 3)
      const { position, normal } = g.attributes
      const n = position.array.length
      scratch.set(position.array)
      if (!api.roundedBox(position.count, width, height, depth, radius)) {
        g.dispose()
        throw RangeError('圆角超出石材尺寸')
      }
      position.array.set(scratch.subarray(0, n))
      normal.array.set(scratch.subarray(n, n * 2))
      return g
    },
  }
}
