import * as T from 'three/webgpu'
import { glb } from '@niumaverse/engine/assets/assets.js'
import { valley } from './valley.js'
import {
  captureTime,
  clamp,
  control,
  damage,
  difference,
  reload,
  result,
  shell,
  turn,
} from '../shared/field.mjs'

const point = (p, y = 2.28) => new T.Vector3(p.x, y, p.z)
const forward = (angle) => new T.Vector3(-Math.sin(angle), 0, -Math.cos(angle))
function unit(model, team, x, z, index, hud) {
  const obj = model.clone()
  obj.position.set(x, 0, z)
  const hull = team > 0 ? 0 : Math.PI
  obj.rotation.y = hull
  const teamColor = team > 0 ? 0x68f4da : 0xff6552
  const paint = new Map()
  obj.traverse((part) => {
    if (!part.isMesh) return
    const name = part.material.name
    if (!['Armor', 'Trim'].includes(name)) return
    if (!paint.has(name)) {
      const mat = part.material.clone()
      mat.color.set((team > 0 ? ['#267372', '#68bba3'] : ['#ae4836', '#f69759'])[Number(name === 'Trim')])
      paint.set(name, mat)
    }
    part.material = paint.get(name)
  })
  const shadow = new T.Mesh(
    new T.CircleGeometry(1, 32),
    new T.MeshBasicMaterial({ color: 0x292126, transparent: true, opacity: 0.48 })
  )
  shadow.rotation.x = -Math.PI / 2
  shadow.position.y = 0.078
  shadow.scale.set(2.03, 3.32, 1)
  obj.add(shadow)
  const turret = obj.getObjectByName('Turret'),
    cannon = obj.getObjectByName('Cannon')
  const label = document.createElement('div')
  label.className = 'armor-tag'
  label.style.color = '#' + new T.Color(teamColor).getHexString()
  if (index) hud.append(label)
  return {
    obj,
    p: obj.position,
    hull,
    aim: hull,
    hp: 100,
    speed: 0,
    team,
    index,
    label,
    turret,
    cannon,
    cd: index ? 3 + index * 0.55 : 0,
    lane: x,
    stop: team * (x ? 5 : 8),
    recoil: 0,
  }
}

