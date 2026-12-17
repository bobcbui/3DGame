import { spatialKernel } from '../bindings/spatial.js'
let instance
self.onmessage = async ({ data }) => {
  if (data.module) {
    instance = spatialKernel(data.module)
    return
  }
  const { id, arrays, marks, appearance, brow } = data
  try {
    const kernel = await instance
    for (const points of arrays) kernel.portrait(points, marks, appearance, brow)
    self.postMessage(
      { id, arrays },
      arrays.map((a) => a.buffer)
    )
  } catch (error) {
    self.postMessage({ id, error: String(error) })
  }
}
