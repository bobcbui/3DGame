import { cast, record, sites, species } from '../../shared/angling/catch.mjs'
import { banks, fishHeight, tankPoint, water } from './water.js'
import { castleY } from '../../shared/home/catalog.mjs'

const size = (fish) => fish.length.toFixed(1) + ' 厘米'
const label = (fish) => species[fish.species] + ' · ' + size(fish)
export async function angling(w, book, map, load) {
  const graphics = await water(w, load)
  const p = w.player.position,
    origin = p.clone()
  const marks = banks.map((bank, i) => ({
    ...bank,
    name: sites[i],
    category: '垂钓',
    note: '站稳后按 F 选择水纹抛竿',
  }))
  const [x, z] = tankPoint
  marks.push({
    x,
    z,
    // Stand between the tank and the staircase, with the fish beside the avatar.
    offset: -0.8,
    offsetX: -0.9,
    yaw: Math.atan2(-0.9, -0.8) + 0.5,
    pitch: 0.31,
    focusY: fishHeight,
    name: '客厅水族缸',
    category: '垂钓',
    note: '按 F 选择展示的鱼',
  })
  // The map is created before activities, so supply these marks when it opens.
  const bank = () => banks.findIndex(({ x, z }, i) => w.near(x, z, i ? 15 : 7.5))
  const atTank = () => w.near(x, z, 2.7) && Math.abs(p.y - castleY) < 1.5
  let state, selected, previous
  function stop(message) {
    if (!state) return
    state = null
    graphics.hide()
    Object.assign(w, previous)
    w.keys.delete('Mouse')
    if (message) book.message(message)
  }
  function commit(value) {
    const before = w.progress.fishing
    w.progress.fishing = value
    try {
      w.save()
    } catch {
      if (before) w.progress.fishing = before
      else delete w.progress.fishing
      book.message('渔获存档未能写入')
      return false
    }
    if (before?.shown !== value.shown && !w.exhibits?.visiting) {
      graphics.display(value.shown)
      w.exhibits?.publish()
    }
    return true
  }
  function start(i) {
    if (bank() !== i >> 1 || !w.grounded || w.swim || w.rider.mounted || w.vault)
      return book.message('请到岸边或桥面站稳再抛竿')
    w.combat.reset()
    origin.copy(p)
    selected = i
    state = cast()
    previous = { first: w.first, pitch: w.pitch, yaw: w.yaw }
    w.first = true
    graphics.aim(i)
  }
  w.ticks.push((_time, dt) => {
    if (!state) return
    if (w.swim || w.vault || w.rider.mounted || p.distanceTo(origin) > 3 || w.health <= 0)
      return stop('已收竿')
    const result = state.step(dt, w.keys.has('Mouse'))
    if (result === 'miss') return stop('鱼松口了，可再次抛竿')
    if (result === 'lost') return stop('鱼挣脱了 · 大幅弯竿时松线')
    if (result === 'caught') {
      const i = selected >> 1
      const value = record(w.progress.fishing, i)
      value.log[i].last.catcher = w.avatar.playerName
      stop()
      if (commit(value)) book.message(label(value.log[i].last) + ' · 已记入渔获手册')
      return
    }
    graphics.animate(selected, state)
  })
  function panel() {
    const data = w.progress.fishing
    const visitor = w.exhibits?.visiting
    const describe = (fish) => [label(fish), fish.site, fish.catcher].filter(Boolean).join(' · ')
    const tank = visitor
      ? {
          subscribe: w.exhibits.watchFish,
          read: () => (w.exhibits?.fish ? describe(w.exhibits.fish) : '尚未展示渔获'),
        }
      : data?.shown
        ? describe(data.shown)
        : '首次渔获自动入住'
    const index = bank()
    const actions = []
    const lines = [[visitor ? '房主的水族缸' : '客厅水族缸', tank]]
    if (index >= 0) {
      for (let i = 0; i < 2; i++)
        actions.push([i ? '向右侧水纹抛竿' : '向左侧水纹抛竿', () => start(index * 2 + i)])
    }
    marks.forEach((m, i) => {
      if (i !== index && (i !== 2 || !atTank()))
        actions.push([
          '前往' + m.name,
          () => {
            if (!map.jump(m)) book.message('钓位附近没有安全落脚点')
          },
        ])
    })
    for (const [i, name] of species.entries()) {
      const row = data?.log[i]
      lines.push([
        name,
        row
          ? row.count + ' 尾 · 最长 ' + size(row.best) + ' · 最近 ' + size(row.last)
          : sites[i] + ' · 暂无渔获',
      ])
      if (!row || visitor) continue
      const show = (fish) => {
        if (w.exhibits?.visiting) return
        if (commit({ ...data, shown: fish })) book.message('已养入客厅水族缸 · ' + label(fish))
      }
      actions.push(['养入最长的' + name, () => show(row.best)])
      if (row.last.length !== row.best.length) actions.push(['养入最近的' + name, () => show(row.last)])
    }
    w.panel({
      title: '湖畔渔获手册',
      body: '浮漂下沉时按左键提竿，按住收线。张力过高时松开左键，降低后继续收线。按 F 收竿。',
      lines,
      actions,
    })
  }
  function action(k) {
    if (state) {
      if (k === 'KeyF') stop('已收竿')
      if (k === 'End' || k === 'Home') {
        stop()
        return false
      }
      return true
    }
    if (w.vault || w.placing || w.gather.active || w.rider.mounted) return false
    if (k === 'Digit9' || (k === 'KeyF' && !w.swim && (atTank() || bank() >= 0))) {
      panel()
      return true
    }
    return false
  }
  function prompt() {
    if (!state) {
      if (w.vault || w.swim) return ''
      if (atTank()) return 'F 客厅水族缸'
      return bank() >= 0 ? 'F 抛竿　9 渔获手册' : ''
    }
    if (state.stage === 'waiting') return '观察浮漂，下沉时按左键　F 收竿'
    if (state.stage === 'bite') return '鱼咬钩了 · 左键提竿'
    const i = selected >> 1
    return sites[i] + ' · ' + species[i] + '　剩余 ' + state.seconds + ' 秒'
  }
  return {
    action,
    display: graphics.display,
    panel,
    marks,
    prompt,
    stop,
    get state() {
      return state
    },
    get active() {
      return !!state
    },
  }
}
