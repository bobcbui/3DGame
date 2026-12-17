import * as T from 'three/webgpu'
import { cover, radius } from '../shared/field.mjs'

export function valley(w) {
  let seed = 719
  const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const shapes = {
    box: new T.BoxGeometry(),
    crown: new T.IcosahedronGeometry(1, 1),
    hill: new T.SphereGeometry(1, 28, 16),
    spire: new T.CylinderGeometry(0.6, 1, 1, 16),
    roof: new T.CylinderGeometry(0, 1, 1, 4),
  }
  const batches = new Map()
  const dummy = new T.Object3D()
  function stamp(kind, color, x, y, z, a, b, c, yaw = 0, roll = 0) {
    dummy.position.set(x, y, z)
    dummy.scale.set(a, b, c)
    dummy.rotation.set(0, yaw, roll)
    dummy.updateMatrix()
    if (!batches.has(kind)) batches.set(kind, [])
    batches.get(kind).push([dummy.matrix.clone(), new T.Color(color)])
  }
  const box = (...params) => stamp('box', ...params)
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 1536
  const ctx = canvas.getContext('2d')
  ctx.scale(9.6, 9.6)
  ctx.translate(80, 80)
  ctx.fillStyle = '#9cb658'
  ctx.fillRect(-80, -80, 160, 160)
  for (let i = 0; i < 390; i++) {
    ctx.fillStyle = ['#8aaa51', '#b7c55a', '#73984b', '#cad96e'][i % 4] + '65'
    ctx.beginPath()
    ctx.ellipse(
      random() * 160 - 80,
      random() * 160 - 80,
      random() * 15,
      random() * 7,
      -0.22,
      0,
      Math.PI * 2
    )
    ctx.fill()
  }
  for (const x of [-17, 0, 17]) {
    for (const [color, width] of [
      ['#b3b470', 10],
      ['#d6b87b', 8],
      ['#e1c58d', 5.4],
    ]) {
      ctx.strokeStyle = color
      ctx.lineWidth = width
      ctx.beginPath()
      ctx.moveTo(x, -80)
      ctx.bezierCurveTo(x, -34, x * 0.36, -25, x * 0.25, 0)
      ctx.bezierCurveTo(x * 0.36, 25, x, 34, x, 80)
      ctx.stroke()
    }
  }
  ctx.fillStyle = '#d0b37d'
  ctx.beginPath()
  ctx.arc(0, 0, 13, 0, Math.PI * 2)
  ctx.fill()
  for (let i = 0; i < 45000; i++) {
    ctx.fillStyle = i % 2 ? '#fffcc430' : '#60513429'
    ctx.fillRect(random() * 160 - 80, random() * 160 - 80, random() * 0.56, 0.16)
  }
  ctx.setLineDash([2, 1.4])
  ctx.lineWidth = 0.34
  ctx.strokeStyle = '#ffe596'
  ctx.strokeRect(-55, -68, 110, 136)
  const map = new T.CanvasTexture(canvas)
  map.colorSpace = T.SRGBColorSpace
  map.anisotropy = 4
  const floor = new T.Mesh(new T.PlaneGeometry(160, 160), new T.MeshLambertMaterial({ map }))
  floor.rotation.x = -Math.PI / 2
  w.scene.add(floor)
  const ring = new T.Mesh(
    new T.RingGeometry(radius - 0.35, radius, 96),
    new T.MeshBasicMaterial({ color: 0xffdb73 })
  )
  ring.rotation.x = -Math.PI / 2
  ring.position.y = 0.06
  w.scene.add(ring)
  w.buildings = cover
  for (const row of cover) {
    const [x, y, z, a, h, b] = row
    w.physics.box(...row)
    box(0x828170, x, 0.16, z, a + 0.38, 0.32, b + 0.38)
    if (h < 4) {
      box(0x928979, x, y, z, a, h, b)
      for (let k = 0; k < 3; k++) {
        const n = Math.ceil(a / 2.5)
        for (let j = 0; j < n; j++)
          box(
            [0xbeb29b, 0xaba597, 0xcac0a4][(k + j) % 3],
            x - a / 2 + ((j + 0.5) * a) / n,
            0.51 + 0.94 * k,
            z,
            a / n - 0.05,
            0.88,
            b + 0.16
          )
      }
      for (const side of [-1, 1]) {
        box(0x4c5350, x, 1.4, z + side * (b / 2 + 0.1), 1.6, 1.15, 0.06)
        for (const dir of [-1, 1])
          box(0xffce59, x + dir * 0.29, 1.44, z + side * (b / 2 + 0.14), 0.29, 0.86, 0.07, 0, dir * 0.68)
      }
    } else {
      box(0xe2caa1, x, y, z, a, h, b)
      for (const side of [-1, 1]) {
        for (const lane of [-1, 1]) {
          const facade = z + side * (b / 2 + 0.17)
          for (const k of [-1, 1]) {
            box(0x47655d, x + lane * 2 + k * 0.82, 3.7, facade, 0.38, 1.87, 0.13)
            box(0x824a32, x + lane * 2, 3.7 + k, facade, 2.1, 0.11, 0.22)
          }
          box(0xffda99, x + lane * 2, 3.7, facade, 1.3, 0.08, 0.1)
          box(0xffda99, x + lane * 2, 3.7, facade, 0.08, 1.83, 0.1)
          box(0x47607a, x + lane * 2, 3.7, z + side * (b / 2 + 0.05), 1.25, 1.86, 0.13)
          box(0x764934, x + lane * 2, 2.72, z + side * (b / 2 + 0.1), 1.69, 0.18, 0.28)
          box(0x614537, x + (side * a) / 2, 3, z + lane * (b / 2 - 0.18), 0.36, 6, 0.39)
        }
        box(0x82472f, x, 5.68, z + (side * b) / 2, a + 0.8, 0.27, 0.51)
        for (let k = 0; k < 7; k++) {
          box(0x7b4832, x + (a * (k - 3)) / 7, 5.8, z + side * (b / 2 + 0.26), 0.2, 0.4, 0.66)
          box(0xb7a68c, x + (a * (k - 3)) / 7, 0.42, z + (side * b) / 2, a / 7 - 0.06, 0.74, 0.35)
        }
        box(0xa05438, x, 3.24, z + side * (b / 2 + 0.4), 2.7, 0.2, 1.1)
        box(0x725347, x, 1.55, z + (side * b) / 2, 1.9, 3.1, 0.19)
      }
      stamp('roof', 0xad5837, x, 7.63, z, (a + 1) * 0.707, 3.45, (b + 1) * 0.707, Math.PI / 4)
      for (const s of [-1, 1]) {
        const px = x + s * (a / 2 - 0.33),
          pz = z + s * (b / 2 + 0.35)
        stamp('spire', 0x674936, px, 2, pz, 0.27, 4, 0.27)
        stamp('crown', 0x416935, px, 4.65, pz, 1.55, 4.5, 1.47)
        stamp('crown', 0x759538, px - 0.19, 5.75, pz - 0.28, 1.37, 3.63, 1.28)
        for (let j = 0; j < 5; j++)
          stamp('crown', j % 2 ? 0x9aa83c : 0x658536, px - s * j * 0.63, 0.66, pz, 0.8, 0.9, 0.81)
      }
      box(0x895642, x + 2, 7.4, z + 1, 0.9, 3.5, 0.86)
    }
    box(0x788546, x + 0.46, 0.025, z + 0.59, a + 0.97, 0.035, b + 1.28)
  }
  for (let i = 0; i < 86; i++) {
    const t = i * 2.4,
      r = 108 + random() * 69
    stamp(
      'hill',
      r > 130 ? 0x7896b6 : 0x68946d,
      r * Math.sin(t),
      -6,
      r * Math.cos(t),
      27 + random() * 21,
      12 + random() * r * 0.29,
      30
    )
  }
  for (let i = 0; i < 250; i++) {
    const x = (random() - 0.5) * 178,
      z = (random() - 0.5) * 180
    if (Math.abs(x) < 58 && Math.abs(z) < 71) continue
    const h = 4 + random() * 9
    stamp('spire', 0x745438, x, h * 0.24, z, 0.49, h / 2, 0.49)
    stamp(
      'crown',
      [0x436b47, 0x789d3d, 0x316952, 0xbac044][i % 4],
      x,
      h * 0.7,
      z,
      h * 0.22,
      h * 0.65,
      h * 0.22
    )
  }
  for (let i = 0; i < 4600; i++) {
    const x = random() * 110 - 55,
      z = random() * 136 - 68
    if (Math.abs(x) < 20 || Math.abs(z) < 5) continue
    stamp(
      'box',
      i % 3 ? 0x94b347 : 0xc4cd57,
      x,
      0.12,
      z,
      0.1,
      random() * 0.49 + 0.17,
      0.09,
      random(),
      random() - 0.5
    )
  }
  for (const s of [-1, 1]) {
    const x = 22 * s,
      z = -76 * s
    stamp('spire', 0xffe7bc, x, 8, z, 4.6, 16, 4.6)
    stamp('roof', 0xa75539, x, 18, z, 4.68, 5.4, 4.68, Math.PI / 4)
    const rotor = new T.Group()
    rotor.position.set(x, 14, z + s * 4)
    for (let j = 0; j < 4; j++) {
      const blade = new T.Group()
      blade.rotation.z = (j * Math.PI) / 2
      const arm = new T.Mesh(
        new T.BoxGeometry(0.33, 11, 0.34),
        new T.MeshLambertMaterial({ color: 0x764735 })
      )
      arm.position.y = 5
      const sail = new T.Mesh(
        new T.BoxGeometry(1.65, 7.7, 0.17),
        new T.MeshLambertMaterial({ color: 0xfff6d1 })
      )
      sail.position.set(0.9, 6.2, 0)
      blade.add(arm, sail)
      rotor.add(blade)
    }
    w.scene.add(rotor)
    w.ticks.push((t) => (rotor.rotation.z = t * 0.25))
  }
  for (const [kind, rows] of batches) {
    const mesh = new T.InstancedMesh(
      shapes[kind],
      new T.MeshLambertMaterial({ flatShading: kind === 'crown' }),
      rows.length
    )
    rows.forEach(([matrix, color], i) => {
      mesh.setMatrixAt(i, matrix)
      mesh.setColorAt(i, color)
    })
    w.scene.add(mesh)
  }
  w.scene.fog = new T.FogExp2(0xb4def5, 0.0065)
  return ring
}
