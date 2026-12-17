import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, existsSync } from 'node:fs'
import { gunzipSync } from 'node:zlib'
import { stance } from '@niumaverse/games/princess/client/stance.js'
import { Scene, Group, Bone, Color, PerspectiveCamera, Vector3 } from 'three/webgpu'
import { clothingParts, poseSampler } from '@niumaverse/character/avatar.js'
import { groundMotion } from '@niumaverse/character/locomotion.js'
import { World } from '@niumaverse/engine/scene/world.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'
import { fittingRoom, actions } from '@niumaverse/character/fitting.js'
import { randomize, resetPart, choose, readRecord, encode, selected } from '@niumaverse/character/record.js'
import { compute } from '@niumaverse/engine/compute/index.js'
const textures = 'content/textures/characters/'
const db = JSON.parse(readFileSync('content/tables/catalog.json'))
function binary(gender) {
  const blob = gunzipSync(readFileSync('content/rigs/' + gender + '.rig'))
  const offset = 4 + blob.readUInt32LE(0)
  const meta = JSON.parse(blob.toString('utf8', 4, offset))
  function read([start, len], Type = Float32Array) {
    const pos = blob.byteOffset + offset + start
    assert.ok(start + len <= blob.length - offset)
    return new Type(blob.buffer.slice(pos, pos + len))
  }
  return { meta, read }
}
function gait({ meta, read }, body) {
  const group = new Group()
  group.scale.setScalar(body.scale)
  const bones = meta.names.map((name) => {
    const bone = new Bone()
    bone.name = name
    group.add(bone)
    return bone
  })
  const clips = {}
  for (const [key, clip] of Object.entries(body.clips)) clips[key] = { ...clip, data: read(clip.data) }
  const pose = groundMotion(group, clips, poseSampler(bones))
  const point = (name) =>
    new Vector3()
      .setFromMatrixPosition(group.getObjectByName('J_Bip_' + name).matrix)
      .multiplyScalar(body.scale)
  return { pose, point }
}
test('each Studio rig plants alternate feet in world space and settles back to idle', () => {
  for (const sex of ['female', 'male']) {
    const bank = binary(sex)
    for (const body of bank.meta.bodies) {
      const { pose, point } = gait(bank, body)
      pose(0, 0, 0, true)
      const rest = ['L', 'R'].map((side) => point(side + '_ToeBase'))
      for (const speed of [1.65, 2.1, 3.35, 6.4]) {
        const dt = 1 / 120
        pose(0, speed, 0, true)
        let previous = rest
        const planted = [0, 0]
        for (let frame = 1; frame <= 144; frame++) {
          pose(dt, speed, frame * dt)
          const toes = ['L', 'R'].map((side) => point(side + '_ToeBase'))
          toes.forEach((toe, i) => {
            assert.ok(Number.isFinite(toe.y) && toe.y > 0)
            if (
              Math.abs(toe.y - rest[i].y) < 0.005 &&
              Math.abs(toe.z - previous[i].z - speed * dt) < 0.0001
            )
              planted[i]++
          })
          previous = toes
        }
        assert.ok(
          planted.every((count) => count > 10),
          sex + ' ' + speed + ' ' + planted
        )
        for (let i = 0; i < 24; i++) pose(dt, 0, 0)
        for (const [i, side] of ['L', 'R'].entries())
          assert.ok(point(side + '_ToeBase').distanceTo(rest[i]) < 1e-6)
      }
    }
  }
})
test('ordinary walking stays within 120–150 steps per minute across all body sizes', () => {
  for (const sex of ['female', 'male']) {
    const bank = binary(sex)
    for (const body of bank.meta.bodies) {
      const { pose, point } = gait(bank, body)
      pose(0, 2.1, 0, true)
      const crossings = []
      let z = point('L_Foot').z
      for (let i = 1; i <= 300; i++) {
        pose(1 / 60, 2.1, i / 60)
        const next = point('L_Foot').z
        if (z < 0 && next >= 0) crossings.push(i)
        z = next
      }
      const seconds = (crossings.at(-1) - crossings[0]) / 60
      const stepsPerMinute = ((crossings.length - 1) * 2 * 60) / seconds
      assert.ok(stepsPerMinute >= 120 && stepsPerMinute <= 150, sex + ' ' + stepsPerMinute)
    }
  }
})
test('walking keeps cadence across frame rates and preserves the stride when sprint begins', () => {
  const bank = binary('female')
  const toes = [30, 60, 120].map((fps) => {
    const { pose, point } = gait(bank, bank.meta.bodies[0])
    pose(0, 0, 0, true)
    for (let i = 1; i <= fps; i++) pose(1 / fps, 2.1, i / fps)
    const foot = point('L_Foot')
    pose(0.001, 6.4, 1.001)
    assert.ok(foot.distanceTo(point('L_Foot')) < 0.02)
    return foot
  })
  for (const toe of toes) assert.ok(toe.distanceTo(toes[0]) < 1e-6)
})
test('walking follows travel after collision and ignores short ground contact gaps', () => {
  let speed,
    air,
    grounded = true
  const physics = { move: (_p, delta) => ({ motion: delta, grounded }), ground: () => 0 }
  const actor = {
    group: new Group(),
    pose(_dt, s, a) {
      speed = s
      air = a
    },
  }
  const world = new World({ bounds: [-5, 5, -5, 0] }, physics, actor, () => {})
  world.keys.add('KeyS')
  world.move(0.01)
  assert.equal(speed, 0)
  world.keys.add('KeyD')
  world.move(0.01)
  assert.ok(Math.abs(speed - 2.1 / Math.SQRT2) < 1e-6)
  world.keys.delete('KeyS')
  world.move(0.01)
  assert.equal(speed, 2.1)
  world.keys.add('ShiftLeft')
  world.move(0.01)
  assert.equal(speed, 6.4)
  world.keys.clear()
  world.autoRun = true
  world.move(0.01)
  assert.equal(speed, 3.35)
  grounded = false
  world.move(0.01)
  assert.equal(air, false)
  world.vy = 5.8
  world.move(0.01)
  assert.equal(air, true)
})
test('crouch keeps both feet planted and restores the source pose across all Studio rigs', () => {
  for (const sex of ['female', 'male']) {
    const { meta, read } = binary(sex)
    for (const body of meta.bodies) {
      const group = new Group()
      group.scale.setScalar(body.scale)
      const data = read(body.clips.walk.data)
      const bones = meta.names.map((name, i) => {
        const b = new Bone()
        b.name = name
        for (let j = 0; j < 12; j++) b.matrix.elements[j + Math.floor(j / 3)] = data[i * 12 + j]
        group.add(b)
        return b
      })
      const matrices = bones.map((b) => b.matrix.clone())
      const posture = stance({ group })
      const point = (key) =>
        new Vector3().setFromMatrixPosition(group.getObjectByName('J_Bip_' + key).matrix)
      const joints = (side) => ['UpperLeg', 'LowerLeg', 'Foot'].map((part) => point(side + '_' + part))
      const before = ['L', 'R'].map(joints)
      const height = point('C_Head').y
      posture.pose(true, 1)
      assert.ok(point('C_Head').y < height - 0.2)
      for (const [i, side] of ['L', 'R'].entries()) {
        const old = before[i],
          next = joints(side)
        assert.deepEqual(next[2], old[2])
        for (const j of [0, 1]) {
          assert.ok(Math.abs(old[j].distanceTo(old[j + 1]) - next[j].distanceTo(next[j + 1])) < 1e-5)
        }
      }
      posture.undo()
      bones.forEach((b, i) => assert.ok(b.matrix.equals(matrices[i])))
    }
  }
})
test('each resident outfit has one skin, its Studio or reward top and two reward pieces across all rigs', () => {
  const looks = Object.values(JSON.parse(readFileSync('content/tables/residents.json')))
  assert.equal(looks.length, 123)
  for (const look of looks) {
    assert.ok(db[look.gender].hair.some(([, s]) => s.hair_style === look.hair_style))
    assert.equal(look.wardrobe.pants, 'cargo')
    assert.equal(look.wardrobe.shoes, 'ink_shoes')
  }
  for (const sex of ['female', 'male']) {
    const { meta } = binary(sex)
    for (const body of meta.bodies) {
      for (const top of ['cream_knit', 'mint_jacket', 'night_jacket']) {
        const parts = clothingParts(db[sex], body, {
          wardrobe: { top, pants: 'cargo', shoes: 'ink_shoes' },
        })
        assert.equal(parts.filter((p) => p.role === 'skin' || p.role === 'VRoid_Body_SKIN').length, 1)
        assert.equal(parts.filter((p) => p.cloth).length, top === 'night_jacket' ? 3 : 2)
        assert.equal(parts.filter((p) => p.role === 'top').length, top === 'night_jacket' ? 0 : 1)
        assert.ok(parts.every((p) => p.p && p.w && p.b))
      }
    }
  }
})
test('paused fitting freezes playback and auto-rotation until both pause and comparison end', () => {
  const scene = new Scene()
  const stage = fittingRoom(scene)
  const camera = new PerspectiveCamera()
  let elapsed = 0
  const actor = {
    group: new Group(),
    light: { value: new Color() },
    eyeY: 1.48,
    pose() {},
    fit(_, clock) {
      elapsed = clock
      return 0
    },
  }
  stage.bind(actor)
  const step = () => stage.update(0.02, camera, 520, 750)
  stage.set({ slow: true, rotate: true })
  step()
  const turn = actor.group.rotation.y
  assert.equal(elapsed, 0.01)
  stage.set({ paused: true })
  for (let i = 0; i < 240; i++) step()
  stage.set({ compare: true, paused: false })
  step()
  assert.equal(elapsed, 0.01)
  assert.equal(actor.group.rotation.y, turn)
  stage.set({ compare: false, slow: false })
  step()
  assert.equal(elapsed, 0.03)
  assert.ok(actor.group.rotation.y > turn)
  stage.reset()
  step()
  assert.equal(elapsed, 0.02)
  assert.equal(actor.group.rotation.y, Math.PI)
})

