// Rebuild with node tools/tank.mjs using the root workspace's three dependency.
import * as T from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { writeFileSync } from 'node:fs'

globalThis.FileReader = class {
  async readAsArrayBuffer(blob) {
    this.result = await blob.arrayBuffer()
    this.onloadend?.()
  }
}
const root = new T.Group()
const colors = {
  Armor: 0x367f82,
  Trim: 0x85c6b0,
  Rubber: 0x182435,
  Track: 0x3d4956,
  Steel: 0x819398,
  Amber: 0xffba58,
  Stripe: 0xfff3cb,
  Lens: 0x81f8ff,
  Brake: 0xff5537,
}
const materials = Object.fromEntries(
  Object.entries(colors).map(([name, color]) => [
    name,
    new T.MeshStandardMaterial({
      name,
      color,
      roughness: 0.82,
      emissive: ['Lens', 'Brake', 'Amber'].includes(name) ? color : 0,
    }),
  ])
)
let batches = {}
function add(g, m, x, y, z, rx = 0, ry = 0, rz = 0) {
  g.rotateX(rx).rotateY(ry).rotateZ(rz).translate(x, y, z)
  g.deleteAttribute('uv')
  ;(batches[m] ??= []).push(g.index ? g.toNonIndexed() : g)
}
const box = (m, x, y, z, w, h, d, ...r) => add(new T.BoxGeometry(w, h, d), m, x, y, z, ...r)
const cyl = (m, x, y, z, t, b, h, axis = 'y') =>
  add(
    new T.CylinderGeometry(t, b, h, 20),
    m,
    x,
    y,
    z,
    axis === 'z' ? Math.PI / 2 : 0,
    0,
    axis === 'x' ? Math.PI / 2 : 0
  )
