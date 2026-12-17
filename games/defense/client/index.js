import * as T from 'three/webgpu'
import { glb, stage } from '@niumaverse/engine/assets/assets.js'
import { place, block, circle, fit } from '@niumaverse/gameplay/encounters.js'
import { battle } from '../shared/battle.js'
import rules from '../../../content/rules/waves.json' with { type: 'json' }
const { PATH, PADS, RELAY_STEPS, RELAY_LABELS, TRAPS, ENEMIES } = rules
export async function create(w) {
  const [fort, tree, tower, bot, socket, gate, base, jewel] = await Promise.all([
    glb('astral_bastion'),
    glb('maple'),
    glb('glazed_watchtower'),
    stage('robot'),
    ...['compass_socket', 'arrival_gate', 'relay_setting', 'relay_jewel'].map((n) => glb(n)),
  ])
  const { state: s, build, start, tick } = battle()
  w.spawn(-0.5, 6.1)
  w.distance = 8
  w.pitch = 0.53
  block(w, 0, -0.22, 0, 54, 0.42, 49, 0x657d69)
  place(w, gate, ...PATH[0])
  for (const x of [-1, 1]) {
    place(w, fort, x * 18, 18)
    w.physics.box(x * 18, 2, 18, 5, 4, 4)
  }
  fit(tree, 7)
  for (let i = 0; i < 26; i++)
    place(w, tree, (i % 2 ? 1 : -1) * (24 + Math.sin(i * 5)), Math.floor(i / 2) * 4 - 24)
  for (let i = 1; i < PATH.length; i++) {
    const [x, z] = PATH[i - 1],
      [u, v] = PATH[i]
    const d = Math.hypot(x - u, z - v)
    for (const [width, h, color] of [
      [3.48, 0.01, 0xa88777],
      [3.1, 0.025, 0xb69a7d],
    ]) {
      const road = block(w, (x + u) / 2, h + i * 0.0008, (z + v) / 2, width, 0.021, d + width, color)
      road.rotation.y = Math.atan2(u - x, v - z)
    }
    for (const side of [-1, 1]) {
      const dx = (side * (z - v)) / d,
        dz = (side * (u - x)) / d
      const edge = block(
        w,
        (x + u) / 2 + dx * 1.45,
        0.046,
        (z + v) / 2 + dz * 1.45,
        0.08,
        0.012,
        d,
        0xcfa771
      )
      edge.rotation.y = Math.atan2(u - x, v - z)
    }
  }
  const relays = RELAY_STEPS.map((i) => {
    const [x, z] = PATH[i]
    place(w, base, x, z, 0.4)
    return place(w, jewel, x, z, 1.7)
  })
  const pads = PADS.map(([x, z]) => {
    place(w, socket, x, z)
    const ring = circle(w, x, z, 0.82, 0x69d4c0)
    ring.position.y = 0.28
    const obj = place(w, tower, x, z, 0.25)
    obj.visible = false
    return { x, z, ring, obj }
  })
  let selected = 5,
    manual = false,
    rate = 1,
    notice = '',
    until = 0
  w.markers = pads.map(({ x, z }, i) => ({ x, z, name: String(i + 1) }))
  const manifest = new Map()
  let pollAt = 0,
    waiting = false,
    active = true
  w.clean.push(() => {
    active = false
  })
  w.pauseMatch = () => {
    if (w.session) void send({ op: 'pause' })
  }
  async function send(command) {
    const reply = await w.session.defense({ action: 'defense', ...command })
    if (!active) return
    if (!reply.ok) {
      notice = reply.reason === 'cost' ? '金币不足或已达到三阶' : '模拟服务暂时不可用'
      until = w.elapsed + 1.6
      return
    }
    const { state, shots } = reply.defense
    const was = s.phase
    Object.assign(s, state)
    if (command.op === 'build') showTrap(command.pad)
    for (const [i, x, z, color] of shots) trace(i, { x, z }, color)
    award(was)
  }
  function placeTrap(id, kind = 'draw') {
    if (w.session) return void send({ op: 'build', pad: id, choice: kind })
    if (!build(id, kind)) {
      notice = '金币不足或已达到三阶'
      until = w.elapsed + 1.6
      return
    }
    showTrap(id)
  }
  function showTrap(id) {
    const pad = pads[id]
    const trap = s.pads[id]
    pad.obj.visible = !!trap
    if (trap && !pad.collider) pad.collider = w.physics.box(pad.x, 1.25, pad.z, 1.22, 2.5, 1.22)
    if (pad.collider) pad.collider.setEnabled(!!trap)
    if (trap) pad.obj.scale.setScalar(0.65 + trap.tier * 0.16)
  }
  function shop() {
    const trap = s.pads[selected]
    w.panel({
      title: '星灯堡　机关位 ' + (selected + 1),
      body: trap
        ? TRAPS[trap.kind].title + '　' + trap.tier + ' 阶'
        : '抽取消耗 95 金币。蓄满 18 点能量后下次抽取直接获得二阶机关。',
      lines: [
        ['金币', s.gold],
        ['能量', s.energy + ' / 18'],
        ...Object.values(TRAPS).map((t) => [t.title, t.note]),
      ],
      actions: trap
        ? [
            ...(trap.tier < 3 ? [['升级 ' + (trap.tier === 1 ? 80 : 125), () => placeTrap(selected)]] : []),
            ['出售 +' + Math.round(trap.paid * 0.6), () => placeTrap(selected, 'sell')],
          ]
        : [
            ['抽取', () => placeTrap(selected)],
            ...Object.entries(TRAPS).map(([k, t]) => [
              t.title + ' ' + t.cost,
              () => placeTrap(selected, k),
            ]),
          ],
    })
  }
  w.lane = (i) => {
    manual = true
    selected = [1, 5, 7][i]
    placeTrap(selected)
  }
  w.action = (k) => {
    switch (k) {
      case 'KeyG':
      case 'Enter':
        if (w.session) void send({ op: 'start' })
        else start()
        break
      case 'KeyE':
      case 'KeyB':
        shop()
        break
      case 'KeyF':
        placeTrap(selected)
        break
      case 'KeyQ':
        rate = rate === 1 ? 2 : 1
        break
      case 'Tab':
        manual = true
        selected = (selected + 1) % PADS.length
        break
      default:
        return false
    }
    return true
  }
  function trace(i, u, color) {
    const pad = pads[i]
    const muzzle = new T.Vector3(pad.x, 2.25, pad.z)
    const to = new T.Vector3(u.x, 1, u.z)
    pad.obj.lookAt(u.x, 0.25, u.z)
    w.beam.material.color.set(color)
    w.beam.position.lerpVectors(muzzle, to, 0.5)
    w.beam.scale.y = muzzle.distanceTo(to)
    w.beam.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), to.sub(muzzle).normalize())
    w.beam.visible = true
    w.beamUntil = w.elapsed + 0.09
  }
  function award(was) {
    if (was !== 'wave' || s.phase !== 'ready') return
    w.unlock('berry_beanie')
    w.reward(35, '星灯徽记')
  }
  w.ticks.push((t, dt) => {
    if (
      ['KeyW', 'KeyS', 'KeyA', 'KeyD', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].some((k) =>
        w.keys.has(k)
      )
    )
      manual = false
    if (!manual) {
      const p = w.player.position
      let nearest = Infinity
      pads.forEach(({ x, z }, i) => {
        const d = Math.hypot(x - p.x, z - p.z)
        if (d < nearest) {
          selected = i
          nearest = d
        }
      })
    }
    for (let i = 0; i < pads.length; i++) {
      const pad = pads[i],
        trap = s.pads[i]
      pad.ring.material.color.set(i === selected ? 0xffffff : trap ? TRAPS[trap.kind].color : 0x69d4c0)
      pad.ring.scale.setScalar(i === selected ? 1.42 : 1)
    }
    if (w.session) {
      if (!waiting && s.phase === 'wave' && t >= pollAt) {
        waiting = true
        pollAt = t + 1 / 15
        send({ op: 'poll', rate }).finally(() => {
          waiting = false
        })
      }
    } else {
      const was = s.phase
      tick(dt * rate, trace)
      award(was)
    }
    const living = new Set(s.units.map((u) => u.id))
    for (const [id, obj] of manifest)
      if (!living.has(id)) {
        obj.visible = false
        manifest.delete(id)
      }
    for (const unit of s.units) {
      if (!manifest.has(unit.id))
        manifest.set(unit.id, place(w, bot, unit.x, unit.z, 1, ENEMIES[unit.kind].scale))
      const o = manifest.get(unit.id)
      o.rotation.y = Math.atan2(unit.x - o.position.x, unit.z - o.position.z)
      o.position.set(unit.x, ENEMIES[unit.kind].scale, unit.z)
    }
    relays.forEach((r, i) => {
      r.visible = s.hp[i] > 0
      r.rotation.y = t
    })
    w.health = (100 * s.hp.reduce((a, b) => a + b, 0)) / (rules.RELAY_HEALTH * relays.length)
    if (s.phase === 'won' && !w.complete) {
      w.unlock('violet_pack')
      w.reward(100, '星灯徽记')
      w.complete = '星灯堡守卫成功'
    }
  })
  w.prompt = () => tally()
  function tally() {
    if (w.elapsed < until) return notice
    return (
      '第 ' +
      s.wave +
      ' / 5 波　' +
      (s.phase === 'ready' ? 'G 开始' : 'Q 倍速 ×' + rate) +
      '　金币 ' +
      s.gold +
      '　' +
      (RELAY_LABELS[s.relay] || '核心') +
      ' ' +
      (s.hp[s.relay] || 0) +
      ' / 13　·　' +
      (selected + 1) +
      ' 号位　Tab 切换　F 抽取或升级　E 商店'
    )
  }
}