test('morph-character v2 preserves both appearances, accessories and explicit empty outfit', () => {
  const state = readRecord(db)
  const c = state.appearances.female
  c.name = '星'
  c.wardrobe.hat = 'navy_cap'
  choose(db.female, c, 'outfits', 0)
  choose(db.female, c, 'hair', 3)
  choose(db.male, state.appearances.male, 'hair', 19)
  assert.equal(c.wardrobe.hat, 'navy_cap')
  assert.equal(c.hair_style, 3)
  assert.equal(selected(db.female, c, 'outfits'), 0)
  assert.deepEqual(readRecord(db, encode(state)), state)
  assert.throws(() => readRecord(db, { format: 'bad' }))
  const input = encode(state)
  input.character.skin_color = 'invalid'
  input.character.wardrobe.hat = 'invalid'
  input.character.hair_style = 999
  const clean = readRecord(db, input).appearances.female
  assert.equal(clean.skin_color, db.female.default.skin_color)
  assert.equal(clean.wardrobe.hat, undefined)
  assert.equal(selected(db.female, clean, 'hair'), 0)
})
for (const sex of ['female', 'male'])
  test(sex + ' rig completeness, animation frames and facial warp', async () => {
    const { meta, read } = binary(sex)
    const grid = await compute(new Response(readFileSync('build/wasm/engine.wasm')))
    const cfg = db[sex]
    for (const [key, n] of Object.entries({ hair: 20, builds: 10, eyes: 10, faces: 10, outfits: 15 })) {
      assert.equal(cfg[key].length, n)
      for (let i = 0; i < n; i++) {
        const c = structuredClone(cfg.default)
        choose(cfg, c, key, i)
        assert.equal(selected(cfg, c, key), i)
      }
    }
    assert.equal(meta.bodies.length, 10)
    assert.equal(meta.hair.length, 20)
    assert.equal(Object.keys(meta.accessories).length, 13)
    const check = (part) => {
      if (part.tex) assert.ok(existsSync(textures + part.tex))
      assert.ok(part.p[1] > 0)
      if (part.w) assert.equal(part.w[1], (part.p[1] * 4) / 3)
      if (part.design || part.print) assert.ok(Number.isFinite(part.hip))
    }
    meta.hair.flat().forEach(check)
    for (const body of meta.bodies) {
      assert.equal(body.outfits.length, 15)
      body.outfits.flat().forEach(check)
      assert.equal(Object.keys(body.singles).length, 5)
      for (const parts of Object.values(body.singles)) {
        parts.forEach(check)
        assert.ok(parts.some((p) => p.cloth && p.rest && p.tint))
        assert.ok(parts.some((p) => p.role.includes('SKIN')))
        assert.ok(parts.length >= 3)
      }
      for (const key of ['idle', 'run', 'walk', 'jump', 'swim']) {
        const clip = body.clips[key]
        assert.equal(clip.data[1], clip.frames * meta.names.length * 12 * 4)
      }
    }
    for (const choices of Object.values(cfg.extras))
      for (const [id, , img] of choices) {
        meta.accessories[id].parts.forEach(check)
        if (img) assert.ok(existsSync(textures + img))
      }
    const face = meta.face.find((part) => part.role.includes('Face_00_SKIN'))
    const orig = read(face.p)
    const vertex = grid.portrait(orig.slice(), meta.features, { ...cfg.default, ...cfg.faces[4][1] }, false)
    assert.ok(vertex.every(Number.isFinite))
    assert.notDeepEqual(orig, vertex)
    assert.equal(face.morph.length, 4)
  })
