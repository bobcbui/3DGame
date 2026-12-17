import { glb } from '@niumaverse/engine/assets/assets.js'
import { district } from './district.js'
import { figure, advance } from './infected.js'
import { roundTimer, stats, phaseChange, clearWave, waveCount } from './horde.js'

export async function create(w) {
  const [city, crate, van] = await Promise.all(['ruin_district', 'market_crates', 'car'].map(glb))
  startSession(w, city, crate, van)
}
export function startSession(w, city, crate, van) {
  const { gates, survivors, caches, locks, supplies } = district(
    w,
    city,
    crate,
    van,
    figure({ scale: 0.91 })
  )
  const timer = roundTimer(),
    s = timer.state
  let kills = 0,
    points = 500,
    level = 1,
    scrap = 0,
    fuel = 100,
    rescued = 0,
    outside = false
  let alert = '',
    until = 0,
    regen = 0,
    nextAmbient = 0,
    boss,
    summons = 0,
    summonAt = 0
  const models = new Map(),
    perks = new Set()
  const kit = '废墟急救包'
  const costs = [0, 0, 4, 7, 10]
  const p = w.player.position
  const show = (text) => {
    alert = text
    until = w.elapsed + 2.1
  }
  w.power = 45
  w.interval = 0.18
  const near = (arr, r) =>
    arr.find(
      (site) =>
        site.object?.visible !== false && Math.abs((site.y ?? 0) - p.y) < 2 && w.near(site.x, site.z, r)
    )
  const gateNear = () =>
    gates.find((g) => {
      const { x, z } = outside ? g.exit : g
      return p.y < 2 && w.near(x, z, 4.8)
    })
  const visible = () => w.enemies.filter((f) => f.obj.visible)
  function spawn(kind, lane = -1, at, ambient = false) {
    const data = stats(kind, s.wave)
    let f = w.enemies.find((f) => !f.obj.visible && f.kind === kind)
    if (!f) {
      if (!models.has(kind)) models.set(kind, figure(data))
      f = { obj: models.get(kind).clone() }
      w.scene.add(f.obj)
      w.enemies.push(f)
    }
    Object.assign(f, data, { lane, ambient, wait: 0, windup: 0, routeAt: 0, goal: null })
    f.obj.visible = true
    if (at) f.obj.position.copy(at)
    else {
      const g = gates[lane],
        offset = 2.35 + ((s.spawned % 3) - 1) * 0.58
      f.obj.position.set(g.x + g.dx * offset, 0.08, g.z + g.dz * offset)
    }
    if (f.boss) {
      boss = f
      show(f.title + ' 出现')
    }
  }
  w.onPulse = (f) => {
    points += 10
    const n = phaseChange(f)
    if (n) {
      summons += n
      summonAt = w.elapsed + 0.25
      show(f.title + ' · 第 ' + f.phase + ' 阶段')
    }
  }
  w.defeated = (f) => {
    kills++
    points += f.points
    if (f === boss) {
      boss = null
      summons = 0
    }
    if (kills === 1) w.unlock('navy_cap')
    if (kills === 10) w.unlock('night_jacket')
    w.reward(1)
  }
  function heal() {
    if (w.health >= 100) return show('生命已满')
    if (!w.bag[kit]) return show('背包里没有急救包')
    if (!--w.bag[kit]) delete w.bag[kit]
    w.health = Math.min(100, w.health + 45)
    w.save()
    show('已使用急救包')
  }
  function portal() {
    const g = gateNear()
    if (w.ride || !g) return show('靠近城门按 E 往返外环')
    outside = !outside
    if (outside) p.set(g.exit.x, 0.16, g.exit.z)
    else p.set(g.x - g.dx * 1.4, 0.16, g.z - g.dz * 1.4)
    w.yaw = Math.atan2(-g.dx, -g.dz) + (outside ? 0 : Math.PI)
    w.vy = 0
    nextAmbient = w.elapsed + 2
    show(outside ? '汐港外环 · M 地图寻找幸存者' : '已返回堡垒 · U 加固')
  }
  function upgrade() {
    if (outside) return show('回到堡垒后可加固防线')
    if (level >= 4) return show('堡垒已满级')
    if (scrap < costs[level + 1]) return show('需要废钢 ×' + costs[level + 1] + '　已有 ' + scrap)
    scrap -= costs[++level]
    points += 120 * level
    for (const g of gates) g.hp = 4 * level
    show('堡垒 Lv.' + level + ' · 四门已修复')
  }
  function interact() {
    if (w.ride || w.vehicleNear()) {
      w.toggleVehicle()
      return
    }
    const survivor = near(survivors, 3.2),
      cache = near(caches, 3),
      lock = near(locks, 4.8),
      gate = gateNear()
    if (survivor) {
      survivor.show(false)
      rescued++
      return show('已救援 ' + rescued + ' / 3 · 东侧救援车集合')
    }
    if (cache) {
      cache.show(false)
      cache.until = w.elapsed + 92
      if (cache.name === '燃油') fuel = Math.min(100, fuel + cache.amount)
      else if (cache.name === '废钢') scrap += cache.amount
      else if (cache.name === kit) {
        w.bag[kit] = (w.bag[kit] ?? 0) + 1
        w.save()
      } else w.power += 15
      return show(cache.name + ' ×' + cache.amount)
    }
    if (lock) {
      if (points < lock.price) return show('需要 ' + lock.price + ' 积分')
      points -= lock.price
      lock.open()
      return show(lock.label)
    }
    if (gate && !outside) {
      if (gate.hp >= 4 * level) return show('屏障完好')
      if (w.near(gate.x, gate.z, 0.75)) return show('请退后一步再修复')
      gate.hp++
      return show(gate.name + ' · 耐久 ' + gate.hp + '/' + 4 * level)
    }
    if (near(supplies, 3)) {
      if (points < 250) return show('需要 250 积分')
      points -= 250
      w.bag[kit] = (w.bag[kit] ?? 0) + 1
      w.save()
      show('获得急救包 ×1')
    }
  }
  const names = ['疾行饮剂', '快速充能', '双发药剂']
  function drink() {
    const index = supplies.indexOf(near(supplies, 3))
    if (index < 0) return show('请前往补给站')
    if (perks.has(index)) return show('已拥有该增益')
    if (points < 1500) return show('需要 1500 积分')
    perks.add(index)
    points -= 1500
    if (index === 0) w.pace = 1.3
    if (index === 1) w.interval = 0.12
    if (index === 2) w.power *= 2
    show('获得 ' + names[index])
  }
  const keys = { KeyE: portal, KeyF: interact, KeyP: drink, KeyU: upgrade, Digit5: heal, KeyG: timer.start }
  w.action = (k) => {
    if (k === 'KeyT') {
      if (w.ride) w.toggleVehicle()
      if (w.ride) return true
      outside = false
    }
    if (!keys[k]) return false
    keys[k]()
    return true
  }
  w.ticks.push((t, dt) => {
    const current = visible(),
      ambient = current.filter((f) => f.ambient).length
    timer.tick(dt, current.length - ambient, ambient, spawn, (wave) => {
      clearWave(w, wave)
      show('守住第 ' + wave + ' 波　·　最高 ' + w.progress.best + ' 波')
    })
    if (summons && boss && t >= summonAt) {
      spawn('runner', boss.lane, boss.obj.position)
      summons--
      summonAt = t + 1
    }
    if (outside && t >= nextAmbient && ambient < (s.rest ? 10 : 15)) {
      nextAmbient = t + Math.max(1.25, 2.6 - s.wave * 0.035)
      const point = p.clone()
      const dx = Math.abs(p.x) > 34 ? 0 : 1
      point.x += dx * (p.x > 0 ? -12 : 12)
      point.z += (1 - dx) * (p.z > 0 ? -12 : 12)
      point.y = 0.1
      spawn('runner', -1, point, true)
    }
    const health = w.health
    for (const f of current) {
      if (f.ambient !== outside && (f.ambient || !gates[f.lane]?.hp)) continue
      advance(w, f, gates[f.lane], dt)
    }
    if (w.health < health) regen = t + 5
    else if (t >= regen) w.health = Math.min(100, w.health + 25 * dt)
    for (const g of gates) g.update(4 * level)
    for (const c of caches)
      if (c.until && t >= c.until) {
        c.show(true)
        c.until = 0
      }
    if (w.ride) {
      fuel = Math.max(0, fuel - Math.abs(w.speed) * dt * 0.055)
      if (rescued === 3 && w.near(54, -8, 5.2)) {
        w.complete = '三名幸存者已撤离 · 坚守 ' + s.wave + ' 波'
        w.reward(100, '救援徽章')
      }
    }
    w.outOfFuel = fuel <= 0
  })
  w.prompt = () => {
    if (w.elapsed < until) return alert
    if (w.ride) return '救援 ' + rescued + '/3　燃油 ' + Math.ceil(fuel) + '　F 下车　东侧撤离'
    const gate = gateNear(),
      cache = near(caches, 3),
      lock = near(locks, 4.8),
      supply = near(supplies, 3)
    if (w.vehicleNear()) return 'F 驾驶救援车'
    if (near(survivors, 3.2)) return 'F 救援幸存者'
    if (cache) return 'F 搜集' + cache.name
    if (lock) return 'F ' + lock.label + '　' + lock.price + ' 分'
    if (supply) return 'F 兑换急救包 250　P ' + names[supplies.indexOf(supply)] + ' 1500　积分 ' + points
    if (gate)
      return outside ? 'E 返回堡垒' : gate.name + ' ' + gate.hp + '/' + 4 * level + '　F 修复　E 前往外环'
    if (outside) return '外环救援 ' + rescued + '/3　废钢 ' + scrap + '　F 交互　E 城门返回'
    const phase = s.rest
      ? '第 ' + (s.wave + 1) + ' 波倒计时 ' + Math.ceil(s.rest) + '　G 开始'
      : '第 ' + s.wave + ' 波　' + s.spawned + '/' + waveCount(s.wave)
    return (
      phase +
      '　积分 ' +
      points +
      '　' +
      (boss
        ? boss.title + ' ' + boss.health + '/' + boss.maximum
        : '击退 ' + kills + '　城门 E 外出　5 急救')
    )
  }
}