function armor(m, y, z, w, d, h, cut) {
  const a = w / 2,
    b = d / 2
  const shape = new T.Shape(
    [
      [-a + cut, -b],
      [a - cut, -b],
      [a, -b + cut],
      [a, b - cut],
      [a - cut, b],
      [-a + cut, b],
      [-a, b - cut],
      [-a, -b + cut],
    ].map(([x, y]) => new T.Vector2(x, y))
  )
  add(
    new T.ExtrudeGeometry(shape, { depth: h, bevelSegments: 1, bevelThickness: 0.085, bevelSize: 0.105 }),
    m,
    0,
    y,
    z,
    -Math.PI / 2
  )
}
function flush(name, parent, x, y, z) {
  const group = new T.Group()
  group.name = name
  group.position.set(x, y, z)
  parent.add(group)
  for (const [key, list] of Object.entries(batches))
    group.add(new T.Mesh(mergeGeometries(list), materials[key]))
  batches = {}
  return group
}
armor('Rubber', 0.46, 0, 2.7, 4.75, 0.7, 0.4)
armor('Armor', 1.12, 0, 3.18, 5.13, 0.51, 0.41)
box('Trim', 0, 1.45, -2.49, 2.82, 0.44, 0.52, 0.5)
for (const s of [-1, 1]) {
  const x = 1.39 * s
  box('Rubber', x, 0.65, 0, 0.71, 1.12, 4.1)
  for (const end of [-1, 1]) {
    cyl('Rubber', x, 0.65, 2.02 * end, 0.56, 0.56, 0.71, 'x')
    for (let j = 0; j < 10; j++) {
      const a = (Math.PI * (j + 0.5)) / 10
      box(
        'Track',
        x,
        0.65 + 0.58 * Math.cos(a),
        end * (2.02 + 0.58 * Math.sin(a)),
        0.76,
        0.12,
        0.16,
        end * a
      )
    }
  }
  for (let j = 0; j < 19; j++) box('Track', x, 0.07, -1.95 + j * 0.217, 0.76, 0.12, 0.183)
  for (let j = -3; j <= 3; j++) {
    const z = j * 0.661,
      y = Math.abs(j) === 3 ? 0.65 : 0.49
    cyl('Track', 1.74 * s, y, z, 0.32, 0.32, 0.1, 'x')
    cyl('Armor', 1.795 * s, y, z, 0.246, 0.246, 0.04, 'x')
    cyl('Steel', 1.822 * s, y, z, 0.112, 0.112, 0.055, 'x')
  }
  for (let j = -2; j <= 2; j++) {
    box('Armor', s * 1.757, 1.15, j, 0.17, 0.57, 0.94, 0, 0, 0.11 * s)
    box('Trim', s * 1.84, 1.39, j, 0.06, 0.11, 0.88)
    for (const k of [-1, 1]) box('Steel', s * 1.856, 1.08, j + k * 0.33, 0.048, 0.07, 0.07)
  }
  box('Steel', x, 1.535, 0, 0.85, 0.11, 5.22)
  box('Lens', x, 1.43, -2.63, 0.46, 0.126, 0.075)
  box('Brake', x, 1.4, 2.63, 0.32, 0.16, 0.075)
  box('Track', s * 0.79, 1.36, 2.62, 0.46, 0.39, 0.25)
  for (let i = 0; i < 7; i++) box('Track', s * 0.66, 1.72, 1.62 + 0.123 * i, 0.94, 0.04, 0.062)
  cyl('Steel', s * 1.36, 1.82, 1.88, 0.19, 0.19, 1.08, 'z')
  for (const j of [-1, 1]) cyl('Track', s * 1.36, 1.82, 1.88 + j * 0.35, 0.202, 0.202, 0.1, 'z')
}
cyl('Track', 0, 1.78, 0, 1.27, 1.27, 0.22)
flush('Chassis', root, 0, 0, 0)
armor('Armor', 0.04, 0, 2.52, 2.94, 0.7, 0.51)
armor('Trim', 0.78, 0, 2.1, 2.43, 0.06, 0.43)
for (const s of [-1, 1]) {
  box('Track', s * 1.34, 0.42, 0, 0.15, 0.57, 1.9)
  for (let j = -1; j <= 1; j++) box('Armor', s * 1.44, 0.42, j * 0.63, 0.18, 0.51, 0.57, 0, 0, s * 0.2)
  for (const j of [-1, 1]) box('Stripe', s * 1.55, 0.41, j * 0.095, 0.04, 0.37, 0.085, 0.4, 0, s * 0.2)
  box('Amber', s * 0.78, 0.52, 1.555, 0.29, 0.16, 0.06)
  box('Stripe', s * 0.78, 0.87, 0, 0.12, 0.055, 2.12)
}
box('Track', 0, 0.4, 1.53, 1.12, 0.47, 0.27)
for (let j = -3; j <= 3; j++) box('Steel', j * 0.14, 0.41, 1.67, 0.055, 0.33, 0.06)
cyl('Track', 0.37, 0.95, 0.31, 0.51, 0.53, 0.17)
cyl('Armor', 0.37, 1.065, 0.31, 0.48, 0.49, 0.12)
box('Track', -0.51, 1, 0, 0.49, 0.39, 0.52)
box('Lens', -0.51, 1.06, -0.262, 0.33, 0.14, 0.06)
cyl('Track', -0.84, 1.59, 0.85, 0.013, 0.031, 1.62)
box('Amber', -0.84, 2.41, 0.85, 0.054, 0.13, 0.054)
const turret = flush('Turret', root, 0, 1.86, 0)
cyl('Track', 0, 0, 0, 0.42, 0.42, 0.75, 'x')
for (const [m, z, r, h] of [
  ['Steel', -0.57, 0.28, 0.74],
  ['Track', -1.96, 0.145, 2.33],
  ['Armor', -1.55, 0.188, 1.15],
  ['Stripe', -2.17, 0.164, 0.13],
  ['Amber', -2.87, 0.16, 0.12],
  ['Steel', -3.32, 0.228, 0.59],
  ['Rubber', -3.62, 0.157, 0.04],
])
  cyl(m, 0, 0, z, r, r, h, 'z')
flush('Cannon', turret, 0, 0.42, -1.39)
writeFileSync(
  'content/models/kestrel.glb',
  new Uint8Array(await new GLTFExporter().parseAsync(root, { binary: true }))
)
