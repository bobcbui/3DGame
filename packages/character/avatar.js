import * as T from 'three/webgpu'
import { uniform } from 'three/tsl'
import { archive, geometry } from '@niumaverse/engine/assets/assets.js'
import { groundMotion } from './locomotion.js'
import { fitReward } from './garment.js'
import { material } from './materials.js'
import { selected } from './record.js'

const cache = new Map()
function rig(gender) {
  if (!cache.has(gender))
    cache.set(
      gender,
      archive('rigs/' + gender + '.rig').catch((e) => {
        cache.delete(gender)
        throw e
      })
    )
  return cache.get(gender)
}
// The archive stores global poses as three basis vectors and a translation.
function unpack(matrix, data, offset = 0, next = offset, mix = 0, blend = 1) {
  const m = matrix.elements
  for (let j = 0; j < 12; j++) {
    const slot = j + Math.floor(j / 3)
    const a = data[offset + j],
      b = data[next + j]
    m[slot] += (a + (b - a) * mix - m[slot]) * blend
  }
  return matrix
}
export function poseSampler(bones) {
  return function sample(clip, pos, blend, arm = false) {
    const frame = Math.floor(pos),
      next = (frame + 1) % clip.frames,
      stride = bones.length * 12
    for (let i = 0; i < bones.length; i++) {
      if (arm === true && !bones[i].name.startsWith('J_Bip_R_')) continue
      if (arm && /Leg|Foot|Toe/.test(bones[i].name)) continue
      unpack(
        bones[i].matrix,
        clip.data,
        frame * stride + i * 12,
        next * stride + i * 12,
        pos - frame,
        blend
      )
      bones[i].matrixWorldNeedsUpdate = true
    }
  }
}
// Studio set pieces and standalone rewards use different material tags.
// Residents combine both sources and need a single skin for the entire rig.
export function clothingParts(cfg, body, c) {
  const full = body.outfits[selected(cfg, c, 'outfits')]
  if (full) return full
  const slots = ['top', 'pants', 'shoes'].filter((k) => c.wardrobe[k])
  if (slots.length === 1) return body.singles[c.wardrobe[slots[0]]]
  const result = []
  for (const key of slots) {
    const id = c.wardrobe[key]
    const single = body.singles[id]
    const parts = single ?? body.outfits[cfg.outfits.findIndex(([, set]) => set[key] === id)]
    if (key === 'top')
      result.push(...parts.filter((p) => p.role === 'skin' || p.role === 'VRoid_Body_SKIN'))
    result.push(...parts.filter((p) => (single ? p.cloth : p.role === key)))
  }
  return result
}
export async function avatar(db, c, spatial) {
  const a = await rig(c.gender),
    d = a.meta,
    cfg = db[c.gender]
  const body = d.bodies[c.body_proportions]
  const light = uniform(new T.Vector3(1, 1, 1))
  const group = new T.Group()
  group.scale.setScalar(body.scale)
  const bones = d.names.map((name) => {
    const bone = new T.Bone()
    bone.matrixAutoUpdate = false
    bone.name = name
    group.add(bone)
    return bone
  })
  function binding(bind) {
    const data = a.read(bind.inverse)
    return new T.Skeleton(
      bind.bones.map((i) => bones[i]),
      bind.bones.map((_, i) => unpack(new T.Matrix4(), data, i * 12))
    )
  }
  const skin = binding(body.skin),
    head = binding(body.head)
  const expressions = []
  async function buildPart(part, skeleton, c) {
    const mat = await material(part, c, db, light)
    const g = geometry(a, part.p, part.n, part.i, part.u)
    const layered = c.wardrobe.pants === 'cargo' && ['cream_knit', 'mint_jacket'].includes(c.wardrobe.top)
    if (part.cloth) fitReward(g, part, a, layered)
    if (layered && part.role === 'top') {
      // Let the long hem fall over the standalone cargo waistband.
      const pos = g.attributes.position
      for (let i = 0; i < pos.count; i++) {
        const x = pos.getX(i),
          z = pos.getZ(i)
        const hem =
          (1 - T.MathUtils.smoothstep(pos.getY(i) - part.hip, 0, 0.18)) *
          (1 - T.MathUtils.smoothstep(Math.abs(x), 0.18, 0.25))
        pos.setX(i, x * (1 + 0.13 * hem))
        pos.setZ(i, z * (1 + 0.18 * hem))
      }
    }
    // The three hoodies share a collar cut. Give it extra room at the sternum
    // when the shoulder rotates, without changing the skin, hands or cuffs.
    if (part.role === 'top' && part.tex === body.outfits[2].find((p) => p.role === 'top')?.tex) {
      const pos = g.attributes.position
      for (let i = 0; i < pos.count; i++) {
        const height = pos.getY(i) - part.hip,
          z = pos.getZ(i)
        const taper = 1 - T.MathUtils.smoothstep(Math.abs(pos.getX(i)), 0.036, 0.11)
        const weight =
          T.MathUtils.smoothstep(height, 0.28, 0.346) *
          (1 - T.MathUtils.smoothstep(height, 0.392, 0.44)) *
          T.MathUtils.smoothstep(-z, 0.02, 0.065)
        pos.setZ(i, z - 0.014 * taper * weight)
      }
    }
    if (
      c.gender === 'female' &&
      ['cargo', 'jogger'].includes(c.wardrobe.pants) &&
      (part.role === 'VRoid_Body_SKIN' || part.role === 'skin')
    ) {
      // Hide the waist under the fitted top. Keep vertices on the arms and hands untouched.
      const pos = g.attributes.position
      for (let i = 0; i < pos.count; i++) {
        const x = pos.getX(i),
          y = pos.getY(i)
        if (Math.abs(x) > 0.18 || y < 0.97 || y > 1.24) continue
        const factor =
          1 - 0.28 * T.MathUtils.smoothstep(y, 0.97, 1.03) * (1 - T.MathUtils.smoothstep(y, 1.13, 1.24))
        pos.setX(i, x * factor)
        pos.setZ(i, pos.getZ(i) * factor)
      }
    }
    if (part.morph) {
      const [base, ...expressions] = await spatial.portraits(
        () => [a.read(part.p), ...part.morph.map((span) => a.read(span))],
        d.features,
        c,
        part.role.includes('FaceBrow')
      )
      g.attributes.position.array = base
      g.morphAttributes.position = expressions.map((points) => new T.BufferAttribute(points, 3))
    }
    if (skeleton) {
      g.setAttribute('skinIndex', new T.BufferAttribute(Uint16Array.from(a.read(part.b, Uint32Array)), 4))
      g.setAttribute('skinWeight', new T.BufferAttribute(a.read(part.w), 4))
      const mesh = new T.SkinnedMesh(g, mat)
      mesh.frustumCulled = false
      mesh.normalizeSkinWeights()
      mesh.bind(skeleton, new T.Matrix4())
      if (part.morph) expressions.push(mesh.morphTargetInfluences)
      return mesh
    } else {
      const mesh = new T.Mesh(g, mat)
      mesh.matrixAutoUpdate = false
      unpack(mesh.matrix, part.matrix)
      return mesh
    }
  }
  const look = structuredClone(c)
  let garments = [],
    revision = 0
  // Stage clothing separately so a failed texture load or save leaves the
  // equipped meshes, animation skeleton and gameplay attachments intact.
  async function dress(wardrobe, persist = () => {}) {
    const turn = ++revision
    const next = { ...look, wardrobe: structuredClone(wardrobe) }
    const pending = []
    const stage = (p, skeleton, parent) =>
      buildPart(p, skeleton, next).then((mesh) => pending.push({ mesh, parent }))
    const loads = clothingParts(cfg, body, next).map((p) => stage(p, skin, group))
    for (const slot of Object.keys(cfg.extras)) {
      const item = d.accessories[next.wardrobe[slot]]
      if (item) for (const p of item.parts) loads.push(stage(p, null, bones[item.bone]))
    }
    function discard(parts) {
      for (const { mesh } of parts) {
        mesh.removeFromParent()
        mesh.geometry.dispose()
        mesh.material.dispose()
      }
    }
    const failure = (await Promise.allSettled(loads)).find((r) => r.status === 'rejected')
    if (turn !== revision || failure) {
      discard(pending)
      if (failure) throw failure.reason
      return false
    }
    try {
      persist(next)
    } catch (e) {
      discard(pending)
      throw e
    }
    discard(garments)
    garments = pending
    for (const { mesh, parent } of garments) parent.add(mesh)
    look.wardrobe = next.wardrobe
    return true
  }
  const tasks = [...d.face, ...d.hair[selected(cfg, c, 'hair')]].map((p) =>
    buildPart(p, head, c).then((mesh) => group.add(mesh))
  )
  tasks.push(dress(c.wardrobe))
  function dispose() {
    revision++
    group.removeFromParent()
    group.traverse((o) => {
      if (o.isMesh) {
        o.geometry.dispose()
        o.material.dispose()
      }
    })
    skin.dispose()
    head.dispose()
  }
  const failure = (await Promise.allSettled(tasks)).find((r) => r.status === 'rejected')
  if (failure) {
    dispose()
    throw failure.reason
  }
  const clips = {}
  for (const [key, clip] of Object.entries(body.clips)) clips[key] = { ...clip, data: a.read(clip.data) }
  const open = T.MathUtils.clamp((c.eyelid_open - 50) / 50 + (c.gender === 'male' ? 0.51 : 0), -1, 1)
  const arch = (c.brow_arch - 50) / 50
  const sample = poseSampler(bones)
  const ground = groundMotion(group, clips, sample)
  let t = 0,
    airborne,
    phase = 0,
    airWeight = 0,
    reset = true
  function pose(dt, speed, air = false, swim = false) {
    t += dt
    const clip = swim ? clips.swim : air ? clips.jump : null
    if (reset || dt === 0) {
      airborne = null
      airWeight = 0
    }
    if (clip) {
      if (clip !== airborne || !airWeight) phase = 0
      airborne = clip
      phase += dt / clip.duration
    }
    airWeight = T.MathUtils.damp(airWeight, Number(!!clip), 29, dt)
    if (airWeight < 0.002) airWeight = 0
    if (airWeight > 0.998) airWeight = 1
    if (airWeight < 1) ground(dt, speed, t, reset || dt === 0)
    if (airWeight) {
      const pos =
        airborne === clips.jump
          ? Math.min(phase * airborne.frames, airborne.frames - 1)
          : (phase % 1) * airborne.frames
      sample(airborne, pos, airWeight)
    }
    reset = false
    expression(t)
  }

  function expression(clock) {
    const blink = Math.max(0, 1 - Math.abs((clock % 4.71) - 3.87) * 10)
    for (const w of expressions) {
      w[0] = blink + (1 - blink) * Math.max(-open, 0) * 0.42
      w[1] = (1 - blink) * Math.max(open, 0) * 0.55
      w[2] = Math.max(arch, 0) * 0.55
      w[3] = Math.max(-arch, 0) * 0.48
    }
  }
  pose(0, 0)
  const eyeY =
    (bones[d.names.indexOf('J_Bip_C_Head')].matrix.elements[13] + d.features[2] - d.features[0]) *
    body.scale
  function fit(clip, clock) {
    clip ??= clips.idle
    const pos = ((clock % clip.duration) / clip.duration) * clip.frames
    sample(clip, pos, 1)
    expression(clock)
    reset = true
    if (!clip.arc?.length) return 0
    const i = Math.floor(pos)
    return T.MathUtils.lerp(clip.arc[i], clip.arc[(i + 1) % clip.frames], pos - i)
  }
  return {
    group,
    pose,
    dispose,
    eyeY,
    fit,
    light,
    playerName: c.name,
    look,
    dress,
    names: d.names,
    get pack() {
      return Object.values(look.wardrobe).some((id) => String(id).endsWith('_pack'))
    },
    ride(clip, dt, stride, bob) {
      t += dt
      sample(clip, stride * (clip.frames - 1), 1)
      expression(t)
      // Global bone matrices share the player's ground origin.
      for (const bone of bones) bone.matrix.elements[13] += bob / group.scale.y
      reset = true
    },
    playTool(clip, clock, arm) {
      sample(clip, Math.min((clock / clip.duration) * clip.frames, clip.frames - 1), 1, arm)
    },
    bank: c.gender + '-' + c.body_proportions,
  }
}
