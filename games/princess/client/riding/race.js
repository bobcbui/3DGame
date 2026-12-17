import * as T from 'three/webgpu'
import course from '../../../../content/rules/course.json' with { type: 'json' }
import { atStart, checkpoint, competition, podium, runnerId } from './competition.ts'
import { surface } from '../terrain.js'
import { gap } from './trail.js'

const modes = ['步行', '骑马', '驾车']
const titles = ['马场北口', '一号障碍', '三号障碍', '风铃营地', '石滩浅渡', '风铃营地', '马厩风向旗']
const seconds = (ms) => (ms / 1000).toFixed(2) + ' 秒'

// The first two checkpoints require an airborne crossing. The other four
// are ordinary rings including the return visit to the same camp.
export function courseRun(w, book, source, save, clock = () => performance.now()) {
  const p = w.player.position
  const camp = w.atlas.camps[0]
  const gates = [
    [course.start[0], course.start[1] - 7],
    course.jumps[0],
    course.jumps[2],
    camp,
    [-262, -1640],
    camp,
    [21, 12],
  ]
  const sample = { name: '风向旗与浅渡', mode: 1, revision: 1, gates, jumps: [1, 2] }
  let selected = 0,
    session,
    room,
    pending = false
  const local = () => w.progress.riding.routes ?? []
  const builtIn = () => ({ ...sample, best: w.progress.riding.best, scores: w.progress.riding.scores })
  const courses = () => [builtIn(), ...local()]
  const guest = () => room && !room.hosting
  const list = () => (guest() ? session.entries : courses())
  const route = () => (guest() ? session.entries[selected] : selected ? local()[selected - 1] : builtIn())
  const count = () => Math.max(0, list().length - 1)
  const label = () =>
    !selected
      ? titles[index]
      : index === 0
        ? '路线起点'
        : index === route().gates.length - 1
          ? '终点'
          : '第 ' + index + ' 旗'
  const bestTime = () => route().best
  const mode = () =>
    w.vault || w.transit?.active || w.health <= 0 ? -1 : w.ride ? 2 : w.rider.mounted ? 1 : 0
  const standard = source.clone()
  const marker = new T.Group()
  marker.add(standard)
  const ring = new T.Mesh(new T.RingGeometry(0.966, 1, 64), new T.MeshBasicMaterial({ side: T.DoubleSide }))
  ring.rotation.x = -Math.PI / 2
  ring.position.y = 0.14
  marker.add(ring)
  marker.visible = false
  w.scene.add(marker)
  let index = -1,
    start = 0
  const last = new T.Vector3()
  const jumping = () => route().jumps.includes(index)
  const active = () => index > 0 || pending
  const canStart = () => !active() && !!route() && atStart(route(), p, mode())
  function mark(i) {
    index = i
    marker.visible = i >= 0
    if (i < 0) return
    const [x, z] = route().gates[i]
    marker.position.set(x, w.elevation(x, z), z)
    ring.scale.setScalar(jumping() ? 2 : 4)
    ring.material.color.setHex(jumping() ? 0xffb869 : 0x72ffe1)
    standard.position.x = jumping() ? 2 : 0
  }
  function cancel() {
    if (active() && guest()) room.request({ course: 'cancel' })
    if (active()) book.message('已结束本次路线挑战')
    pending = false
    mark(-1)
  }
  function begin() {
    if (!canStart()) return
    last.copy(p)
    start = clock()
    if (guest()) {
      let runner = w.progress.riding.runner
      if (!runnerId(runner)) {
        runner = Array.from(crypto.getRandomValues(new Uint32Array(4)), (v) =>
          v.toString(16).padStart(8, '0')
        ).join('')
        if (!save({ runner })) return
      }
      pending = true
      room.request({ course: 'start', slot: selected, runner })
    } else mark(1)
  }
  function step() {
    if (!active()) return
    if (guest()) {
      if (mode() !== route().mode || gap(last, p) > 25 || (pending && clock() - start > 5000))
        return cancel()
      last.copy(p)
      return
    }
    const next = checkpoint(route(), index, last, p, mode(), w.elevation)
    if (next < 0) return cancel()
    last.copy(p)
    if (next === index) return
    if (next < route().gates.length) return mark(next)
    const ms = Math.max(1, Math.round(clock() - start))
    const best = bestTime()
    mark(-1)
    const improved = !best || ms < best
    const { name, trial } = route()
    if (improved) {
      const patch = selected
        ? {
            routes: local().map((row, i) =>
              i === selected - 1 ? { ...row, best: ms, trial: false } : row
            ),
          }
        : { best: ms }
      if (!save(patch)) return
      session?.update(selected)
    }
    book.message(
      (trial ? '试跑完成，已收录　' : '') + name + '　' + seconds(ms) + (improved ? '　个人最佳' : '')
    )
  }
  function select(i) {
    if (active() || !list()[i]) return
    mark(-1)
    selected = i
    panel()
  }
  function discard() {
    if (guest() || active() || !route()?.trial) return
    if (save({ routes: local().filter((_, i) => i !== selected - 1) })) {
      session?.discarded(selected)
      select(0)
    }
  }
  function panel() {
    if (!route()) return book.message('正在接收房主的路线册，请稍后再试')
    const showing = session,
      choice = selected
    const leaderboard = {
      subscribe: session?.subscribe,
      read: () => {
        if (session !== showing || selected !== choice || !route()) return []
        return guest() ? route().top : podium(route(), room?.members.get(room.self)?.name ?? '我')
      },
    }
    const best = bestTime()
    const row = route()
    const actions = []
    const extra = count()
    if (active()) actions.push(['退出当前路线', cancel])
    else {
      actions.push(index === 0 ? ['取消起点标记', cancel] : ['标记起点', () => mark(0)])
      if (canStart()) actions.push([row.trial ? '开始试跑' : '开始挑战', begin])
      if (extra) {
        actions.push(['切换路线与版本', () => choose(Math.floor(selected / 6))])
        if (row.trial)
          actions.push([
            '清除旧试跑',
            () =>
              w.panel({
                title: '清除旧试跑',
                body: '从本机路线册清除「' + row.name + '」的试跑草稿？原版存档保持不变。',
                actions: [
                  ['保留草稿', panel],
                  ['确认清除', discard],
                ],
              }),
          ])
      }
    }
    const lines = selected
      ? [
          ['起点', modes[row.mode] + '到标记 6 米内，按 J 开始'],
          ['旗点', '按顺序通过 ' + (row.gates.length - 1) + ' 面旗，中途切换交通方式或传送会结束挑战'],
          ['跳跃', row.jumps.length ? '需腾空通过第 ' + row.jumps.join('、') + ' 旗' : '无需跳跃'],
        ]
      : [
          ['起点', '骑马到马场北口 6 米内，按 J 开始'],
          ['前两旗', '跳过一号、三号障碍'],
          ['折返', '风铃营地 → 石滩浅渡 → 风铃营地'],
          ['终点', '马厩风向旗　中途下马或传送会结束挑战'],
        ]
    if (!guest())
      lines.push([
        '个人最佳',
        best ? seconds(best) : row.trial ? '完成试跑后收录到本机路线册' : '暂无完赛纪录',
      ])
    if (guest()) lines.push(['房主路线册', session.ready ? '成绩由房主计时并保存' : '正在同步路线版本'])
    w.panel({
      title: '庄园路线册',
      body: describe(row),
      lines,
      actions,
      leaderboard: !row.trial && (room || row.scores?.length) ? leaderboard : undefined,
    })
  }
  function describe(row) {
    return (
      (row.trial ? '试跑 · ' : '') +
      row.name +
      '　·　' +
      modes[row.mode] +
      '　·　第 ' +
      row.revision +
      ' 版'
    )
  }
  function choose(page) {
    const rows = list()
    const first = page * 6
    const actions = rows
      .slice(first, first + 6)
      .map((row, i) => [first + i + 1 + '　' + describe(row), () => select(first + i)])
    if (page > 0) actions.push(['上一页', () => choose(page - 1)])
    if (first + 6 < rows.length) actions.push(['下一页', () => choose(page + 1)])
    actions.push(['返回路线册', panel])
    w.panel({
      title: '切换路线与版本',
      body: guest() ? '房主已公开的路线，每个版本单独排名。' : '每个版本单独记录个人最佳用时。',
      actions,
    })
  }
  function hint() {
    if (pending) return '正在确认路线起点…'
    if (index < 0) return ''
    const target = marker.position
    const yaw = Math.atan2(target.x - p.x, p.z - target.z) + w.yaw
    const arrow = ['↑', '↗', '→', '↘', '↓', '↙', '←', '↖'][
      ((Math.round((yaw * 4) / Math.PI) % 8) + 8) % 8
    ]
    const text =
      index === 0
        ? '起点　J 挑战'
        : index + ' / ' + (route().gates.length - 1) + '　' + ((clock() - start) / 1000).toFixed(1) + ' 秒'
    return (
      text +
      '　' +
      (jumping() ? '跳过' : '') +
      label() +
      '　' +
      arrow +
      ' ' +
      Math.round(gap(p, target)) +
      ' 米'
    )
  }
  function marks() {
    if (index < 0) return []
    return [
      {
        name: selected ? route().name + ' · ' + label() : label(),
        category: '马场',
        x: marker.position.x,
        z: marker.position.z,
        note: active() ? '当前路线旗点　传送将结束挑战' : '路线起点　' + modes[route().mode] + '按 J 开始',
      },
    ]
  }
  function online(link) {
    const previous = selected
    cancel()
    room = link
    selected = 0
    session = competition(link, {
      courses,
      clock,
      height: (x, z) => (w.vault ? surface(w.physics.compute, x, z) : w.elevation(x, z)),
      commit(i, scores) {
        return save(
          i === 0 ? { scores } : { routes: local().map((r, n) => (n === i - 1 ? { ...r, scores } : r)) }
        )
      },
      advance(slot, next, text) {
        if (!active() || slot !== selected) return
        if (next === 1) start = clock()
        pending = false
        mark(next)
        if (text) book.message(text)
      },
    })
    return {
      ...session,
      dispose() {
        session.close()
        session = room = null
        pending = false
        mark(-1)
        selected = link.hosting ? selected : previous
      },
    }
  }
  return {
    panel,
    step,
    cancel,
    hint,
    marks,
    active,
    marker,
    canStart,
    online,
    count,
    get visiting() {
      return !!guest()
    },
  }
}
