// Offline import from the supplied single-file scene. No HTML or JavaScript is executed.
import { readFileSync, writeFileSync } from 'node:fs'
import { gunzipSync, gzipSync } from 'node:zlib'

const html = readFileSync(process.argv[2], 'utf8')
function section(id) {
  return html.match(new RegExp('<script id="' + id + '"[^>]*>(.*?)</script>', 's'))[1]
}
const { entities, motion, images, batches, meta } = JSON.parse(section('metadata'))
const data = gunzipSync(Buffer.from(section('binary'), 'base64'))
const read = ([offset, length]) => data.subarray(offset, offset + length)
const chunks = []
let offset = 0
function append(bytes) {
  const start = offset
  const buffer = Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength)
  chunks.push(buffer)
  offset += buffer.length
  return [start, buffer.length]
}

const textures = images.map((image) => append(read(image.data)))
// Float attributes keep all four channels in the GL compatibility renderer.
function channels(bytes) {
  return append(Float32Array.from(bytes, (value) => value / 255))
}
const meshes = []
const walls = []
for (const batch of batches) {
  const { group, count, u16, ix } = batch
  const position = read(batch.position)
  const normal = read(batch.normal)
  const irr = read(batch.irr)
  const joints = batch.bone && read(batch.bone)
  const normals = new Float32Array(count * 3)
  const light = new Uint8Array(count * 4)
  for (let i = 0; i < count; i++) {
    for (let j = 0; j < 3; j++) {
      normals[3 * i + j] = normal.readInt16LE(6 * i + 2 * j) / 32767
      light[4 * i + j] = irr[3 * i + j]
    }
    light[4 * i + 3] = joints ? joints[i] : 0
  }
  const idx = read(batch.idx)
  const indices = new Int32Array(idx.length / (u16 ? 2 : 4))
  const index = (i) => (u16 ? idx.readUInt16LE(i * 2) : idx.readUInt32LE(i * 4))
  for (let i = 0; i < indices.length; i += 3) {
    // The district archive stores clockwise triangles. Keep only street-level faces for physics.
    const a = (indices[i] = index(i))
    const b = (indices[i + 1] = index(i + 2))
    const c = (indices[i + 2] = index(i + 1))
    if (group !== 'District' || batch.uv) continue
    const low = position.readFloatLE(12 * a + 4),
      mid = position.readFloatLE(12 * b + 4),
      high = position.readFloatLE(12 * c + 4)
    if (Math.min(low, mid, high) > 6 || Math.max(low, mid, high) < 0.015) continue
    for (const v of [a, b, c]) {
      walls.push(
        position.readFloatLE(12 * v),
        position.readFloatLE(12 * v + 4),
        position.readFloatLE(12 * v + 8)
      )
    }
  }
  meshes.push({
    group,
    ix,
    position: append(position),
    normal: append(normals),
    index: append(indices),
    tint: channels(read(batch.tint)),
    properties: channels(read(batch.properties)),
    light: channels(light),
    uv: batch.uv && append(read(batch.uv)),
  })
}
const header = Buffer.from(
  JSON.stringify({
    entities,
    motion,
    textures,
    meshes,
    flights: meta.flights,
    train: meta.train,
    walls: append(new Float32Array(walls)),
  })
)
const size = Buffer.alloc(4)
size.writeUInt32LE(header.length)
writeFileSync(
  new URL('../content/scenes/district.fog', import.meta.url),
  gzipSync(Buffer.concat([size, header, ...chunks]), { level: 6 })
)
console.log(meshes.length, 'surfaces,', textures.length, 'textures,', walls.length / 9, 'collision faces')
