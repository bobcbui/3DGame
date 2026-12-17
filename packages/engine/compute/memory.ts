// Every renderer or simulation worker owns an instance. Only the compiled module can be shared.
export async function instantiate(source: WebAssembly.Module | BufferSource) {
  const module = source instanceof WebAssembly.Module ? source : await WebAssembly.compile(source)
  const instance = await WebAssembly.instantiate(module)
  const api = instance.exports as WebAssembly.Exports & {
    memory: WebAssembly.Memory
    buffer(): number
    loadPoints(count: number): number
    interest(x: number, z: number, radius: number): number
  }
  // Zig exports a fixed-size scratch buffer of 4,096 triangles. No view escapes an operation.
  const scratch = new Float32Array(api.memory.buffer, api.buffer(), 4096 * 9)
  return { api, scratch }
}
