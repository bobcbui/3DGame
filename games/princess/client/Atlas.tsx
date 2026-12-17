import { useEffect, useState } from 'react'
type Point = { id?: number; x: number; z: number; name: string; category: string; note?: string }
export type Chart = {
  origin: number[]
  metresPerPixel: number
  width: number
  height: number
  x: number
  z: number
  party?: { list: () => Point[]; share: (p: Point) => void }
  destinations: Point[]
  jump: (p: Point) => boolean
}
export default function Atlas({ chart, close }: { chart: Chart; close: () => void }) {
  const { destinations: places, party, origin, metresPerPixel, width, height, x, z } = chart
  const [marks, refresh] = useState(() => party?.list() ?? [])
  useEffect(() => {
    if (!party) return
    const handle = setInterval(() => refresh(party.list()), 300)
    return () => clearInterval(handle)
  }, [party])
  const destinations = [...places, ...marks]
  const [search, query] = useState(''),
    [group, filter] = useState(destinations[0].category),
    [selection, select] = useState<Point>(destinations[0]),
    [error, warn] = useState(false)
  const chosen =
    selection.category === '队伍标记' ? (marks.find((m) => m.id === selection.id) ?? places[0]) : selection
  const point = (x: number, z: number) => ({
    left: ((x - origin[0]) * 100) / (width * metresPerPixel) + '%',
    top: ((z - origin[1]) * 100) / (height * metresPerPixel) + '%',
  })
  const rows = destinations.filter((d) => (search ? d.name.includes(search) : d.category === group))
  const distance = (p: Point) => Math.hypot(p.x - x, p.z - z) / 1000
  function choose(p: Point) {
    select(p)
    warn(false)
  }
  return (
    <section role="dialog" aria-label="世界地图" id="atlas">
      <header>
        <strong>世界地图</strong>
        <small>我的空间　/　57.6 × 38.4 km</small>
        {party && (
          <button
            className="share-point"
            onClick={() => {
              party.share(chosen)
              close()
            }}
          >
            分享集合点
          </button>
        )}
        <button onClick={close}>返回游戏　M</button>
      </header>
      <div className="atlas-body">
        <div
          className="terrain-chart"
          onClick={(e) => {
            const r = e.currentTarget.getBoundingClientRect()
            choose({
              name: '自选落点',
              category: '标记',
              x: origin[0] + (width * metresPerPixel * (e.clientX - r.left)) / r.width,
              z: origin[1] + (height * metresPerPixel * (e.clientY - r.top)) / r.height,
            })
          }}
        >
          <img draggable={false} src="./data/maps/chart.png" alt="我的空间全境地形" />
          {rows
            .filter((d) => d.category !== '队伍标记')
            .concat(marks)
            .map((d, i) => (
              <button
                className={
                  'pin ' + (d.category === '队伍标记' ? 'gather' : d.category === '世界首领' ? 'boss' : '')
                }
                key={i}
                title={d.name}
                aria-label={'地图 ' + d.name}
                style={point(d.x, d.z)}
                onClick={(e) => {
                  e.stopPropagation()
                  choose(d)
                }}
              />
            ))}
          <i style={point(x, z)} title="我的位置" />
          <b style={point(chosen.x, chosen.z)}>{chosen.name}</b>
        </div>
        <aside>
          <input
            placeholder="搜索营地、首领、村庄或地标"
            value={search}
            onChange={(e) => query(e.target.value.trim())}
          />
          <nav>
            {[...new Set(destinations.map((d) => d.category))].map((k) => (
              <button
                key={k}
                className={!search && group === k ? 'active' : ''}
                onClick={() => {
                  filter(k)
                  query('')
                  choose(destinations.find((d) => d.category === k)!)
                }}
              >
                {k}
              </button>
            ))}
          </nav>
          <div className="places" key={group + search}>
            {rows.map((d, i) => (
              <button className={chosen === d ? 'active' : ''} key={i} onClick={() => choose(d)}>
                <span>{d.name}</span>
                <small>{distance(d).toFixed(2)} km</small>
              </button>
            ))}
            {rows.length === 0 && '未找到地点'}
          </div>
          <div className="destination">
            <strong>{chosen.name}</strong>
            <small>
              {Math.round(chosen.x)}　/　{Math.round(chosen.z)}
            </small>
          </div>
          {error ? '附近没有安全落点，请重新选择' : chosen.note}
          <button
            className="primary"
            onClick={() => {
              if (chart.jump(chosen)) close()
              else warn(true)
            }}
          >
            传送至此
          </button>
        </aside>
      </div>
    </section>
  )
}
