import { chamberAssets, enterChamber } from './vault.js'
import { sparkle } from './treasure.js'
export const trials = [
  ['苔光遗庭', 3, [[1, 1, 8], [4, 36], [42]]],
  [
    '霜羽石窟',
    5,
    [
      [9, 9, 2],
      [8, 38, 21],
      [46, 32],
    ],
  ],
  [
    '熔星神殿',
    8,
    [
      [5, 39, 29],
      [40, 41],
      [47, 35],
    ],
  ],
]
export function runs(w, book, herd, load = chamberAssets) {
  let current = null,
    room = null,
    wave = 0,
    foes = [],
    wait = 0,
    cleared = false,
    settled = false,
    ticket = 0
  const active = () => current !== null
  const data = w.progress
  const counts = (data.clears ??= {})
  counts[0] = Math.max(counts[0] ?? 0, data.dungeon)
  async function start(index) {
    if (active() || book.level() < 20 || w.health <= 0) return
    if (!w.grounded) return book.message('请在平地站稳后进入副本')
    const request = ++ticket
    cleared = settled = false
    current = trials[index]
    try {
      const assets = await load(herd, index)
      if (request !== ticket) {
        assets.stone.dispose()
        return
      }
      if (!w.grounded || w.swim || w.health <= 0) {
        assets.stone.dispose()
        current = null
        return book.message('请在平地站稳后进入副本')
      }
      room = enterChamber(w, index, assets)
      wait = 1.35
      wave = 0
      book.message(current[0] + '　击败三波敌人获得星晶')
    } catch (err) {
      if (request !== ticket) return
      console.error(err)
      current = null
      book.message('副本加载失败，请稍后重试')
    }
  }
  function settle() {
    if (settled || !cleared) return
    const [name, reward] = current
    const index = trials.indexOf(current)
    const old = counts[index] ?? 0
    counts[index] = old + 1
    if (current === trials[0]) data.dungeon++
    const previous = data.beasts
    data.beasts = { ...previous }
    for (const kind of current[2].flat()) data.beasts[kind] = (data.beasts[kind] ?? 0) + 1
    data.crystals += reward
    try {
      w.save()
      settled = true
      book.message(name + '已通关　星晶 +' + reward + '　F 返回')
    } catch {
      counts[index] = old
      if (current === trials[0]) data.dungeon--
      data.beasts = previous
      data.crystals -= reward
      book.message('奖励未写入　F 重试')
    }
  }
  function leave(failed = false, destroying = false) {
    if (!active()) return
    if (!destroying && cleared && !settled) {
      settle()
      return
    }
    ticket++
    herd.clearRun()
    room?.close(destroying)
    room = null
    current = null
    foes = []
    if (!destroying)
      book.message(failed ? '挑战失败　可从主线手记重试' : cleared ? '通关奖励已入库' : '已退出挑战')
  }
  function next() {
    const lineup = current[2][wave++],
      boost = 1 + trials.indexOf(current) * 0.32
    foes = lineup.map((id, i) => {
      const x = (i - (lineup.length - 1) * 0.5) * 6
      const z = -8.5 + Math.abs(x) * 0.42
      const foe = herd.spawn(-i - 1, x, w.near(x, z, 6) ? 7.5 : z, id, 20, true)
      foe.health = foe.max = Math.round(foe.max * boost)
      sparkle(w, foe.obj, 0x9fe7ff)
      return foe
    })
  }
  function open() {
    if (book.level() < 20) return book.message('达到狩猎 Lv.20 后开启')
    w.panel({
      title: '群峰巢穴',
      body: '挑战期间生命值重置为 100，每波结束恢复 22 点。按 L 退出并回到进入时的位置。',
      lines: trials.map(([name], i) => [
        name,
        '推荐战力 ' + [155, 210, 290][i] + '　通关 ' + (counts[i] ?? 0) + ' 次',
      ]),
      actions: trials.map(([name, reward], i) => [name + '　星晶 ×' + reward, () => start(i)]),
    })
  }
  w.ticks.push((_time, dt) => {
    if (!room) return
    room.update()
    if (w.health <= 0) return leave(true)
    if (cleared) return
    if (foes.some((f) => f.failed)) {
      leave()
      return book.message('怪物资源加载失败　可从主线手记重试')
    }
    if (!foes.length) {
      wait -= dt
      if (wait <= 0) next()
    } else if (foes.every((f) => f.dead)) {
      herd.clearRun()
      foes = []
      if (wave === current[2].length) {
        cleared = true
        settle()
      } else {
        w.health = Math.min(100, w.health + 22)
        wait = 2.3
      }
    }
  })
  w.clean.unshift(() => leave(false, true))
  function action(k) {
    if (k === 'KeyL') leave()
    else if (k === 'KeyF') {
      if (cleared && !settled) settle()
      else if (cleared || (room && w.near(0, 12, 2.6))) leave()
    } else return ['KeyM', 'End', 'Home'].includes(k)
    return true
  }
  function prompt() {
    if (!active()) return ''
    if (!room) return '正在进入' + current[0] + '…'
    if (cleared) return settled ? '通关　星晶 +' + current[1] + '　F 返回地表' : '奖励未写入　F 重试'
    const status = foes.length
      ? '第 ' + wave + ' / 3 波　剩余 ' + foes.filter((f) => !f.dead).length
      : '第 ' + (wave + 1) + ' 波即将开始'
    return current[0] + '　' + status + (w.near(0, 12, 2.6) ? '　F 返回地表' : '　L 退出')
  }
  return { active, action, open, prompt }
}