export async function create(w) {
  const model = await glb('kestrel')
  const circle = valley(w)
  const hud = document.createElement('div')
  hud.className = 'armor-hud'
  const score = document.createElement('div'),
    sight = document.createElement('div'),
    report = document.createElement('div')
  score.className = 'armor-score'
  sight.className = 'armor-sight'
  report.className = 'armor-report'
  hud.append(score, sight, report)
  document.getElementById('hud').append(hud)
  w.clean.push(() => hud.remove())
  const units = [
    [1, 0, 55],
    [1, -17, 52],
    [1, 17, 52],
    [-1, 0, -55],
    [-1, -17, -52],
    [-1, 17, -52],
  ].map(([team, x, z], i) => unit(model, team, x, z, i, hud))
  const player = units[0]
  for (const u of units) w.scene.add(u.obj)
  w.markers = [
    { x: 0, z: 0, name: 'A' },
    ...units.slice(1, 3).map((u) => ({
      get x() {
        return u.p.x
      },
      get z() {
        return u.p.z
      },
      name: '',
      object: u.obj,
      color: '#59eedd',
    })),
  ]
  w.enemies = units.slice(3)
  w.spawn(0, 55)
  w.ride = player.obj
  w.distance = 9
  w.pitch = 0.28
  w.player.position.copy(player.p)
  let zoom = false,
    progress = 0,
    kills = 0,
    until = 0
  const effects = []
  const flash = new T.SphereGeometry(1, 12, 8),
    ray = new T.CylinderGeometry(0.06, 0.11, 1, 8)
  const up = new T.Vector3(0, 1, 0)
  function effect(geometry, at, color, life, size) {
    const mesh = new T.Mesh(
      geometry,
      new T.MeshBasicMaterial({ color, transparent: true, depthWrite: false })
    )
    mesh.position.copy(at)
    w.scene.add(mesh)
    effects.push({ mesh, life, size, start: w.elapsed })
    return mesh
  }
  w.clean.push(() => {
    flash.dispose()
    ray.dispose()
    model.traverse((part) => {
      if (part.isMesh) part.material.dispose()
    })
  })
  function tell(text) {
    report.textContent = text
    until = w.elapsed + 1.35
  }
  function trace(u) {
    const dir = forward(u.aim)
    const wall = w.physics.pick(point(u.p), dir, 165)
    return shell(u, units, wall?.distance ?? 165)
  }
  function shoot(u) {
    if (u.cd > 0 || u.hp <= 0 || w.complete) return
    const { victim, distance } = trace(u)
    if (u !== player && (!victim || victim.team === u.team)) return
    u.cd = u === player ? reload : u.team === 1 ? 5.4 : 4.8
    u.recoil = 0.39
    const dir = forward(u.aim),
      start = point(u.p).addScaledVector(dir, Math.min(distance, 5))
    const end = point(u.p).addScaledVector(dir, distance)
    const line = effect(ray, start.clone().lerp(end, 0.5), 0xffdf7c, 0.155, 1)
    line.scale.y = start.distanceTo(end)
    line.quaternion.setFromUnitVectors(up, dir)
    effect(flash, start, 0xffefbb, 0.16, 0.91)
    effect(flash, end, 0xffb432, 0.32, 1.26)
    if (!victim || victim.team === u.team) {
      if (u === player) tell(victim ? '友军挡住射界' : distance < 165 ? '命中掩体' : '未命中')
      return
    }
    const hit = damage(u.aim, victim.hull)
    victim.hp = Math.max(0, victim.hp - hit)
    if (victim === player) tell('装甲受损　−' + hit)
    if (u === player) tell((hit === 55 ? '后部穿透' : hit === 40 ? '侧面穿透' : '正面命中') + '　−' + hit)
    if (victim.hp === 0) {
      victim.obj.visible = false
      effect(flash, point(victim.p, 1.35), 0xfc6323, 0.52, 3.7)
      for (let j = 0; j < 6; j++)
        effect(
          flash,
          point(victim.p, 1.5 + j * 0.8).addScaledVector(forward(j * 4), 1.3),
          0x42435a,
          1 + j * 0.16,
          2
        )
      if (u === player) {
        kills++
        w.progress.kills = (w.progress.kills ?? 0) + 1
        w.reward(10)
        w.unlock('cargo')
        tell('击毁敌车　+10 经验')
      }
    }
  }
  w.fire = () => shoot(player)
  w.action = (key) => {
    if (key === 'KeyV') zoom = !zoom
    if (key === 'Space') w.fire()
    return ['KeyV', 'Space', 'KeyF', 'KeyT'].includes(key)
  }
  function drive(u, dt) {
    const delta = forward(u.hull).multiplyScalar(u.speed * dt)
    delta.y = -0.045
    const base = point(u.p, 0.018)
    const { motion } = w.physics.move(base, delta, 'tank', u.hull)
    const x = clamp(u.p.x + motion.x, -55, 55),
      z = clamp(u.p.z + motion.z, -68, 68)
    if (units.some((v) => v !== u && v.hp > 0 && Math.hypot(v.p.x - x, v.p.z - z) < 4.94)) {
      u.speed = 0
      return
    }
    u.p.set(x, 0, z)
  }
  function bot(u, dt) {
    const flank = Math.abs(u.p.z) > 17
    const x = flank ? u.lane : Math.sign(u.lane) * (u.team > 0 ? 8.3 : 5.4)
    const dx = x - u.p.x,
      dz = u.stop - u.p.z
    const heading = Math.atan2(-dx, -dz)
    if (Math.hypot(dx, dz) > 1) {
      u.hull = turn(u.hull, heading, dt * 1.75)
      u.speed = Math.abs(difference(heading, u.hull)) < 0.5 ? 5.8 : 0
      drive(u, dt)
    }
    let best = Infinity,
      target
    for (const v of units) {
      if (v.team === u.team || v.hp <= 0) continue
      const d = v.p.distanceTo(u.p)
      if (d >= best || !w.physics.clear(point(u.p), point(v.p, 1.73))) continue
      best = d
      target = v
    }
    if (!target) return
    const aim = Math.atan2(u.p.x - target.p.x, u.p.z - target.p.z)
    u.aim = turn(u.aim, aim, dt * 1.22)
    if (best < 76 && Math.abs(difference(aim, u.aim)) < 0.05) shoot(u)
  }
  w.drive = (dt, f, r) => {
    if (w.complete) return
    w.yaw += (Number(w.keys.has('KeyQ')) - Number(w.keys.has('KeyE'))) * dt * (zoom ? 0.37 : 1.2)
    player.hull -= r * dt * 1.58
    player.speed = T.MathUtils.damp(player.speed, f * (f < 0 ? 6 : 11), f ? 3.2 : 7, dt)
    player.aim = turn(player.aim, w.yaw, dt * 2.55)
    drive(player, dt)
    w.player.position.copy(player.p)
    if (w.keys.has('Space')) shoot(player)
    for (const u of units) {
      if (u.hp <= 0) continue
      u.cd = Math.max(0, u.cd - dt)
      if (u !== player) bot(u, dt)
      u.obj.rotation.y = u.hull
      u.turret.rotation.y = u.aim - u.hull
      u.recoil *= Math.exp(-dt * 9)
      u.cannon.position.z = -1.39 + u.recoil
    }
    w.health = player.hp
    progress = control(units, progress, dt)
    const end = result(units, progress)
    if (!end) return
    w.complete = end + '　·　击毁 ' + kills
    if (end.startsWith('胜利')) {
      w.progress.wins = (w.progress.wins ?? 0) + 1
      w.bag.峡谷旅行车 = 1
      w.reward(30)
      w.unlock('oval_teal')
      w.complete += '　+30 经验'
    }
  }
  w.prompt = () =>
    '击毁 ' +
    kills +
    '　' +
    (player.cd > 0 ? '装填 ' + player.cd.toFixed(1) + ' 秒' : '主炮就绪') +
    '　' +
    Math.round(Math.abs(player.speed) * 3.6) +
    ' km/h'
  w.ticks.push((t) => {
    for (let i = effects.length - 1; i >= 0; i--) {
      const { mesh, start, size, life } = effects[i]
      const a = (t - start) / life
      if (a >= 1) {
        mesh.removeFromParent()
        mesh.material.dispose()
        effects.splice(i, 1)
      } else {
        mesh.material.opacity = 1 - a
        if (mesh.geometry === flash) {
          mesh.scale.setScalar(size * (0.3 + Math.sqrt(a)))
          mesh.position.y += a * 0.04
        }
      }
    }
    report.hidden = t > until
    const blue = units.filter((u) => u.team === 1 && u.hp > 0).length
    const red = units.filter((u) => u.team === -1 && u.hp > 0).length
    const side = progress > 0 ? '我方' : progress < 0 ? '敌方' : '争夺'
    circle.material.color.set(progress > 0 ? 0x5bffe8 : progress < 0 ? 0xff7355 : 0xffdd74)
    score.textContent =
      '我方  ' +
      blue +
      '　 ⬡ A　' +
      side +
      ' ' +
      Math.floor((Math.abs(progress) / captureTime) * 100) +
      '%　 ' +
      red +
      '  敌方'
  })
  w.view = (camera) => {
    const pitch = clamp(w.pitch, 0.08, 0.56)
    const pivot = point(player.p, 2.8)
    const dir = forward(w.yaw).negate()
    dir.y = Math.tan(pitch)
    dir.normalize()
    const d = zoom ? 0 : w.physics.distance(pivot, dir, w.distance + 2)
    camera.position.copy(pivot).addScaledVector(dir, d)
    camera.fov = zoom ? 25 : 58
    camera.updateProjectionMatrix()
    camera.lookAt(point(player.p, zoom ? 2.28 : 1.45).addScaledVector(forward(w.yaw), zoom ? 42 : 9))
    camera.updateMatrixWorld()
    player.obj.visible = !zoom && d > 3.5
    function locate(label, p) {
      p.project(camera)
      label.hidden = p.z > 1 || p.z < -1 || Math.abs(p.x) > 1 || Math.abs(p.y) > 1
      label.style.left = (p.x + 1) * 50 + '%'
      label.style.top = (1 - p.y) * 50 + '%'
    }
    const { distance, victim } = trace(player)
    locate(sight, point(player.p).addScaledVector(forward(player.aim), Math.min(distance, 110)))
    sight.classList.toggle('locked', !!victim && victim.team !== 1)
    sight.classList.toggle('loading', player.cd > 0)
    for (const u of units.slice(1)) {
      if (!u.hp || !w.physics.clear(camera.position, point(u.p, 1.73))) {
        u.label.hidden = true
        continue
      }
      locate(u.label, point(u.p, u.team === 1 ? 4.35 : 6.55))
      u.label.textContent = (u.team === 1 ? '◆ ' : '▼ ') + Math.ceil(u.hp)
    }
    return d
  }
}
