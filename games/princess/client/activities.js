export function outings(w, map) {
  function runes() {
    const [x, z] = w.atlas.camps[3]
    const next = w.ward.marks()[0]
    w.panel({
      title: '古岩巨像 · 双符石',
      body: '到群峰营地按 6 追踪古岩巨像。巨像在半血时举盾，按 M 查看「追踪」中的符石位置。',
      lines: [
        ['第一步', '到西符石旁按 F 激活'],
        ['第二步', '24 秒内到东符石旁按 F，超时需重新激活西符石'],
        ['破盾后', '巨像倒伏 3 秒'],
      ],
      actions: [
        next
          ? ['标记' + next.name, () => map.open(next)]
          : [
              '标记古岩营地',
              () =>
                map.open({
                  x,
                  z,
                  offset: 1.55,
                  category: '营地',
                  name: '古岩营地',
                  note: '按 6 追踪古岩巨像',
                }),
            ],
        ['返回庄园活动', open],
      ],
    })
  }
  function open() {
    const { riding, fishing, photos, bellBest } = w.progress
    const race = w.rider.race
    const versions = race.count()
    const count = (data) => Object.keys(data ?? {}).length
    const lessons = [riding.recall, riding.scent].filter(Boolean).length
    w.panel({
      title: '庄园活动',
      activities: [
        {
          icon: 'parcel',
          title: '管家的托运单',
          description: '马厩鲜花 · 车馆瓷器',
          progress: w.courier.status(),
          enter: w.courier.panel,
        },
        {
          icon: 'car',
          title: '湖岸环道',
          description: '跑车收藏馆 · 喷漆与计时',
          progress: w.garage.status(),
          enter: w.garage.panel,
        },
        {
          icon: 'route',
          title: '庄园路线册',
          description: versions
            ? '风向旗与浅渡 · 另有 ' + versions + ' 个存档版本'
            : '风向旗与浅渡 · 骑马计时',
          progress: race.visiting
            ? '房主路线册 · 分版本排名'
            : riding.best
              ? '个人最佳 ' + (riding.best / 1000).toFixed(2) + ' 秒'
              : '尚未完赛',
          enter: w.rider.race.panel,
        },
        {
          icon: 'horse',
          title: '栗子的马术课',
          description: '听哨归来 · 辨认兽迹',
          progress: '已学会 ' + lessons + ' / 2',
          enter: w.rider.panel,
        },
        {
          icon: 'camera',
          title: '野生动物摄影手记',
          description: '记录角鹿、溪蛇与林狼',
          progress: '收录主题 ' + count(photos?.album) + ' / 3',
          enter: w.photos.panel,
        },
        {
          icon: 'fish',
          title: '湖畔渔获手册',
          description: '垂钓 · 布置客厅水族缸',
          progress: '渔获种类 ' + count(fishing?.log) + ' / 2',
          enter: w.angling.panel,
        },
        {
          icon: 'bell',
          title: '钟声接力',
          description: '敲响铜钟，依次点亮彩靶',
          progress: '最长连段 ' + (bellBest ?? 0) + ' / 6',
          enter: w.bells.panel,
        },
        {
          icon: 'rune',
          title: '古岩巨像 · 双符石',
          description: '群峰营地 · 破解岩盾',
          progress: w.ward.marks()[0]?.name ?? '查看符石指引',
          enter: runes,
        },
      ],
    })
  }
  return open
}
