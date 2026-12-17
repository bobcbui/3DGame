import { WebGPURenderer } from 'three/webgpu'
export async function createRenderer(canvas, forceWebGL) {
  const renderer = new WebGPURenderer({
    canvas,
    antialias: true,
    alpha: true,
    forceWebGL,
    powerPreference: 'high-performance',
  })
  await renderer.init()
  return renderer
}
