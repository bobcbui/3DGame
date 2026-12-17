import * as T from 'three/webgpu'
import { reactor } from '../environment/lighting.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
const loader = new GLTFLoader()
export async function glb(name) {
  const gltf = await loader.loadAsync('./data/models/' + name + '.glb')
  gltf.scene.animations = gltf.animations
  return gltf.scene
}
export function dispose(root, keep) {
  const resources = new Set()
  root.traverse((o) => {
    if (keep && (o === keep || keep.getObjectById(o.id))) return
    if (o.isInstancedMesh) resources.add(o)
    if (o.skeleton) resources.add(o.skeleton)
    if (o.geometry) resources.add(o.geometry)
    for (const m of [o.material].flat())
      if (m) {
        resources.add(m)
        for (const v of Object.values(m)) if (v?.isTexture) resources.add(v)
      }
  })
  resources.forEach((r) => r.dispose())
}

export async function archive(file) {
  const response = await fetch('./data/' + file)
  if (!response.ok) throw Error(file + ' 加载失败')
  const buf = await new Response(response.body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer()
  const n = new DataView(buf).getUint32(0, true)
  const meta = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 4, n)))
  function read([offset, len], Type = Float32Array) {
    const start = 4 + n + offset
    return new Type(buf.slice(start, start + len))
  }
  const textures = new Map()
  function tile(i) {
    if (!textures.has(i))
      textures.set(
        i,
        (async () => {
          const blob = new Blob([read(meta.textures[i], Uint8Array)], { type: 'image/png' })
          const url = URL.createObjectURL(blob)
          try {
            const t = await new T.TextureLoader().loadAsync(url)
            t.colorSpace = T.SRGBColorSpace
            t.flipY = false
            t.anisotropy = 4
            return t
          } finally {
            URL.revokeObjectURL(url)
          }
        })()
      )
    return textures.get(i)
  }
  return { meta, read, tile, payload: () => new Uint8Array(buf, 4 + n) }
}

export function geometry(a, v, n, i, uv) {
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.BufferAttribute(a.read(v), 3))
  if (n) g.setAttribute('normal', new T.BufferAttribute(a.read(n), 3))
  if (uv) g.setAttribute('uv', new T.BufferAttribute(a.read(uv), 2))
  // The packed source meshes use clockwise triangle winding.
  if (i) {
    const indices = a.read(i, Uint32Array)
    for (let j = 0; j < indices.length; j += 3) {
      const k = indices[j + 1]
      indices[j + 1] = indices[j + 2]
      indices[j + 2] = k
    }
    g.setIndex(new T.BufferAttribute(indices, 1))
  }
  if (!n) g.computeVertexNormals()
  return g
}

export async function stage(name, physics, fog) {
  const a = await archive('scenes/' + name + '.stage')
  const group = new T.Group(),
    matrix = new T.Matrix4()
  const cache = new Map()
  const geometries = a.meta.geo.map((g) => {
    const mesh = geometry(a, g.v, g.n, g.i, g.u)
    if (g.c) {
      const floats = a.read(g.c)
      const rgb = new Float32Array(floats.length * 0.75)
      for (let i = 0; i < rgb.length; i++)
        rgb[i] = Math.pow(Math.max(0, floats[i + Math.floor(i / 3)]), 2.2)
      mesh.setAttribute('color', new T.BufferAttribute(rgb, 3))
    }
    return mesh
  })
  const signs = new Map()
  await Promise.all(
    a.meta.parts
      .filter((p) => p.tag.startsWith('Lightbox'))
      .map(async (p) => {
        signs.set(p.tag, await fog.tile(+p.tag.slice(8)))
      })
  )
  for (const p of a.meta.parts) {
    const g = geometries[p.id],
      map = signs.get(p.tag)
    const k = [p.color, p.lit, !!g.attributes.color, p.tag].join(':')
    if (!cache.has(k)) {
      const ctor = p.lit || map ? T.MeshBasicMaterial : T.MeshLambertMaterial
      const mat =
        p.color === '47e9ff'
          ? reactor()
          : new ctor({ color: '#' + p.color, side: T.DoubleSide, vertexColors: !!g.attributes.color })
      if (map) {
        mat.map = map
        mat.color.set(0xffffff)
        mat.alphaTest = 0.3
      }
      cache.set(k, mat)
    }
    const batch = new T.InstancedMesh(g, cache.get(k), p.m.length)
    batch.name = p.tag
    for (const [i, m] of p.m.entries()) {
      matrix.fromArray([
        m[0],
        m[1],
        m[2],
        0,
        m[3],
        m[4],
        m[5],
        0,
        m[6],
        m[7],
        m[8],
        0,
        m[9],
        m[10],
        m[11],
        1,
      ])
      batch.setMatrixAt(i, matrix)
      if (['ground', 'TideBridgeDeck', 'HarborCityOverpass'].includes(p.tag)) physics.geometry(g, matrix)
    }
    group.add(batch)
  }
  if (physics) {
    group.userData.boxes = a.meta.boxes
    for (const box of a.meta.boxes) physics.box(...box)
  }
  return group
}
