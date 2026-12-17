import { models, paints, seconds } from '../../shared/garage/records.mjs'
import { motor } from './motor.js'
import { race } from './circuit.js'

const depot = {
  x: -36,
  z: 0,
  offsetX: 1.85,
  offset: 2.6,
  yaw: 1.35,
  pitch: 0.22,
  category: '竞速',
  name: '跑车收藏馆',
  note: '按 F 选车、喷漆或取车出库',
}
const start = {
  x: -42,
  z: -63,
  category: '竞速',
  name: '私人赛车场',
  note: '从跑车收藏馆取车，驶过起点自动开始计时',
}

export function garage(w, book, map, touring, kart, clip) {
  const car = motor(w, touring, kart, clip)
  const data = () => w.progress.garage ?? {}
  const owns = (id) => id === 'rose' || (Object.hasOwn(models, id) && w.bag[models[id].name] > 0)
  const selected = () => (owns(data().selected) ? data().selected : 'rose')
  const freight = () =>
    w.progress.courier?.order?.kind === 'china' && w.progress.courier.order.stage === 'loaded'
  const nearby = () => w.near(depot.x, depot.z, 4.25)
  const title = () => models[car.id].name
  function save(next) {
    const old = w.progress.garage
    w.progress.garage = next
    try {
      w.save()
      return true
    } catch {
      if (old) w.progress.garage = old
      else delete w.progress.garage
      book.message('车馆记录未保存，请检查存储空间')
      return false
    }
  }
  car.collect(selected())
  const lap = race(w, book, car, save)
  function marks() {
    const rows = [depot, start]
    if (!w.ride) {
      const { x, z } = car.body.position
      rows.push({ x, z, offset: 2.8, name: title(), category: '竞速', note: '按 F 上车' })
    }
    return rows
  }
  function panel() {
    const id = selected(),
      settings = data()
    const actions = [],
      lines = []
    if (!nearby() || w.ride || w.rider.mounted || freight()) {
      if (!w.ride) actions.push(['前往跑车收藏馆', () => map.open(depot)])
    } else {
      actions.push([
        '取车出库',
        () => {
          if (!car.collect(id, true)) return book.message('车馆出口有障碍物')
          book.message('出库后向右绕过车馆，沿小地图路线前往起点')
        },
      ])
      for (const [key, model] of Object.entries(models))
        if (owns(key))
          actions.push([
            (key === id ? '已选 · ' : '') + model.name,
            () => {
              if (save({ ...settings, selected: key })) {
                car.collect(key)
                panel()
              }
            },
          ])
      for (const [label, color] of Object.entries(paints))
        actions.push([
          (settings.paints?.[id] === color ? '已喷 · ' : '') + label,
          () => {
            if (save({ ...settings, paints: { ...settings.paints, [id]: color } })) {
              car.tint()
              panel()
            }
          },
        ])
    }
    for (const [key, model] of Object.entries(models)) {
      const record = settings.laps?.[key]
      lines.push([
        model.name,
        owns(key)
          ? '最高 ' +
            Math.round(model.cap * 3.6) +
            ' km/h' +
            (record?.best
              ? '　最佳 ' +
                seconds(record.best.time) +
                ' 秒　分段 ' +
                record.best.sectors.map(seconds).join(' / ')
              : '　暂无成绩')
          : key === 'touring'
            ? '在钢铁峡谷首次获胜解锁'
            : '从原版背包继承',
      ])
      if (record?.last)
        lines.push([
          '上一圈',
          seconds(record.last.time) + ' 秒　分段 ' + record.last.sectors.map(seconds).join(' / '),
        ])
    }
    actions.push([
      '上一圈影子车 · ' + (settings.ghost === false ? '关' : '开'),
      () => {
        if (save({ ...settings, ghost: settings.ghost === false })) panel()
      },
    ])
    w.panel({
      title: '跑车收藏馆',
      body: freight()
        ? '请先交付或退回瓷器。'
        : '当前车辆 · ' +
          title() +
          '　到馆选车和喷漆，驶过起点自动计时。依次通过 4 个检查点后返回起点，下车或传送会中止计时。',
      actions,
      lines,
    })
  }
  function interaction() {
    if (nearby() && !freight()) return ['跑车收藏馆', panel]
    if (w.vehicleNear() === car.body) return ['驾驶' + title(), car.board]
  }
  function startFreight() {
    lap.clear()
    if (!car.collect('touring', true)) return false
    if (owns('touring') && selected() !== 'touring' && !save({ ...data(), selected: 'touring' })) {
      car.collect(selected())
      return false
    }
    return true
  }
  function release() {
    if (car.id === 'touring' && !owns('touring')) car.collect(selected())
  }
  function park() {
    if (!car.park()) return false
    lap.clear()
    return true
  }
  function travel() {
    if (w.ride && !park()) {
      lap.clear()
      car.collect(selected())
    }
  }
  const status = () => (data().best ? '个人最佳 ' + seconds(data().best) + ' 秒' : title())
  return { marks, panel, interaction, status, title, startFreight, release, travel, park, ...lap }
}
