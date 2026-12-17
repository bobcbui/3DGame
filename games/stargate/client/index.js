import * as T from 'three/webgpu'
import { stage } from '@niumaverse/engine/assets/assets.js'
import { place, circle, enemy, chase } from '@niumaverse/gameplay/encounters.js'
export async function create(w) {
  const [base, bot, friend, tower] = await Promise.all([
    stage('stargate', w.physics),
    stage('robot'),
    stage('friend'),
    stage('tower'),
  ])
  w.scene.add(base)
  w.spawn(0, 35)
  const sites = [
    [0, 16],
    [-26, 0],
    [0, -26],
    [26, 0],
  ].map(([x, z], i) => {
    const ring = circle(w, x, z, 5.2, 0xff665a)
    const guards = [-1, 1].map((s) => enemy(w, bot, x + s * 3.1, z + 1, 3, 1.1))
    return { x, z, ring, guards, progress: 0, name: 'ABCD'[i] }
  })
  w.buildings = base.userData.boxes
  w.markers = sites
  const close = () => sites.find((s) => w.near(s.x, s.z, 5.2))
  const sentries = []
  w.build = (ally) => {
    const site = close()
    if (!site || site.progress < 3 || site[ally ? 'friend' : 'tower']) return
    const obj = place(w, ally ? friend : tower, site.x + (ally ? -2 : 2), site.z, ally ? 1.3 : 0)
    site[ally ? 'friend' : 'tower'] = obj
    sentries.push({ obj, ally, wait: 0 })
  }
  w.ticks.push((t, dt) => {
    for (const obj of base.children) {
      if (!obj.name.startsWith('Wheel')) continue
      const pivot = new T.Vector3(0, 10.9, 0),
        i = Number(obj.name.slice(5))
      obj.rotation.set(0.8 + i * 0.7, t * (i + 1) * 0.18, i * 0.75)
      obj.position.copy(pivot).sub(pivot.applyQuaternion(obj.quaternion))
    }
    for (const f of w.enemies) chase(w, f, dt, 1.75, 13)
    const site = close()
    if (site && site.progress < 3 && !site.guards.some((f) => f.obj.visible)) {
      site.progress += dt
      if (site.progress >= 3) {
        site.ring.material.color.set(0x43ffc9)
        w.reward(15, '星门晶核')
        if (sites.every((s) => s.progress >= 3)) w.complete = '四区已接管'
      }
    }
    for (const s of sentries) {
      s.wait -= dt
      if (s.ally) s.obj.position.lerp(w.player.position.clone().add(new T.Vector3(-1.4, 1.5, 1.4)), dt * 2)
      const target = w.enemies.find((f) => f.obj.visible && f.obj.position.distanceTo(s.obj.position) < 16)
      if (target && s.wait <= 0) {
        w.pulse(s.obj.position, target)
        s.wait = 1.05
      }
    }
  })
  w.prompt = () => {
    const s = close(),
      n = sites.filter((o) => o.progress >= 3).length
    return (
      '占领 ' +
      n +
      '/4   ·   ' +
      (s
        ? s.progress >= 3
          ? 'B 建塔   G 友方机器人'
          : s.guards.some((f) => f.obj.visible)
            ? '击退 ' + s.name + ' 区守卫'
            : '正在接管 ' + Math.floor((s.progress * 100) / 3) + '%'
        : '前往彩色控制环   ·   单击释放脉冲')
    )
  }
}
