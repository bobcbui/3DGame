import * as T from 'three/webgpu'
import { reflector, color, vec2, sin, positionWorld, screenUV, time } from 'three/tsl'
import { geometry } from '@niumaverse/engine/assets/assets.js'

export function wetRoad(world, mesh, y, gain) {
  // Reduced-resolution planar reflections stay in the same WebGPU render graph.
  const mirror = reflector({ resolutionScale: 0.36, bounces: false })
  mirror.target.rotation.x = -Math.PI / 2
  mirror.target.position.y = y
  world.scene.add(mirror.target)
  const ripple = sin(positionWorld.z.mul(74).add(time))
    .mul(0.002)
    .add(sin(positionWorld.x.mul(19).add(positionWorld.z.mul(34))).mul(0.003))
  mirror.uvNode = screenUV.flipX().add(vec2(ripple.mul(0.35), ripple))
  const mat = new T.MeshBasicNodeMaterial({ side: T.DoubleSide })
  mat.colorNode = color(0x101933).add(mirror.rgb.mul(gain))
  mesh.material.dispose()
  mesh.material = mat
  world.clean.push(() => mirror.dispose())
}

function ink(g, a, b, day) {
  const tint = a.read(b.tint),
    light = a.read(b.light),
    surface = a.read(b.properties)
  const rgb = new Float32Array(tint.length * 0.75)
  const normals = g.attributes.normal.array,
    paint = []
  for (let k = 0, j = 0; k < tint.length; k += 4, j += 3) {
    const power = surface[k + 1] * 16
    const metal = surface[k + 3] * 255
    const sky = 0.5 + 0.5 * normals[j + 1]
    if (metal > 0.5 && metal < 1.5) paint.push(j)
    for (let c = 0; c < 3; c++) {
      const albedo = b.uv ? 1 : Math.pow(tint[k + c], 2.2)
      const lit = day ? 0.84 : 0.07 + (0.24 + c * 0.12) * sky * sky + light[k + c] ** 2 * 6.7
      rgb[j + c] = albedo * (power > 0.001 ? Math.min(power, 2.25) : lit)
      if (metal > 1.5 && metal < 2.5) rgb[j + c] += 0.045
    }
  }
  g.setAttribute('color', new T.BufferAttribute(rgb, 3))
  return paint
}

export async function street(world, a, day) {
  const { scene, physics } = world
  const { meta } = a,
    groups = {},
    panels = [],
    paints = []
  for (const b of meta.meshes) {
    if (day && b.group !== meta.train && !/^DRIFT\.0[012]$/.test(b.group)) continue
    let group = groups[b.group]
    if (!group) {
      group = groups[b.group] = new T.Group()
      scene.add(group)
      const entity = meta.entities[b.group]
      if (entity) {
        group.position.fromArray(entity.tr)
        group.quaternion.fromArray(entity.rot)
      }
    }
    const g = geometry(a, b.position, b.normal, b.index, b.uv)
    const indices = ink(g, a, b, day)
    const mat = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })
    if (b.uv) {
      panels.push(
        a.tile(b.ix).then((tile) => {
          mat.map = tile
        })
      )
      mat.alphaTest = 0.32
      mat.polygonOffset = true
      mat.polygonOffsetFactor = -1
      mat.polygonOffsetUnits = -1
    } else if (b.group === 'Kestrel') paints.push([g.attributes.color, indices])
    const obj = new T.Mesh(g, mat)
    group.add(obj)
    if (b.group === 'Ground') wetRoad(world, obj, 0, 0.19)
  }
  await Promise.all(panels)
  const train = groups[meta.train]
  const flights = meta.flights.filter(([id]) => groups[id])
  if (day) {
    train.position.set(10.7, 12.67, -51.4)
    const dial = await a.tile(57)
    const logo = new T.Group()
    logo.position.set(0, 23.6, -53.2)
    scene.add(logo)
    for (const r of [5.4, 6.15]) {
      logo.add(
        new T.Mesh(new T.TorusGeometry(r, 0.115, 8, 80), new T.MeshBasicMaterial({ color: 0x46fbff }))
      )
    }
    const plate = new T.Mesh(
      new T.CircleGeometry(6.12, 64),
      new T.MeshBasicMaterial({ color: 0x081939, side: T.DoubleSide })
    )
    plate.position.z = -0.11
    logo.add(plate)
    const number = new T.Mesh(
      new T.PlaneGeometry(7.7, 8),
      new T.MeshBasicMaterial({ map: dial, alphaTest: 0.45 })
    )
    number.geometry.attributes.uv.array.set([0, 0, 1, 0, 0, 1, 1, 1])
    logo.add(number)
  } else {
    physics.insert(a.read(meta.walls))
    physics.box(-1.38, 0.65, 4.55, 2.05, 1.3, 4.97, -0.541)
    for (const s of [-1, 1])
      for (const [z, d] of [
        [-46.5, 55],
        [13, 38],
      ])
        physics.box(s * 23.5, 3, z, 23, 8, d)
    let index = 0
    function repaint() {
      const color = new T.Color([0xffaf07, 0xff264b, 0xf0f3ff, 0x089bff, 0xa84dfa][index++ % 5])
      for (const [buffer, ids] of paints) {
        for (const i of ids) buffer.setXYZ(i / 3, color.r, color.g, color.b)
        buffer.needsUpdate = true
      }
    }
    repaint()
    world.interact = () => {
      if (world.near(-1.4, 4.55, 4)) repaint()
    }
    world.prompt = () => (world.near(-1.4, 4.55, 4) ? 'E   切换夜隼车漆' : '前往街口，靠近黄色跑车换色')
    world.spawn(0.94, 10.25)
    world.markers = [{ x: -1.38, z: 4.55, name: '夜隼' }]
    world.rain = true
  }
  let trafficTime = 0
  world.ticks.push((_time, dt) => {
    if (!world.freezeTraffic) trafficTime += dt
    const t = trafficTime
    train.position.x = day ? 10.7 + 31.5 * Math.sin(t * 0.24) : -0.728 + 23.96 * Math.sin(t * 0.249)
    flights.forEach(([id, p, , , v, h], i) => {
      const f = groups[id],
        k = 6.43 * Math.sin(t * 0.178),
        theta = t * 0.25 + i * 2.0944
      if (day)
        f.position.set(6.3 * Math.sin(theta), 17 + i * 2 + 0.55 * Math.sin(t), -24 + 16 * Math.cos(theta))
      else f.position.set(p[0] + v[0] * k, p[2] + v[2] * k + h * Math.sin(t * 0.988), -p[1] - v[1] * k)
    })
    if (!day) {
      groups['CAB.03'].position.set(((25.229 + t * 6.68) % 84) - 42, 0, -9.71)
      groups['CAB.04'].position.set(42 - ((25.8 + t * 5.348) % 84), 0, -13.21)
    }
  })
}
