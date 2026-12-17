import * as T from 'three/webgpu'
import {
  color,
  vec3,
  float,
  texture,
  positionGeometry,
  normalView,
  mix,
  smoothstep,
  sin,
  cos,
  min,
  max,
  abs,
  fract,
  length,
  vec2,
} from 'three/tsl'
const loader = new T.TextureLoader()
const textures = new Map()
function image(id) {
  if (!textures.has(id)) {
    textures.set(
      id,
      loader.loadAsync('./data/textures/characters/' + id).then((map) => {
        map.flipY = false
        map.colorSpace = T.SRGBColorSpace
        map.anisotropy = 4
        return map
      })
    )
  }
  return textures.get(id)
}

// Pattern coordinates follow bind-space vertices so the edges remain attached during animation.
function coast(p, skin, marks) {
  const [hips, neck, ankle] = marks
  const h = p.y.sub(hips),
    x = p.x.abs()
  const neckline = float(neck - hips - 0.168)
    .add(
      smoothstep(-0.05, 0.045, p.z)
        .oneMinus()
        .mul(smoothstep(0, 0.059, x).mul(0.026).add(0.032))
    )
    .sub(smoothstep(0.088, 0.125, x).mul(0.055))
  const strap = float(0.014).sub(abs(x.sub(float(0.087).sub(smoothstep(0.3, 0.41, h).mul(0.011)))))
  const bodice = min(
    neckline.sub(h),
    float(0.142)
      .sub(smoothstep(0.218, 0.299, h).mul(0.024))
      .sub(x)
  )
  const edge = min(h.sub(0.164).sub(cos(x.mul(161)).mul(0.005)), max(bodice, strap))
  const pink = color(0xff679e),
    rose = color(0xb52857),
    pearl = color(0xfff0dd)
  const dots = smoothstep(
    0.06,
    0.12,
    length(fract(vec2(p.x.add(p.z.mul(0.43)), h).div(0.037)).sub(0.5))
  ).oneMinus()
  let top = mix(pink, rose, smoothstep(0.084, 0.137, x).mul(0.49))
  top = mix(top, pearl, max(dots.mul(0.64), smoothstep(0.002, 0.005, edge).oneMinus()))
  const q = vec2(p.x, h.sub(0.245)),
    flower = length(q)
      .sub(0.017)
      .sub(cos(q.y.atan(q.x.add(0.00001)).mul(5)).mul(0.004))
  top = mix(
    top,
    pearl,
    smoothstep(0.0, 0.002, flower)
      .oneMinus()
      .mul(smoothstep(-0.05, -0.03, p.z).oneMinus())
  )
  let base = mix(skin, top, smoothstep(-0.001, 0.001, edge))
  const belt = float(0.048)
    .add(smoothstep(0.012, 0.132, x).mul(0.017))
    .sub(h)
  const seam = h.add(0.118).sub(smoothstep(0.027, 0.159, x).mul(0.11))
  const lace = belt.sub(0.023).sub(cos(x.mul(161)).mul(0.005))
  const trim = min(min(belt, seam), abs(lace))
  const blue = mix(color(0x1b5bca), color(0x0e3485), smoothstep(0.048, 0.153, belt))
  base = mix(
    base,
    mix(blue, pearl, max(dots.mul(0.48), smoothstep(0.002, 0.005, trim).oneMinus())),
    smoothstep(-0.001, 0.001, min(belt, seam))
  )
  const foot = float(ankle + 0.009).sub(smoothstep(0.02, 0.1, p.z.negate()).mul(0.053))
  return mix(
    base,
    mix(pearl, pink, smoothstep(0.022, 0.025, p.y)),
    smoothstep(-0.001, 0.001, foot.sub(p.y))
  )
}
// Ink, cuffs and seams are defined in garment space and move with the skinned mesh.
function fabric(part, base, p) {
  const x = abs(p.x),
    h = p.y.sub(part.hip),
    front = smoothstep(-0.07, -0.045, p.z).oneMinus()
  const ink = color(0x1a2d44),
    ivory = color(0xe3dac1),
    apricot = color(0xe4652b)
  const line = (d, width) => smoothstep(width, width + 0.002, abs(d)).oneMinus()
  if (part.print === 1) {
    const sleeve = x.sub(0.461)
    base = mix(
      base,
      base.mul(vec3(0.56, 0.43, 0.39)),
      max(line(sleeve, 0.026), smoothstep(0.515, 0.517, x))
    )
    base = mix(base, ivory, line(sleeve, 0.013).mul(0.81))
    const q = vec2(p.x, h.sub(0.2)),
      r = length(q)
    const ridge = max(
      float(0.027).sub(abs(q.x.add(0.016))),
      float(0.015).sub(abs(q.x.sub(0.026)).mul(0.86))
    )
    let paint = mix(ivory, apricot, smoothstep(-0.045, 0.025, q.y))
    paint = mix(paint, mix(ink, ivory, 0.29), smoothstep(0, 0.002, ridge.sub(q.y)))
    paint = mix(paint, ink, smoothstep(0.006, 0.008, q.y.negate().sub(abs(q.x.sub(0.012)).mul(0.48))))
    paint = mix(paint, ivory, line(q.y.add(0.036).add(sin(q.x.mul(135)).mul(0.004)), 0.002))
    paint = mix(paint, ink, line(r.sub(0.061), 0.0025))
    return mix(base, paint, smoothstep(0.061, 0.064, r).oneMinus().mul(front))
  }
  if (part.print === 2) {
    const yoke = h.sub(0.293).sub(x.mul(0.22)),
      stripe = abs(x.sub(0.443))
    const q = abs(vec2(p.x.sub(0.062), h.sub(0.236))),
      r = length(q)
    const badge = max(line(r.sub(0.023), 0.002), line(min(q.x, q.y).add(max(q.x, q.y).mul(0.36)), 0.008))
    const buttons = line(x, 0.004).mul(line(fract(h.add(0.015).mul(16)).sub(0.5), 0.067))
    const panel = max(
      smoothstep(0, 0.002, yoke).mul(line(x, 0.18)),
      max(line(stripe, 0.033), smoothstep(0.504, 0.506, x))
    )
    base = mix(base, ink, max(panel.mul(0.77), line(x, 0.009).mul(front).mul(0.65)))
    base = mix(
      base,
      ivory,
      max(
        max(line(yoke.add(0.009), 0.003).mul(line(x, 0.18)), line(stripe.sub(0.015), 0.004)),
        max(badge, buttons).mul(front)
      )
    )
    return mix(base, apricot, line(r, 0.006).mul(front))
  }
  const trim = color('#' + part.accent)
  switch (part.design) {
    case 1:
      return mix(base, trim, line(fract(h.mul(15).add(0.12)).sub(0.5), 0.13).mul(0.84))
    case 2: {
      const patch = line(length(vec2(p.x.sub(0.065), h.sub(0.23))), 0.023).mul(front)
      const cuff = max(line(x.sub(0.465), 0.009), line(x.sub(0.48), 0.002))
      return mix(base.mul(smoothstep(0.18, 0.2, x).mul(-0.26).add(1)), trim, max(patch, cuff).mul(0.8))
    }
    case 3: {
      const edge = x.sub(0.064).sub(h.sub(0.22).mul(0.32))
      const facing = front.mul(smoothstep(0.04, 0.07, h))
      base = base.mul(smoothstep(-0.006, 0.004, edge).oneMinus().mul(facing).mul(-0.19).add(1))
      return mix(base, trim, max(line(edge, 0.002).mul(facing), line(x.sub(0.465), 0.004)).mul(0.72))
    }
    case 4: {
      const ribs = cos(p.x.mul(220)).mul(-0.065).add(0.935)
      const cable = sin(p.x.mul(53).add(sin(h.mul(47)).mul(0.9)))
      return mix(base.mul(ribs), trim, line(cable, 0.17).mul(0.23))
    }
    case 5: {
      const q = fract(vec2(p.x.mul(14).add(h.mul(13).floor().mul(0.43)), h.mul(13))).sub(0.5)
      const edge = length(q).sub(cos(q.y.atan(q.x.add(0.0001)).mul(5)).mul(0.085))
      return mix(base, trim, smoothstep(0.22, 0.265, edge).oneMinus().mul(0.83)).mul(
        line(length(q), 0.07).mul(-0.35).add(1)
      )
    }
    case 6: {
      const buttons = line(length(vec2(x, fract(h.add(0.012).mul(13)).div(13).sub(0.038))), 0.004)
      const lapel = line(x.sub(0.061).sub(h.sub(0.2).mul(0.36)), 0.002).mul(smoothstep(0.13, 0.2, h))
      return mix(
        base,
        trim,
        max(max(line(x, 0.002).mul(0.45), buttons), lapel)
          .mul(front)
          .mul(0.85)
      )
    }
    case 7: {
      const wave = h.sub(0.125).sub(sin(p.x.mul(36)).mul(0.014))
      const stripe = max(line(wave, 0.007), line(wave.add(0.021), 0.002))
      base = mix(base, trim, max(stripe, smoothstep(0.16, 0.17, x).mul(0.72)))
      return mix(base, vec3(0.046, 0.3, 0.52), smoothstep(-0.036, -0.032, wave).oneMinus().mul(0.8))
    }
  }
  return base
}
export async function material(part, c, db, light) {
  const role = part.role
  const eyes = db.paintings[c.studio_eye]
  const id = role.includes('EyeIris')
    ? eyes.iris
    : role.includes('FaceEyeline')
      ? eyes.line
      : role.includes('EyeHighlight')
        ? eyes.highlight
        : part.tex
  const map = id && !part.swim ? await image(id) : null
  const mat = new T.MeshBasicNodeMaterial({ side: T.DoubleSide })
  const tex = map ? texture(map) : null
  const skin = color(c.skin_color),
    p = positionGeometry
  let base = tex ? tex.rgb : vec3(1)
  if (part.swim) base = coast(p, skin.mul(vec3(0.91, 0.8, 0.76)), part.swim)
  else if (role.includes('HAIR')) {
    const tone = tex ? smoothstep(0.04, 0.91, tex.g) : float(0.65)
    const band = smoothstep(0.7, 0.95, cos(p.y.mul(37).add(p.x.mul(3.5))))
    base = color(c.hair_color).mul(tone.mul(0.42).add(0.57)).add(band.mul(0.05))
  } else if (role.includes('FaceBrow')) base = color(c.hair_color).mul(0.46)
  else if (role.includes('EyeIris')) base = base.mul(color(c.eye_color)).mul(1.6)
  else if (role.includes('EyeHighlight') && !eyes.highlight) mat.visible = false
  else if (role.includes('SKIN') || role === 'skin') {
    const factor = new T.Color(c.skin_color)
    const ref = new T.Color('#f9dacb')
    base = base.mul(vec3(factor.r / ref.r, factor.g / ref.g, factor.b / ref.b))
  } else if (part.dye) base = color('#' + part.dye).mul(tex.g.mul(0.58).add(0.61))
  else if (part.tint) base = base.mul(color('#' + part.tint))
  if (part.cloth) {
    const { design, hip, trim } = part.cloth
    const band = (x, w) => smoothstep(w, w + 0.003, x.abs()).oneMinus()
    const stripe =
      design < 3
        ? max(band(p.x, 0.005), band(p.y.sub(hip + 0.082), 0.009))
        : design < 6
          ? max(band(p.y.sub(hip + 0.029), 0.008), band(p.y.sub(0.17), 0.012))
          : band(p.y.sub(0.055), 0.008)
    base = mix(base, color('#' + trim), stripe.mul(0.86))
  }
  if (part.design || part.print) base = fabric(part, base, p)
  if (map) {
    mat.opacityNode = tex.a
    mat.alphaTest = role.includes('HAIR') ? 0.44 : 0.32
  }
  const soft = smoothstep(-0.06, 0.36, normalView.dot(vec3(0.41, 0.76, 0.37)))
  const shade = role.includes('Face') ? soft.mul(0.1).add(0.9) : soft.mul(0.24).add(0.76)
  mat.colorNode = base.mul(shade).mul(light)
  return mat
}