test('terrain mesh and sampled heights use the same seed and level approach', async () => {
  const grid = await compute(new Response(readFileSync('build/wasm/engine.wasm')))
  const seed = 108071,
    n = 161,
    h = grid.terrain(n, 1, seed)
  assert.ok(h.every(Number.isFinite))
  for (let z = 0; z < n; z += 5)
    for (let x = 0; x < n; x += 5) assert.equal(h[z * n + x], grid.elevation(x - 80, z - 80, seed))
  assert.equal(Math.abs(grid.elevation(0, 37, seed)), 0)
  assert.ok(grid.elevation(70, 0, seed) < -2)
  assert.throws(() => grid.terrain(193, 1, seed))
})
test('Combat and gathering actions fit all twenty studio skeletons', () => {
  for (const sex of ['female', 'male']) {
    const { names } = binary(sex).meta
    const socket = names.indexOf('J_Bip_R_Hand')
    assert.ok(socket >= 0)
    for (let i = 0; i < 10; i++) {
      const actor = { bank: sex + '-' + i, names }
      const kit = binary('combat/kit-' + actor.bank)
      assert.ok(kit.meta.fit > 0.7 && kit.meta.fit < 1.4)
      const ids = [
        'bow',
        'staff',
        'sword',
        'dodge',
        'slash',
        'rising_slash',
        'finishing_slash',
        'heavy',
        'thrust',
        'cast',
        'stars',
        'bow_release',
      ]
      for (const key of ids) {
        const track = decodeMotion(kit, actor, key)
        assert.ok(track.frames > 10 && track.data.every(Number.isFinite))
        if (key === 'bow_release') assert.ok(track.prop.some((r) => r[1]) && !track.prop.at(-1)[1])
        if (!['bow', 'staff', 'sword'].includes(key)) {
          const pts = Array.from(
            { length: track.frames },
            (_, i) => track.data[(i * names.length + socket) * 12 + 10]
          )
          assert.ok(Math.max(...pts) - Math.min(...pts) > 0.02, actor.bank + ' ' + key)
        }
      }
      const bank = binary('gathering/gather-' + actor.bank)
      for (const name of ['carry', 'upright', 'heavy', 'dig', 'scoop']) {
        const clip = decodeMotion(bank, actor, name)
        assert.ok(clip.frames >= 24)
        const hand = Array.from(
          { length: clip.frames },
          (_, j) => clip.data[(j * names.length + socket) * 12 + 10]
        )
        assert.ok(hand.every((y) => y > 0.5 && y < 2.5))
        if (['heavy', 'dig', 'scoop'].includes(name))
          assert.ok(Math.max(...hand) - Math.min(...hand) > 0.1, name + ' swing')
      }
    }
  }
})
test('fitting poses follow the original skeleton on all twenty builds', () => {
  for (const gender of ['male', 'female']) {
    const { names } = binary(gender).meta
    for (let i = 0; i < 10; i++) {
      const actor = { bank: gender + '-' + i, names }
      const bank = binary('poses/' + actor.bank)
      assert.equal(Object.keys(bank.meta.clips).length, 7)
      for (const action of actions.slice(1)) {
        const clip = decodeMotion(bank, actor, action)
        assert.equal(clip.frames * 12 * names.length, clip.data.length)
        assert.ok(clip.duration > 0 && Math.abs(clip.frames - clip.duration * 30) < 1.001)
        const stride = names.length * 12
        const first = clip.data.subarray(0, stride)
        assert.ok(
          clip.data.some((v, i) => Math.abs(v - first[i % stride]) > 0.003),
          action + ' pose should move'
        )
        if (action === '跳跃') {
          assert.equal(clip.arc.length, clip.frames)
          assert.ok(clip.peak > 1 && clip.peak < 1.2)
          assert.equal(clip.arc.at(-1), 0)
        } else assert.equal(clip.peak, 0)
      }
      assert.throws(() => decodeMotion(bank, { ...actor, names: names.toReversed() }, '行走'))
    }
  }
})
test('random and category reset use presets and retain equipped accessories', () => {
  for (const sex of ['male', 'female']) {
    const state = readRecord(db)
    const cfg = db[sex],
      c = state.appearances[sex]
    choose(cfg, c, 'outfits', 6)
    c.wardrobe.hat = 'navy_cap'
    const wardrobe = structuredClone(c.wardrobe)
    randomize(db, c, () => 0.999)
    for (const section of ['builds', 'hair', 'eyes', 'faces'])
      assert.equal(selected(cfg, c, section), cfg[section].length - 1)
    resetPart(cfg, c, 'eyes')
    assert.equal(c.eye_color, cfg.default.eye_color)
    assert.equal(selected(cfg, c, 'hair'), 19)
    assert.deepEqual(c.wardrobe, wardrobe)
    assert.deepEqual(readRecord(db, encode(state)), state)
    resetPart(cfg, c, 'outfits')
    assert.deepEqual(c.wardrobe, { hat: 'navy_cap' })
  }
})
