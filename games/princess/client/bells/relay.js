import { trial, notes } from './trial.mjs'
import { stand, site } from './stand.js'

export const bellMark = {
  x: site[0],
  z: site[1],
  // Approach off-centre so the right post does not obscure the third plate.
  offsetX: 0.8,
  offset: 2.32,
  arrivals: [
    [0.8, 2.32],
    [-1.1, 1.32],
    [-1.8, 2.35],
    [0.38, 1.05],
    [0.44, 3.48],
    [-2.02, 3.54],
  ],
  yaw: -0.12,
  pitch: 0.26,
  name: '钟声接力',
  category: '城堡',
  note: '钟架旁按 F 开始练习，训练场内按 J 选钟或续练。',
}

export function relay(w, targets, map, assets, clock) {
  const game = trial(clock)
  const plates = w.range.plates
  const stage = stand(w, plates, assets)
  const nearby = () => !w.vault && w.near(...site, 13)
  const byRail = () => nearby() && w.near(...site, 2.6)
  const onFoot = () => !w.rider?.mounted && !w.gather.active && !w.placing && !w.swim && !w.vault
  const best = () => w.progress.bellBest ?? 0
  const next = () => (game.state?.phase === 'shoot' ? game.state.sequence[game.state.step] : -1)
  let pendingBest = 0,
    finishedUntil = 0
  let room
  const self = () => room?.self ?? 'local'
  const inTeam = () => game.state?.team.includes(self())
  function turn() {
    const s = game.state
    return s?.team[(s.round + Number(s.phase === 'shoot')) % s.team.length]
  }
  function record() {
    pendingBest = Math.max(pendingBest, game.state?.best ?? 0)
    const previous = best()
    if (pendingBest <= previous) {
      pendingBest = 0
      return
    }
    w.progress.bellBest = pendingBest
    try {
      w.save()
      pendingBest = 0
    } catch {
      w.progress.bellBest = previous
    }
  }
  function refresh() {
    if (w.target?.practice) targets.clear()
    stage.update(w.elapsed, next())
    if (game.state?.phase === 'done') finishedUntil = w.elapsed + 6
    if (inTeam() && (game.state.phase === 'failed' || game.state.phase === 'done')) record()
  }
  function send(kind, index) {
    if (room?.hosting) room.broadcast({ bell: game.state ?? null, seconds: game.seconds(), kind, index })
  }
  function expire() {
    if (room && !room.hosting) return false
    if (!game.expire()) return false
    refresh()
    send()
    return true
  }
  function request(kind, index) {
    if (kind !== 'leave' && (!nearby() || !onFoot())) return
    if (room) room.request({ bell: kind, index })
    else perform('local', kind, index)
  }
  function perform(actor, kind, index) {
    if (expire() || !game.command(actor, kind, index)) return
    effects(kind, index)
    send(kind, index)
  }
  function effects(kind, index) {
    if (kind === 'start' || kind === 'invite') {
      for (const f of plates) {
        f.health = 1
        f.start = null
        f.disc.rotation.x = 0
        f.disc.position.y = 1.32
      }
    }
    if (kind === 'ring' || (kind === 'hit' && game.state.phase !== 'failed')) stage.ring(index)
    refresh()
  }
  function reset() {
    game.restore(null, 0)
    refresh()
  }
  function online(session) {
    room = session
    reset()
    return {
      joined: () => send(),
      dropped(id) {
        if (room.hosting && game.state?.team.includes(id)) {
          reset()
          send()
        }
      },
      request(id, msg) {
        const m = room.members.get(id)
        if (!msg || !m || !['start', 'invite', 'join', 'ring', 'hit', 'retry', 'leave'].includes(msg.bell))
          return
        if (
          msg.bell !== 'leave' &&
          (!m.ready ||
            !['walk', 'jump'].includes(m.mode) ||
            Math.hypot(m.target.x - site[0], m.target.z - site[1]) > 13.01)
        )
          return
        perform(id, msg.bell, msg.index)
      },
      apply(msg) {
        if (!msg || !Number.isFinite(msg.seconds) || msg.seconds < 0 || msg.seconds > 120) return
        const s = msg.bell
        if (s === null) return reset()
        if (
          !s ||
          !['invite', 'bell', 'shoot', 'failed', 'done'].includes(s.phase) ||
          !Array.isArray(s.team) ||
          ![1, 2].includes(s.team.length) ||
          !s.team.every((id) => room.members.has(id)) ||
          ![0, 1, 2].includes(s.round) ||
          ![0, 1, 2].includes(s.step) ||
          !Number.isInteger(s.best) ||
          s.best < 0 ||
          s.best > 6 ||
          !Array.isArray(s.sequence) ||
          ![0, 3].includes(s.sequence.length) ||
          !s.sequence.every((i) => [0, 1, 2].includes(i))
        )
          return
        game.restore(s, msg.seconds)
        effects(
          [0, 1, 2].includes(msg.index) || ['start', 'invite'].includes(msg.kind) ? msg.kind : undefined,
          msg.index
        )
      },
      sync: expire,
      dispose() {
        room = null
        reset()
      },
    }
  }
  function status() {
    const s = game.state
    if (!s) return ''
    const round = '第 ' + (s.round + 1) + ' 轮'
    if (s.phase === 'done') return '钟声合奏完成　最长连段 ' + s.best
    if (s.phase === 'failed' && !inTeam()) return round + '　接力中断，等待队员续练'
    if (s.phase === 'failed')
      return round + ' 第 ' + (s.step + 1) + ' 靶中断　最长连段 ' + s.best + '　J 续练'
    const time = '　' + game.seconds() + ' 秒'
    if (s.phase === 'invite')
      return (inTeam() ? '等待队友加入' : room.members.get(s.team[0])?.name + ' 邀请你按 J 加入接力') + time
    if (turn() !== self())
      return (
        round +
        '　等待 ' +
        (room?.members.get(turn())?.name || '队友') +
        (s.phase === 'bell' ? ' 敲钟' : ' 命中' + notes[next()] + '靶 ' + (s.step + 1) + ' / 3') +
        time
      )
    if (s.phase === 'bell') return round + '　Tab 选钟 · E 敲响　或按 J 选起音' + time
    const tip = w.combat.store.current().equipped === 0 ? 'F2 或 F3 切换装备' : 'Tab 选靶 · E 命中'
    return round + '　' + notes[next()] + '靶 ' + (s.step + 1) + ' / 3　' + tip + time
  }
  function prompt() {
    if (!onFoot() || !nearby()) return ''
    if (game.active() || (game.state && (byRail() || w.elapsed < finishedUntil)))
      return status() + (pendingBest ? '　成绩未保存' : '')
    if (byRail()) return 'F　钟声接力'
    return ''
  }
  function panel() {
    expire()
    const actions = []
    if (!nearby()) actions.push(['标记钟架', () => map.open(bellMark)])
    else if (onFoot()) {
      if (!game.active()) actions.push(['单人练习', () => request('start')])
      if (room && !game.active()) actions.push(['邀请队友', () => request('invite')])
      if (room && !inTeam() && game.state?.phase === 'invite')
        actions.push(['加入接力', () => request('join')])
      if (turn() === self() && game.state?.phase === 'bell')
        notes.forEach((name, i) => actions.push(['敲响' + name + '钟', () => request('ring', i)]))
      if (inTeam() && game.state?.phase === 'failed')
        actions.push(['从中断的那一靶继续', () => request('retry')])
    }
    if (pendingBest)
      actions.push([
        '重试保存',
        () => {
          record()
          panel()
        },
      ])
    if (inTeam() && game.active()) actions.push(['结束这场接力', () => request('leave')])
    const lines = [['个人最长连段', best() + ' / 6']]
    if (game.state) lines.push(['本次练习', status()])
    if (pendingBest) lines.push(['保存失败', pendingBest + ' 连段未保存，请检查存储空间后重试'])
    w.panel({
      title: '钟声接力',
      body: '双人时一人敲钟，另一人击靶，第二轮交换。敲钟选择起音，再按亮起的顺序击中三面彩靶。第一轮顺序，第二轮逆序。每靶限时 18 秒。按 F2 或 F3，Tab 选择目标，E 命中。',
      lines,
      actions,
    })
  }
  function action(k) {
    if (!onFoot()) return false
    if ((k === 'KeyF' && byRail()) || (k === 'KeyJ' && nearby())) {
      panel()
      return true
    }
    return false
  }
  function strike(f) {
    if (!game.active() || f.index === 3) return false
    if (!nearby() || turn() !== self()) return true
    if (f.bell) request('ring', f.index)
    else if (w.combat.store.current().equipped !== 0) request('hit', f.index)
    else targets.clear()
    return true
  }
  w.ticks.push((t) => {
    expire()
    stage.update(t, next())
    if (!game.active() || !nearby()) return
    w.practice =
      turn() !== self()
        ? []
        : game.state.phase === 'bell'
          ? stage.bells
          : game.state.phase === 'shoot'
            ? plates
            : []
  })
  return { action, prompt, panel, strike, active: game.active, online }
}
