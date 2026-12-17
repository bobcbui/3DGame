import * as THREE from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { mkdir, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

if (typeof globalThis.FileReader === 'undefined') {
  globalThis.FileReader = class {
    result = null
    onloadend = null
    onerror = null
    readAsArrayBuffer(blob) {
      blob
        .arrayBuffer()
        .then((result) => {
          this.result = result
          this.onloadend?.()
        })
        .catch((error) => this.onerror?.(error))
    }
  }
}

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url))
const projectRoot = path.resolve(scriptDirectory, '..')
const outputDirectory = path.join(projectRoot, 'content/models')

class VehicleBuilder {
  constructor(name) {
    this.name = name
    this.parts = new Map()
  }

  add(geometry, material, position = [0, 0, 0], rotation = [0, 0, 0], scale = [1, 1, 1]) {
    const matrix = new THREE.Matrix4().compose(
      new THREE.Vector3(...position),
      new THREE.Quaternion().setFromEuler(new THREE.Euler(...rotation, 'XYZ')),
      new THREE.Vector3(...scale)
    )
    geometry.applyMatrix4(matrix)
    let group = this.parts.get(material)
    if (!group) this.parts.set(material, (group = []))
    group.push(geometry)
  }

  box(size, position, material, rotation = [0, 0, 0]) {
    this.add(new THREE.BoxGeometry(...size), material, position, rotation)
  }

  roundedBox(size, position, material, radius = 0.05, rotation = [0, 0, 0]) {
    const geometry = new RoundedBoxGeometry(...size, 2, radius)
    // Keep the geometry indexed for merging with the other vehicle parts.
    if (!geometry.index)
      geometry.setIndex(Array.from({ length: geometry.getAttribute('position').count }, (_, i) => i))
    this.add(geometry, material, position, rotation)
  }

  ellipsoid(position, scale, material, detail = [24, 12]) {
    this.add(new THREE.SphereGeometry(1, detail[0], detail[1]), material, position, [0, 0, 0], scale)
  }

  tube(start, end, radius, material, sides = 12) {
    const a = new THREE.Vector3(...start)
    const b = new THREE.Vector3(...end)
    const axis = b.clone().sub(a)
    const geometry = new THREE.CylinderGeometry(radius, radius, axis.length(), sides, 1)
    const rotation = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), axis.normalize())
    geometry.applyMatrix4(
      new THREE.Matrix4().compose(a.add(b).multiplyScalar(0.5), rotation, new THREE.Vector3(1, 1, 1))
    )
    let group = this.parts.get(material)
    if (!group) this.parts.set(material, (group = []))
    group.push(geometry)
  }

  loft(stations, material, segments = 16, xOffset = 0) {
    segments = Math.max(segments, 28)
    // Interpolate the cross sections along the hull for a continuous silhouette.
    const original = stations
    stations = []
    for (let row = 0; row < original.length - 1; row++) {
      const a = original[row],
        b = original[row + 1]
      const before = original[Math.max(0, row - 1)],
        after = original[Math.min(original.length - 1, row + 2)]
      for (let step = 0; step < 2; step++) {
        const t = step / 2,
          dz = b.z - a.z
        const sample = (key) => {
          const m0 = ((b[key] - before[key]) / (b.z - before.z)) * dz
          const m1 = ((after[key] - a[key]) / (after.z - a.z)) * dz
          const v =
            (2 * t * t * t - 3 * t * t + 1) * a[key] +
            (t * t * t - 2 * t * t + t) * m0 +
            (-2 * t * t * t + 3 * t * t) * b[key] +
            (t * t * t - t * t) * m1
          return THREE.MathUtils.clamp(v, Math.min(a[key], b[key]), Math.max(a[key], b[key]))
        }
        stations.push({
          z: a.z + dz * t,
          width: sample('width'),
          height: sample('height'),
          center: sample('center'),
        })
      }
    }
    stations.push(original[original.length - 1])
    const positions = []
    const indices = []
    for (const station of stations) {
      for (let i = 0; i < segments; i++) {
        const angle = (i / segments) * Math.PI * 2
        positions.push(
          xOffset + Math.cos(angle) * station.width,
          station.center + Math.sin(angle) * station.height,
          station.z
        )
      }
    }
    for (let row = 0; row < stations.length - 1; row++) {
      for (let i = 0; i < segments; i++) {
        const a = row * segments + i
        const b = row * segments + ((i + 1) % segments)
        indices.push(a, b, b + segments, a, b + segments, a + segments)
      }
    }
    for (let i = 1; i < segments - 1; i++) {
      indices.push(0, i + 1, i)
      const last = (stations.length - 1) * segments
      indices.push(last, last + i, last + i + 1)
    }
    const geometry = new THREE.BufferGeometry()
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
    geometry.setIndex(indices)
    geometry.computeVertexNormals()
    let group = this.parts.get(material)
    if (!group) this.parts.set(material, (group = []))
    group.push(geometry)
  }

  build() {
    const root = new THREE.Group()
    root.name = this.name
    for (const [tint, geometries] of this.parts) {
      for (const geometry of geometries) {
        geometry.deleteAttribute('uv')
        if (!geometry.getAttribute('normal')) geometry.computeVertexNormals()
      }
      const merged = mergeGeometries(geometries, false)
      for (const geometry of geometries) geometry.dispose()
      merged.computeBoundingSphere()
      const mesh = new THREE.Mesh(
        merged,
        new THREE.MeshStandardMaterial({ color: tint, roughness: 0.68, metalness: 0.12 })
      )
      mesh.name = `${this.name}_${tint.replace('#', '')}`
      mesh.castShadow = true
      mesh.receiveShadow = true
      root.add(mesh)
    }
    return root
  }
}

