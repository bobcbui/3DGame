import * as T from 'three/webgpu'
import {
  gates,
  points,
  approach,
  seconds,
  playback,
  recorder,
  recordLap,
} from '../../shared/garage/records.mjs'

// Five equal parameter steps per section match the estate's cubic_interpolate path.
export const circuit = new T.CatmullRomCurve3(
  points.map(([x, z]) => new T.Vector3(x, 0, z)),
  true,
  'catmullrom'
)
  .getPoints(points.length * 5)
  .map((v) => [v.x, v.z])
const route = [...approach, ...circuit.slice(1)]

export function race(w, book, motor, save, now = () => performance.now()) {
  const mark = new T.Group()
  const hoop = new T.Mesh(
    new T.TorusGeometry(2.65, 0.09, 8, 48, Math.PI),
    new T.MeshBasicMaterial({ color: 0xffd76b })
  )
  mark.add(hoop)
  const pointer = new T.Mesh(new T.ConeGeometry(0.35, 0.58, 4), hoop.material)
  pointer.position.y = 3.42
  pointer.rotation.z = Math.PI
  mark.add(pointer)
  mark.visible = false
  w.scene.add(mark)
  const glass = new T.MeshBasicMaterial({
    color: 0x55dcf0,
    opacity: 0.32,
    transparent: true,
    depthWrite: false,
  })
  w.clean.push(() => glass.dispose())
  let run,
    gate = 0,
    ghost,
    replay,
    start = 0,
    complete = false
  const p = w.player.position
  const heights = gates.map(([x, z]) => w.elevation(x, z) + 0.16)
  function clear() {
    ghost?.removeFromParent()
    run = ghost = replay = undefined
    gate = 0
    complete = false
    mark.visible = false
  }
  function begin() {
    const data = w.progress.garage
    const path = data?.laps?.[motor.id]?.last?.path
    start = now()
    gate = 1
    run = recorder()
    run.sample(0, p, w.ride.rotation.y)
    if (data?.ghost !== false && path?.length > 1) {
      ghost = w.ride.clone()
      ghost.name = '上一圈影子车'
      ghost.traverse((o) => {
        if (o.isMesh) {
          o.material = glass
          o.castShadow = false
        }
      })
      w.scene.add(ghost)
      replay = playback(path, ghost)
    }
    book.message('湖岸环道　计时开始　沿赛道穿过金色拱门')
  }
  function update() {
    if (!w.ride || w.vault || w.rider.race.active() || w.progress.courier?.order?.stage === 'loaded') {
      if (mark.visible || run || complete) clear()
      return
    }
    const near = w.near(...gates[0], 6)
    if (complete && !near) complete = false
    if (!run && !complete && near) begin()
    if (run) {
      const ms = Math.max(1, Math.round(now() - start))
      replay?.(ms)
      const yaw = w.ride.rotation.y
      if (w.near(...gates[gate], 6.8)) {
        if ([2, 4, 5].includes(gate)) {
          const split = ms - run.sectors.reduce((a, b) => a + b, 0)
          const old = w.progress.garage?.laps?.[motor.id]?.last?.sectors?.[run.sectors.length]
          run.sectors.push(split)
          const difference =
            old === undefined
              ? ''
              : '　较上圈' + (split <= old ? '快' : '慢') + seconds(Math.abs(split - old)) + ' 秒'
          const text = '第 ' + run.sectors.length + ' 段 ' + seconds(split) + ' 秒' + difference
          if (gate === 5) {
            const data = recordLap(w.progress.garage ?? {}, motor.id, run.finish(ms, p, yaw))
            clear()
            complete = true
            if (save(data)) book.message('完成湖岸环道　' + seconds(ms) + ' 秒　' + text)
            return
          }
          book.message(text)
        }
        gate++
      }
      run.sample(ms, p, yaw)
    }
    mark.visible = !complete && !!guide()
    if (mark.visible) {
      const [x, z] = gates[gate]
      const [ax, az] = circuit[(gate % 5) * 10 + 1]
      mark.position.set(x, heights[gate], z)
      mark.rotation.y = Math.atan2(ax - x, az - z)
      pointer.rotation.y = w.elapsed * 2.1
    }
  }
  function guide() {
    if (
      !w.ride ||
      w.rider.race.active() ||
      (!run && (w.progress.courier?.order || !w.near(...points[0], 620)))
    )
      return
    const [x, z] = gates[gate]
    return { path: route, target: { x, z } }
  }
  function hint() {
    if (!mark.visible) return ''
    const [x, z] = gates[gate]
    const title = gate
      ? '环道 ' + seconds(now() - start) + ' 秒　' + (gate === 5 ? '终点' : '检查点 ' + gate + ' / 4')
      : '湖岸环道起点'
    return title + '　' + Math.round(Math.hypot(x - p.x, z - p.z)) + ' 米'
  }
  w.ticks.push(update)
  function startRace() {
    if (!w.ride || run || w.rider.race.active() || w.progress.courier?.order?.stage === 'loaded') return
    if (!w.near(...gates[0], 8)) return book.message('请先驶至湖岸环道起点')
    complete = false
    begin()
  }
  return { clear, guide, hint, startRace }
}
