import { Vector3 } from 'three/webgpu'
import course from '../../../../content/rules/course.json' with { type: 'json' }
import { courseRun } from './race.js'
import { horseRig } from './horse.js'
import { clue, flooded, footOnly, gap, recall, tracks } from './trail.js'

const up = new Vector3(0, 1, 0),
  down = new Vector3(0, -1, 0)
const steerKeys = new Set(['KeyM', 'Home', 'End', 'KeyI', 'KeyX'])
const total = (mask) => course.jumps.filter((_, i) => mask & (1 << i)).length

export function school(w, book, map, model, hoof, paw, shard, assets, standard) {
  const data = (w.progress.riding ??= {})
  const horse = horseRig(w, model, assets?.clip)
  const p = w.player.position,
    h = horse.root.position
  const [x, z] = course.start
  h.set(x, w.elevation(x, z), z)
  horse.root.rotation.y = 0.32
  let support = h.y
  const rings = tracks(w, paw, hoof, shard)
  const velocity = new Vector3(),
    dir = new Vector3(),
    at = new Vector3()
  let mounted = false,
    lesson = '',
    traces = 0,
    slowed = false,
    tracked = '',
    sniff = 0
  const route = recall(w, horse.root, assets?.roads, book, () => {
    if (lesson === 'recall') taught('recall')
    else book.message('栗子到了　F 骑乘')
  })
  function change(patch) {
    const before = { ...data }
    Object.assign(data, patch)
    try {
      w.save()
      return true
    } catch {
      for (const key of Object.keys(patch)) delete data[key]
      Object.assign(data, before)
      book.message('马术或路线进度保存失败，请检查存储空间')
      return false
    }
  }
  const race = courseRun(w, book, standard, change)
  function taught(key) {
    if (!change({ [key]: true })) {
      traces = 0
      return
    }
    lesson = ''
    book.message(key === 'recall' ? '栗子学会了听哨归来' : '栗子学会了辨认兽迹')
  }
  function finish() {
    if (race.active()) race.cancel()
    if (!mounted) return
    mounted = false
    h.y = support
    velocity.setScalar(0)
    slowed = false
    route.reset()
    horse.animate(0, 0)
    w.avatar.pose(0, 0)
    w.vy = 0
  }
  function dismount() {
    if (!w.grounded || velocity.length() > 3.8) return book.message('先落地并放慢速度再下马')
    const angle = horse.root.rotation.y
    for (const a of [angle + Math.PI / 2, angle - Math.PI / 2, angle + Math.PI]) {
      at.set(h.x + Math.sin(a) * 1.09, h.y + 0.8, h.z + Math.cos(a) * 1.09)
      const hit = w.physics.pick(at, down, 1.68)
      if (!hit || hit.normal.y < 0.65) continue
      const { x, y, z } = hit.point
      if (!w.physics.canStand(x, y, z) || flooded(w, x, y, z)) continue
      if (!w.physics.clear(at.copy(h).addScaledVector(up, 0.6), hit.point)) continue
      finish()
      p.set(x, y + 0.06, z)
      w.player.rotation.y = w.yaw
      book.message('已下马　F 骑上栗子')
      return
    }
    book.message('旁边空间不足，走到平地再下马')
  }
  function nearby() {
    return Math.abs(h.y - p.y) < 1.2 && w.physics.clear(at.copy(p).addScaledVector(up, 0.88), h)
  }
  function mount() {
    if (!nearby()) return book.message('请走到栗子身旁，避开墙壁和围栏')
    if (!w.grounded || w.swim || !w.physics.canStand(h.x, h.y, h.z, 'horse') || footOnly(h.x, h.z)) {
      book.message('请在室外平地站稳，留出骑乘空间')
      return
    }
    if (!data.ridden && !change({ ridden: true })) return
    route.reset()
    w.combat.reset()
    w.first = false
    w.vy = 0
    mounted = true
    support = h.y
    p.copy(h).y += 0.025
    w.player.rotation.y = horse.root.rotation.y + Math.PI
    horse.animate(0, 0, true)
    book.message('已骑上栗子　Shift 加速　空格跳跃　F 下马')
  }
  function whistle() {
    if (mounted || w.swim || footOnly(p.x, p.z)) return book.message('请在本岸的室外空地上吹哨')
    const d = gap(p, h)
    if (!data.recall && (lesson !== 'recall' || d < 5 || d > 20))
      return book.message('在马场按 K 练习听哨，和栗子拉开 5 至 20 米再按 F6')
    if (d < 1.8 && nearby()) return book.message('栗子就在身旁')
    route.call()
    book.message('栗子循着哨声赶来')
  }
  const horseMarker = () => ({
    name: '栗子',
    category: '马场',
    x: h.x,
    z: h.z,
    offset: 1.85,
    note: 'F 骑乘　K 马术课',
  })
  const schoolMarker = {
    name: '马术训练场',
    category: '马场',
    x: course.school[0],
    z: course.school[1],
    offset: 1.5,
    note: '按 K 练习听哨和辨认兽迹',
  }
  w.markers.push(schoolMarker, {
    name: '马厩草料',
    category: '马场',
    x: course.feed[0],
    z: course.feed[1],
    offset: 1.45,
    note: '靠近风向旗按 F 喂栗子',
  })
  for (const [i, [x, z]] of course.jumps.entries())
    w.markers.push({
      name: '障碍 ' + (i + 1),
      category: '马场',
      x,
      z,
      offset: 5,
      note: '骑上栗子后按空格越过横杆',
    })
  function marks() {
    const list = [horseMarker(), ...race.marks()]
    if (lesson === 'scent') {
      const [x, z] = course.practice[traces]
      list.push({
        name: '训练爪印 ' + (traces + 1),
        category: '马场',
        x,
        z,
        note: '骑马靠近，距离小于 3 米即可辨认',
      })
    }
    return list
  }
  function begin(key) {
    lesson = key
    traces = 0
    book.message(
      key === 'recall' ? '下马后走开 5 至 20 米，按 F6 吹哨' : '骑上栗子，依次靠近两组发光的爪印'
    )
  }
  function panel() {
    const near = w.near(...course.school, 11)
    const actions = [['庄园路线册 · J', race.panel]]
    if (near) {
      if (!data.recall) actions.push(['练习听哨归来', () => begin('recall')])
      if (!data.scent) actions.push(['练习辨认兽迹', () => begin('scent')])
    } else actions.push(['前往马场', () => map.jump(schoolMarker)])
    if (!mounted) {
      if (gap(p, h) > 2.7) actions.push(['前往栗子身边', () => map.jump(horseMarker())])
      if (data.recall || lesson === 'recall') actions.push(['吹哨唤回 · F6', whistle])
    }
    if (w.bag.白虎纹马毯)
      actions.push([
        data.tiger === false ? '换上白虎纹马毯' : '换回酒红马毯',
        () => change({ tiger: data.tiger === false }),
      ])
    if (lesson)
      actions.push([
        '结束练习',
        () => {
          lesson = ''
          traces = 0
        },
      ])
    w.panel({
      title: '栗子的马术课',
      body: '靠近栗子按 F 上下马。骑乘时按 Shift 加速，空格越过障碍。学会听哨后按 F6 召回，学会辨迹后栗子会在兽迹旁减速。',
      lines: [
        ['栗子', mounted ? '骑乘中' : Math.round(gap(p, h)) + ' 米'],
        ['马厩喂食', data.fed ? '已完成' : '靠近马厩风向旗按 F'],
        ['听哨归来', data.recall ? '已学会' : lesson === 'recall' ? '练习中' : '待练习'],
        ['辨认兽迹', data.scent ? '已学会' : lesson === 'scent' ? traces + ' / 2' : '待练习'],
        ['越过障碍', total(data.jumps) + ' / 3'],
      ],
      actions,
    })
  }
  function action(k) {
    if (w.vault || w.gather.active || w.placing) return false
    if (k === 'KeyJ' && mounted) race.panel()
    else if (k === 'KeyK') panel()
    else if (k === 'F6') whistle()
    else if (mounted) {
      if (k === 'KeyF') dismount()
      else if (k === 'Space' && w.grounded) {
        w.vy = 7.2
        w.grounded = false
      } else if (steerKeys.has(k)) return false
      else if (k === 'F8' || k === 'F9' || k === 'KeyL') book.message('请先按 F 下马')
    } else if (k === 'KeyF' && !w.swim && w.near(...course.feed, 2.2)) {
      if (data.fed || change({ fed: true })) book.message('栗子吃完了草料')
    } else if (k === 'KeyF' && p.distanceTo(h) < 2.75) mount()
    else return false
    return true
  }
  function identify() {
    let target
    if (lesson === 'scent') {
      target = course.practice[traces]
      if (w.near(...target, 3)) {
        if (++traces === course.practice.length) taught('scent')
        else book.message('第一组爪印已辨认　继续前往第二组')
      }
    } else if (data.scent) {
      const found = clue(p)
      if (found && tracked !== found.title && w.elapsed >= sniff) {
        tracked = found.title
        sniff = w.elapsed + 5
        book.message('栗子竖起耳朵　' + tracked)
      }
      target = found?.point
    }
    slowed = !!target && w.near(...target, 10)
    return slowed ? target : null
  }
  function move(dt, forward, right) {
    const run = w.keys.has('ShiftLeft') || w.keys.has('ShiftRight')
    const speed = slowed ? 5.5 : run ? 16.5 : 7.5
    dir.set(right, 0, -forward).applyAxisAngle(up, w.yaw).setLength(speed)
    dir.sub(velocity).clampLength(0, (forward || right ? 13.2 : 22) * dt)
    velocity.add(dir)
    if (velocity.lengthSq() > 0.01) {
      const diff = Math.atan2(-velocity.x, -velocity.z) - w.player.rotation.y
      w.player.rotation.y += Math.atan2(Math.sin(diff), Math.cos(diff)) * (1 - Math.exp(-dt * 17))
    }
    w.vy = Math.max(-36, w.vy - 23 * dt)
    const delta = dir.copy(velocity).setY(w.vy).multiplyScalar(dt)
    const { motion, grounded } = w.physics.move(p, delta, 'horse')
    const x = p.x + motion.x,
      z = p.z + motion.z
    const [x0, x1, z0, z1] = w.bounds
    const ground = w.physics.ground(x, p.y, z, w.floor)
    if (x < x0 || x > x1 || z < z0 || z > z1 || footOnly(x, z) || flooded(w, x, ground, z)) {
      if (velocity.lengthSq() > 2) book.message('前方限步行　F 下马')
      velocity.setScalar(0)
    } else {
      p.x = x
      p.z = z
      support = ground
      if (Math.hypot(motion.x, motion.z) < velocity.length() * dt * 0.2) velocity.setScalar(0)
    }
    p.y += motion.y
    w.grounded = grounded && w.vy <= 0
    if (w.grounded || (w.vy > 0 && motion.y < delta.y * 0.5)) w.vy = 0
    horse.root.rotation.y = w.player.rotation.y - Math.PI
    h.copy(p)
    if (!w.grounded)
      for (let i = 0; i < course.jumps.length; i++) {
        const [jx, jz] = course.jumps[i]
        if (
          !(data.jumps & (1 << i)) &&
          w.near(jx, jz, 2) &&
          p.y - w.elevation(p.x, p.z) > 0.32 &&
          change({ jumps: data.jumps | (1 << i) })
        )
          book.message('已越过障碍　' + total(data.jumps) + ' / 3')
      }
    horse.animate(dt, velocity.length(), true, identify())
  }
  function prompt() {
    if (w.vault || w.gather.active || w.placing) return ''
    if (race.marker.visible) return race.hint()
    if (route.calling) return '栗子正在赶来　' + Math.round(gap(p, h)) + ' 米'
    if (!mounted && w.near(...course.feed, 2.2)) return 'F 喂栗子　K 马术课'
    if (!mounted && p.distanceTo(h) < 2.75 && nearby()) return 'F 骑上栗子　K 马术课'
    if (lesson === 'recall')
      return '听哨课　下马走开 5 至 20 米，按 F6　当前 ' + Math.round(gap(p, h)) + ' 米'
    if (lesson === 'scent')
      return '辨迹课　骑近爪印 ' + traces + ' / 2　M 马场　' + (mounted ? 'F 下马' : 'F 骑乘')
    if (mounted) return '骑乘 · 栗子　Shift 加速　空格跳跃　F 下马　K 马术课　J 路线'
    return w.near(...course.school, 11) ? 'K 栗子的马术课　M 马场' : ''
  }
  w.ticks.push((_time, dt) => {
    rings.forEach((ring, i) => (ring.visible = !w.vault && lesson === 'scent' && i === traces))
    if (w.vault && race.marker.visible) race.cancel()
    race.step()
    horse.root.visible = !w.vault
    if (mounted) return
    if (w.transit?.active || w.vault || w.swim || footOnly(p.x, p.z)) {
      if (route.calling) route.reset()
      return
    }
    horse.animate(dt, route.step(dt))
  })
  return {
    action,
    panel,
    marks,
    prompt,
    move,
    finish,
    horse: horse.root,
    race,
    get mounted() {
      return mounted
    },
    get obstacles() {
      return total(data.jumps)
    },
    get speed() {
      return velocity.length()
    },
  }
}