function addBuilderSurface(builder, geometry, material) {
  let group = builder.parts.get(material)
  if (!group) builder.parts.set(material, (group = []))
  group.push(geometry)
}

function addBuilderQuad(builder, points, material) {
  const geometry = new THREE.BufferGeometry()
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(points.flat(), 3))
  geometry.setIndex([0, 1, 2, 0, 2, 3])
  geometry.computeVertexNormals()
  addBuilderSurface(builder, geometry, material)
}

function makeSeatedDriver(name, seatX, pelvisY, headY, faceZ, shirt, hair) {
  const builder = new VehicleBuilder(name)
  const skin = '#efc59e',
    pants = '#334b50',
    eye = '#3c3432',
    lips = '#9b6256'
  builder.box([0.3, 0.16, 0.31], [seatX, pelvisY - 0.18, faceZ + 0.2], pants)
  builder.ellipsoid([seatX, pelvisY + 0.08, faceZ + 0.14], [0.17, 0.27, 0.14], shirt, [16, 10])
  builder.ellipsoid([seatX, headY, faceZ], [0.105, 0.13, 0.105], skin, [16, 12])
  builder.ellipsoid([seatX, headY + 0.085, faceZ + 0.015], [0.108, 0.061, 0.108], hair, [16, 8])
  for (const side of [-1, 1]) {
    builder.ellipsoid(
      [seatX + side * 0.036, headY - 0.018, faceZ - 0.084],
      [0.012, 0.012, 0.008],
      eye,
      [8, 6]
    )
    builder.tube(
      [seatX + side * 0.105, pelvisY + 0.2, faceZ + 0.13],
      [seatX + side * 0.12, pelvisY + 0.28, faceZ - 0.04],
      0.043,
      shirt,
      8
    )
    builder.tube(
      [seatX + side * 0.12, pelvisY + 0.28, faceZ - 0.04],
      [seatX + side * 0.1, pelvisY + 0.32, faceZ - 0.2],
      0.037,
      skin,
      8
    )
  }
  builder.box([0.036, 0.012, 0.012], [seatX, headY - 0.066, faceZ - 0.091], lips)
  return builder.build()
}

function mergeVehicleGeometry(builder, root, materialNames) {
  const temporary = builder.build()
  const sourceMeshes = [...temporary.children]
  const materials = sourceMeshes.map((node) => {
    const color = '#' + node.material.color.getHexString()
    node.material.name = materialNames.get(color) ?? node.material.name
    if (node.material.name === 'CabinGlass') {
      node.material.transparent = true
      node.material.opacity = 0.34
      node.material.depthWrite = false
      node.material.roughness = 0.18
      node.material.metalness = 0.08
      node.material.side = THREE.DoubleSide
    }
    return node.material
  })
  const geometry = mergeGeometries(
    sourceMeshes.map((node) => node.geometry),
    true
  )
  geometry.computeBoundingSphere()
  const mesh = new THREE.Mesh(geometry, materials)
  mesh.name = 'Geometry'
  mesh.castShadow = true
  mesh.receiveShadow = true
  root.add(mesh)
  for (const node of sourceMeshes) node.geometry.dispose()
}

