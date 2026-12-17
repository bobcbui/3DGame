import { useEffect, useState } from 'react'
import { titles, tips, regions, imageUrl } from '../../shared/wildlife/album.mjs'

type Theme = keyof typeof titles
type Shot = {
  subject: Theme
  jpeg: string
  at?: number[]
  time?: number | string
  photographer?: string
  region: string
}
export type AlbumData = {
  album: Partial<Record<Theme, Shot>>
  selected: Theme
  frame?: Shot
  watch?: (notify: (row?: Shot) => void) => () => void
  viewFrame?: boolean
  select: (key: Theme) => void
  hang: (key: Theme) => boolean
  mark: (key: Theme) => void
  revisit: (at: number[]) => void
  study: () => boolean
  start: () => void
}
const keys = Object.keys(titles) as Theme[]
export default function Album({ data, close }: { data: AlbumData; close: () => void }) {
  const [key, set] = useState(data.selected)
  const [frame, show] = useState(data.frame)
  const [error, fail] = useState('')
  const [inspect, view] = useState(!!data.viewFrame)
  useEffect(() => data.watch?.(show), [data.watch])
  const framed = !!(data.watch && inspect && frame)
  const row = framed ? frame : data.album[key]
  const theme = row?.subject ?? key
  const count = Object.keys(data.album).length
  function choose(k: Theme) {
    view(false)
    data.select(k)
    set(k)
    fail('')
  }
  function hang() {
    if (data.hang(key)) {
      show(row)
      fail('')
    } else fail('照片未能保存，请检查存储空间')
  }
  return (
    <section id="album" role="dialog" aria-label="野生动物摄影手记">
      <header>
        <strong>野生动物摄影手记</strong>
        <small>已收录　{count} / 3</small>
        <button onClick={close}>返回游戏</button>
      </header>
      <div className="folios">
        <aside>
          {keys.map((k, i) => (
            <button key={k} className={!framed && key === k ? 'selected' : ''} onClick={() => choose(k)}>
              <small>
                0{i + 1}　 {regions[k]}　 {data.album[k] ? '已收录' : '待观察'}
              </small>
              <b>{titles[k]}</b>
            </button>
          ))}
          <div className="hanging">
            <small>{data.watch ? '房主的书房相框' : '书房相框'}</small>
            {frame &&
              (data.watch ? (
                <button className="inspect-print" aria-pressed={framed} onClick={() => view(!inspect)}>
                  <img alt="书房照片" src={imageUrl(frame)} />
                  {framed ? '查看我的相册' : '查看房主照片'}
                </button>
              ) : (
                <img alt="书房照片" src={imageUrl(frame)} />
              ))}
            <span>{frame ? titles[frame.subject] : '尚未挂入照片'}</span>
            <button onClick={() => (data.study() ? close() : fail('书房内没有安全落点'))}>前往书房</button>
          </div>
        </aside>
        <section className="print">
          <div className="paper">
            {row ? (
              <img alt={titles[theme]} src={imageUrl(row)} />
            ) : (
              <>
                <span>＋</span>
                <b>{titles[key]}</b>
                <small>等待第一张照片</small>
              </>
            )}
          </div>
          <h2>{titles[theme]}</h2>
          {row ? (
            <p>
              {row.region}
              {'　'}
              {typeof row.time === 'number' ? new Date(row.time).toLocaleString('zh-CN') : row.time}
              {'　'}
              {row.photographer && '摄影 · ' + row.photographer}
            </p>
          ) : (
            <p>{tips[key]}到达观察点按 F4，左键拍摄。</p>
          )}
          <small>
            {data.watch
              ? '房主决定书房展示的照片。你的拍摄记录保存在自己的相册中。'
              : '每个主题保留最近一张照片。重新拍摄不会替换书房里的照片。'}
          </small>
          <div className="commands">
            <button
              className="primary"
              onClick={() => {
                close()
                data.mark(theme)
              }}
            >
              标记观察地点
            </button>
            <button
              onClick={() => {
                close()
                data.start()
              }}
            >
              举起相机　F4
            </button>
            {row?.at && (
              <button
                onClick={() => {
                  close()
                  data.revisit(row.at!)
                }}
              >
                标记拍摄位置
              </button>
            )}
            {row && !data.watch && (
              <button disabled={frame?.jpeg === row.jpeg} onClick={hang}>
                {frame?.jpeg === row.jpeg ? '已挂入书房' : '挂进我的书房'}
              </button>
            )}
          </div>
          {error && <p role="alert">{error}</p>}
        </section>
      </div>
    </section>
  )
}
