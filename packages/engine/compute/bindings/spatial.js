import { instantiate } from '../memory.ts'

export async function spatialKernel(source) {
  const { api, scratch } = await instantiate(source)
  function nearbyCount(x, z, radius) {
    if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isFinite(radius) || radius < 0)
      throw RangeError('Invalid spatial query')
    return api.interest(x, z, radius)
  }
  function insert(vertices) {
    for (let i = 0; i < vertices.length; i += scratch.length) {
      const part = vertices.subarray(i, i + scratch.length)
      scratch.set(part)
      if (!api.insert(part.length / 9)) throw Error('空间网格容量不足')
    }
  }
  return {
    api,
    scratch,
    reset: (cellSize = 4) => api.reset(cellSize),
    size: api.size,
    focus: api.focus,
    checkpoint: api.checkpoint,
    rewindGrid: api.rewindGrid,
    insert,
    sample: api.sample,
    elevation: api.elevation,
    vein: api.vein,
    loadPoints(pairs) {
      const count = pairs.length / 2
      if (!Number.isInteger(count) || count > 8192 || !pairs.every(Number.isFinite))
        throw RangeError('Invalid map points')
      const ids = Array.from({ length: count }, (_, i) => i).sort((a, b) => pairs[2 * a] - pairs[2 * b])
      for (const [i, id] of ids.entries()) {
        scratch[i * 3] = pairs[id * 2]
        scratch[i * 3 + 1] = pairs[id * 2 + 1]
        scratch[i * 3 + 2] = id
      }
      if (!api.loadPoints(count)) throw RangeError('Map point capacity exceeded')
    },
    nearbyCount,
    nearby(x, z, radius) {
      return scratch.slice(0, nearbyCount(x, z, radius))
    },
    loadSurvey(bytes, patches) {
      const ptr = api.loadAtlas(bytes.length)
      if (!ptr) throw RangeError('地图文件尺寸有误')
      new Uint8Array(api.memory.buffer, ptr, bytes.length).set(bytes)
      for (const args of patches) if (!api.surveyPatch(...args)) throw RangeError('地形分区数据有误')
    },
    survey(x, z, n = 1, step = 1) {
      if (!api.survey(x, z, n, step)) throw RangeError('地形采样范围有误')
      return scratch.slice(0, n * n * 4)
    },
    terrain(n, step, seed) {
      if (!api.terrain(n, step, seed)) throw RangeError('地形区块超出容量')
      return scratch.slice(0, n * n)
    },
    roadPath(nodes, p, target) {
      // Encode adjacency offsets after the position table in WASM scratch space.
      const n = nodes.length
      let cursor = 3 * n + 1
      if (n > 2048) throw RangeError('路网节点过多')
      for (let i = 0; i < n; i++) {
        const node = nodes[i]
        scratch[3 * i] = node[0]
        scratch[3 * i + 1] = node[1]
        scratch[3 * i + 2] = cursor
        for (let j = 2; j < node.length; j++) scratch[cursor++] = node[j]
      }
      if (cursor > scratch.length) throw RangeError('路网连接过多')
      scratch[3 * n] = cursor
      const count = api.roadPath(n, p.x, p.z, target.x, target.z)
      return Array.from(scratch.subarray(0, count), (id) => ({ x: nodes[id][0], z: nodes[id][1] }))
    },
    waypoint(p, target, floor) {
      return api.waypoint(p.x, p.y, p.z, target.x, target.z, floor)
        ? { x: scratch[0], z: scratch[1] }
        : null
    },
    portrait(points, marks, appearance, brow) {
      const c = appearance
      scratch.set([
        ...marks,
        c.eye_size,
        c.eye_width,
        c.eye_space,
        c.eye_tilt,
        c.eye_height,
        c.brow,
        c.jaw,
        c.chin,
        c.face_width,
        c.face_length,
        c.cheek_fullness,
        c.nose_width,
        c.nose_size,
        c.nose_height,
        c.mouth_width,
        c.lip_fullness,
      ])
      const step = Math.floor((scratch.length - 20) / 3) * 3
      for (let i = 0; i < points.length; i += step) {
        const slice = points.subarray(i, i + step)
        scratch.set(slice, 20)
        api.portrait(slice.length + 20, brow)
        slice.set(scratch.subarray(20, slice.length + 20))
      }
      return points
    },
  }
}