function makeCar() {
  const builder = new VehicleBuilder('CarStatic')
  const paint = '#f2eee0',
    trim = '#b9b39f',
    glass = '#71969e'
  const rubber = '#1b2226',
    bright = '#afb3a7',
    upholstery = '#48615f'
  const piping = '#c5b897',
    white = '#fff3c8',
    amber = '#eca14d'
  const bodyStations = [
    [-1.976, 0.12, 0.1, 0.68],
    [-1.91, 0.57, 0.25, 0.68],
    [-1.77, 0.72, 0.28, 0.67],
    [-1.55, 0.8, 0.3, 0.65],
    [-0.99, 0.84, 0.29, 0.65],
    [-0.61, 0.873, 0.3, 0.64],
    [-0.12, 0.873, 0.3, 0.64],
    [0.39, 0.873, 0.3, 0.64],
    [0.79, 0.84, 0.29, 0.65],
    [1.22, 0.84, 0.3, 0.65],
    [1.72, 0.78, 0.28, 0.66],
    [1.88, 0.58, 0.23, 0.68],
    [1.965, 0.12, 0.1, 0.7],
  ].map(([z, width, height, center]) => ({ z, width, height, center }))
  builder.loft(bodyStations, paint, 18)

  // The low monocoque, wheel arches, and softened bumpers keep the compact car readable at street distance.
  builder.box([1.52, 0.16, 3.12], [0, 0.47, 0.0], trim)
  builder.roundedBox([1.58, 0.19, 0.18], [0, 0.45, -1.91], bright, 0.075)
  builder.roundedBox([1.58, 0.19, 0.18], [0, 0.45, 1.9], bright, 0.075)
  builder.roundedBox([1.18, 0.14, 1.3], [0, 1.455, 0.0], paint, 0.06)
  builder.box([1.52, 0.1, 0.64], [0, 0.93, -1.17], paint)
  builder.box([1.48, 0.1, 0.55], [0, 0.93, 1.38], paint)
  builder.box([1.51, 0.06, 0.7], [0, 0.67, -0.96], trim)
  builder.box([1.51, 0.06, 0.67], [0, 0.67, 0.98], trim)
  for (const side of [-1, 1]) {
    builder.tube([side * 0.7, 0.73, -0.72], [side * 0.61, 1.39, -0.49], 0.047, trim)
    builder.tube([side * 0.61, 1.39, -0.49], [side * 0.62, 1.39, 0.5], 0.047, trim)
    builder.tube([side * 0.62, 1.39, 0.5], [side * 0.72, 0.76, 0.76], 0.047, trim)
    builder.tube([side * 0.77, 0.75, -0.78], [side * 0.79, 0.74, 0.88], 0.025, bright)
    builder.tube([side * 0.78, 0.71, -0.02], [side * 0.8, 0.71, 0.05], 0.023, bright)
    builder.box([0.035, 0.055, 0.13], [side * 0.806, 0.9, 0.21], bright)
    // Two glazed side windows per side sit inside cream pillars.
    addBuilderQuad(
      builder,
      [
        [side * 0.63, 1.04, -0.44],
        [side * 0.64, 1.04, -0.02],
        [side * 0.565, 1.34, -0.1],
        [side * 0.565, 1.34, -0.42],
      ],
      glass
    )
    addBuilderQuad(
      builder,
      [
        [side * 0.64, 1.04, 0.12],
        [side * 0.635, 1.04, 0.49],
        [side * 0.565, 1.34, 0.43],
        [side * 0.565, 1.34, 0.08],
      ],
      glass
    )
    for (const axle of [-1.28, 1.22]) {
      for (let arc = 0; arc < 12; arc++) {
        const a = (arc * Math.PI) / 12,
          b = ((arc + 1) * Math.PI) / 12
        builder.tube(
          [side * 0.856, 0.33 + 0.355 * Math.sin(a), axle + 0.355 * Math.cos(a)],
          [side * 0.856, 0.33 + 0.355 * Math.sin(b), axle + 0.355 * Math.cos(b)],
          0.025,
          trim
        )
      }
    }
  }
  // Tinted front and rear glass follows the sloped roofline.
  addBuilderQuad(
    builder,
    [
      [-0.56, 0.94, -0.91],
      [0.56, 0.94, -0.91],
      [0.51, 1.38, -0.5],
      [-0.51, 1.38, -0.5],
    ],
    glass
  )
  addBuilderQuad(
    builder,
    [
      [-0.51, 1.38, 0.5],
      [0.51, 1.38, 0.5],
      [0.56, 0.94, 0.86],
      [-0.56, 0.94, 0.86],
    ],
    glass
  )
  // Interior upholstery is visible when the cabin glass fades for a driver.
  builder.box([1.48, 0.09, 1.68], [0, 0.43, -0.04], rubber)
  for (const x of [-0.34, 0.34]) {
    builder.box([0.5, 0.1, 0.5], [x, 0.49, 0.02], upholstery)
    builder.box([0.5, 0.44, 0.12], [x, 0.7, 0.24], upholstery, [0.13, 0, 0])
    builder.box([0.29, 0.18, 0.12], [x, 0.99, 0.25], piping)
  }
  builder.box([1.43, 0.34, 0.13], [0, 0.78, 0.69], upholstery)
  builder.box([1.43, 0.12, 0.27], [0, 0.89, -0.73], rubber)
  builder.box([0.34, 0.12, 0.08], [-0.34, 0.96, -0.65], upholstery)
  for (const x of [-0.41, -0.275]) builder.box([0.09, 0.05, 0.015], [x, 0.98, -0.594], piping)
  builder.tube([-0.34, 0.98, -0.43], [-0.34, 0.91, -0.2], 0.04, bright)
  const steeringWheel = new THREE.TorusGeometry(0.15, 0.018, 8, 24)
  steeringWheel.rotateX(Math.PI / 2)
  builder.add(steeringWheel, rubber, [-0.34, 0.98, -0.2])
  for (let i = 0; i < 3; i++) {
    const angle = (i * Math.PI * 2) / 3
    builder.tube(
      [-0.34, 0.98, -0.2],
      [-0.34 + Math.cos(angle) * 0.13, 0.98 + Math.sin(angle) * 0.13, -0.2],
      0.018,
      bright
    )
  }
  // Headlamps, turn signals, grille and door details are static material batches.
  for (const side of [-1, 1]) {
    builder.ellipsoid([side * 0.585, 0.71, -1.946], [0.172, 0.103, 0.048], bright, [20, 12])
    builder.ellipsoid([side * 0.585, 0.71, -1.987], [0.137, 0.048, 0.022], white, [20, 12])
    builder.box([0.27, 0.06, 0.04], [side * 0.576, 0.482, -1.943], amber)
    builder.box([0.42, 0.14, 0.055], [side * 0.586, 0.705, 1.91], rubber)
    builder.box([0.1, 0.13, 0.06], [side * 0.719, 0.721, 1.964], amber)
    builder.box([0.31, 0.02, 0.035], [side * 0.586, 0.644, 1.96], bright)
    builder.box([0.062, 0.08, 0.11], [side * 0.47, 1.548, -0.26], rubber)
    builder.box([0.062, 0.08, 0.11], [side * 0.47, 1.548, 0.38], rubber)
    builder.tube([side * 0.47, 1.59, -0.4], [side * 0.47, 1.59, 0.51], 0.033, bright)
  }
  for (const z of [-0.26, 0.38]) builder.tube([-0.47, 1.58, z], [0.47, 1.58, z], 0.025, bright)
  builder.box([0.74, 0.164, 0.055], [0, 0.643, -1.965], rubber)
  for (let rib = 0; rib < 4; rib++)
    builder.box([0.703, 0.012, 0.012], [0, 0.588 + 0.037 * rib, -1.998], bright)
  builder.box([1.61, 0.092, 0.133], [0, 0.411, -1.946], bright)
  builder.box([1.61, 0.092, 0.133], [0, 0.411, 1.95], bright)
  builder.box([0.38, 0.137, 0.052], [0, 0.68, 1.977], trim)
  builder.box([0.22, 0.029, 0.071], [0, 0.835, 1.904], bright)

  // GLTF stores the static shell in one node with material surfaces, preserving the tintable body slots.
  const root = new THREE.Group()
  root.name = 'CarBody'
  const materialNames = new Map([
    [paint, 'BodyPaint'],
    [trim, 'BodyTrim'],
    [glass, 'CabinGlass'],
    [rubber, 'CabinLining'],
    [bright, 'SatinMetal'],
    [upholstery, 'Upholstery'],
    [piping, 'SeatPiping'],
    [white, 'HeadlampGlass'],
    [amber, 'SignalAmber'],
  ])
  mergeVehicleGeometry(builder, root, materialNames)
  root.add(makeSeatedDriver('TrafficDriver', -0.34, 0.76, 1.14, -0.02, '#d5a574', '#493932'))

  const tireMaterial = new THREE.MeshStandardMaterial({
    name: 'RoadRubber',
    color: '#1b2226',
    roughness: 0.83,
  })
  const rimMaterial = new THREE.MeshStandardMaterial({
    name: 'WheelMetal',
    color: '#afb3a7',
    roughness: 0.31,
    metalness: 0.48,
  })
  const hubMaterial = new THREE.MeshStandardMaterial({
    name: 'WheelHub',
    color: '#d9d5c6',
    roughness: 0.32,
    metalness: 0.38,
  })
  for (const side of [-1, 1])
    for (const axle of [-1.28, 1.22]) {
      const front = axle < 0
      const prefix = front ? 'Front' : 'Rear'
      const sideName = side < 0 ? 'Left' : 'Right'
      const steer = new THREE.Group()
      if (front) {
        steer.name = `Steer${sideName}`
        root.add(steer)
      }
      const mount = front ? steer : root
      const wheel = new THREE.Group()
      wheel.name = `Roll${prefix}${sideName}`
      wheel.position.set(side * 0.8, 0.333, axle)
      mount.add(wheel)
      const rotateCylinder = (geometry) => {
        geometry.rotateZ(Math.PI * 0.5)
        return geometry
      }
      const tire = new THREE.Mesh(
        rotateCylinder(new THREE.CylinderGeometry(0.33, 0.33, 0.24, 24, 1)),
        tireMaterial
      )
      tire.name = `${prefix}${sideName}Tire`
      wheel.add(tire)
      const rim = new THREE.Mesh(
        rotateCylinder(new THREE.CylinderGeometry(0.234, 0.234, 0.035, 24, 1)),
        rimMaterial
      )
      rim.position.x = side * 0.135
      wheel.add(rim)
      const hub = new THREE.Mesh(
        rotateCylinder(new THREE.CylinderGeometry(0.076, 0.076, 0.021, 16, 1)),
        hubMaterial
      )
      hub.position.x = side * 0.158
      wheel.add(hub)
      for (let spoke = 0; spoke < 5; spoke++) {
        const angle = (spoke * Math.PI * 2) / 5
        const bar = new THREE.Mesh(new THREE.BoxGeometry(0.018, 0.12, 0.033), rimMaterial)
        bar.position.set(side * 0.161, Math.cos(angle) * 0.11, Math.sin(angle) * 0.11)
        bar.rotation.x = angle
        wheel.add(bar)
      }
    }
  const tailMaterial = new THREE.MeshStandardMaterial({
    name: 'TailLamp',
    color: '#ac443d',
    roughness: 0.39,
  })
  for (const side of [-1, 1]) {
    const brakeGeometry = new THREE.BoxGeometry(0.223, 0.095, 0.04)
    const brake = new THREE.Mesh(brakeGeometry, tailMaterial)
    brake.name = `Brake${side < 0 ? 'Left' : 'Right'}`
    brake.position.set(side * 0.555, 0.724, 1.983)
    root.add(brake)
  }
  return root
}

await mkdir(outputDirectory, { recursive: true })
const binary = await new GLTFExporter().parseAsync(makeCar(), {
  binary: true,
  onlyVisible: true,
  trs: true,
})
await writeFile(path.join(outputDirectory, 'car.glb'), Buffer.from(binary))
