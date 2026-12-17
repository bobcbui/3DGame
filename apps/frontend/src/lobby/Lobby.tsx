import { PreviewBar, type Stage } from '@niumaverse/ui/PreviewBar.tsx'
import { Bag } from '../features/inventory/Bag.tsx'
import { ImportProgress } from '../features/profile/ImportProgress.tsx'
import { tryPiece } from '@niumaverse/character/record.js'
import { rememberWorn } from '../features/profile/progress.js'
import { createRoot } from 'react-dom/client'
import { useRef, useState } from 'react'
import { Editor } from '../features/character-editor/Editor.tsx'
import type { Camera, Character, Studio, Appearance } from '@niumaverse/character/studio.ts'
import type { Profile } from '../features/profile/profile.ts'
import { catalog } from '@niumaverse/games/registry.ts'
type Entry = (typeof catalog)[number]
type Props = {
  db: Studio
  initial: Appearance
  profile: Profile
  gpu: string
  model: (c: Character) => Promise<void>
  save: () => void
  stage: Stage
  enter: (item: Entry) => void
}
const tabs = { library: '游戏', bag: '背包', wardrobe: '装扮', editor: '捏脸', settings: '设置' }
type Tab = keyof typeof tabs
function Library({
  profile,
  enter,
  save,
  busy,
}: Pick<Props, 'profile' | 'enter' | 'save'> & { busy: boolean }) {
  const [current, pick] = useState(catalog.find((i) => i.id === profile.recent?.[0]) || catalog[0])
  const [filter, filterBy] = useState('全部'),
    [query, search] = useState('')
  const stars = profile.stars ?? [],
    recent = profile.recent ?? []

  const list = (
    filter === '最近游玩' ? recent.flatMap((id) => catalog.filter((e) => e.id === id)) : catalog
  ).filter((e) => (filter !== '收藏' || stars.includes(e.id)) && (e.name + e.genre).includes(query.trim()))
  const item = list.includes(current) ? current : list[0]
  function select(e: Entry) {
    pick(e)
    document.querySelector('main')?.scrollTo(0, 0)
  }
  return (
    <section id="catalog">
      <div className="tools filters">
        {['全部', '收藏', '最近游玩'].map((label) => (
          <button key={label} className={filter === label ? 'on' : ''} onClick={() => filterBy(label)}>
            {label} {label === '全部' ? catalog.length : label === '收藏' ? stars.length : ''}
          </button>
        ))}
        <input
          type="search"
          value={query}
          placeholder="搜索游戏或类型"
          onChange={(e) => search(e.target.value)}
        />
      </div>
      {item ? (
        <>
          <div id="hero">
            <img src={'./data/covers/' + item.cover} alt="" />
            <button
              className="star"
              aria-label="收藏游戏"
              aria-pressed={stars.includes(item.id)}
              onClick={() => {
                profile.stars = stars.includes(item.id)
                  ? stars.filter((id) => id !== item.id)
                  : [...stars, item.id]
                save()
              }}
            >
              {stars.includes(item.id) ? '★' : '☆'}
            </button>
            <div>
              <div className="kicker">{item.genre}</div>
              <h1>{item.name}</h1>
              <p>{item.description}</p>
            </div>
            <button
              className="primary"
              id="play"
              disabled={busy}
              onClick={() => {
                profile.recent = [item.id, ...recent.filter((id) => id !== item.id)]
                save()
                enter(item)
              }}
            >
              ▷　进入游戏
            </button>
          </div>
          {list.length > 1 && (
            <div className="row">
              <h3>更多游戏</h3>
              <small>WORLD SELECT　 /　0{list.length}</small>
            </div>
          )}
          <div id="cards">
            {list
              .filter((e) => e !== item)
              .map((e) => (
                <button className="card" key={e.id} data-id={e.id} onClick={() => select(e)}>
                  <img src={'./data/covers/' + e.cover} alt="" />
                  <b>{e.name}</b>
                  <small>{e.genre}</small>
                </button>
              ))}
          </div>
        </>
      ) : (
        <p>
          {query
            ? '没有匹配的游戏'
            : filter === '收藏'
              ? '点游戏封面右上角的星标加入收藏。'
              : '还没有游玩记录。'}
        </p>
      )}
    </section>
  )
}
function Lobby({ db, initial, gpu, profile, stage, model, save, enter }: Props) {
  const [tab, setTab] = useState<Tab>('library'),
    [saved, commit] = useState(initial)
  const [shown, show] = useState(initial),
    [busy, wait] = useState(false),
    [view, setView] = useState<Camera>('full')
  const request = useRef(0)
  const c = shown.appearances[shown.gender]
  const hunter = profile.games?.princess?.xp ?? 0
  const level = Math.min(20, 1 + Math.floor(Math.sqrt(hunter / 16)))
  const [part, setPart] = useState<'outfits' | 'hat' | 'glasses' | 'backpack'>('outfits')
  function tryOn(id: string) {
    const next = structuredClone(saved)
    const section = tryPiece(db[next.gender], next.appearances[next.gender], id) as typeof part
    go('wardrobe')
    setPart(section)
    preview(next)
    if (section === 'backpack') stage.set({ angle: Math.PI })
    if (section === 'hat' || section === 'glasses') camera('face')
  }
  function camera(value: Camera) {
    stage.set({ frame: value })
    setView(value)
  }
  async function preview(s: Appearance) {
    const order = ++request.current
    show(s)
    wait(true)
    await model(s.appearances[s.gender])
    if (order === request.current) wait(false)
  }
  const editing = tab === 'editor' || tab === 'wardrobe'
  function go(next: Tab) {
    if (next === tab) return
    if (editing && next !== 'editor' && next !== 'wardrobe' && shown !== saved) preview(saved)
    setPart('outfits')
    setTab(next)
    if (next !== 'editor' && next !== 'wardrobe') stage.reset()
    camera('full')
    if (!editing || (next !== 'editor' && next !== 'wardrobe')) stage.set({ angle: 0 })
    document.querySelector('main')?.scrollTo(0, 0)
  }
  return (
    <>
      <header>
        <img src="./data/icons/cherry-orbit.svg" width="43" alt="" />
        <strong>牛马宇宙</strong>
        <span>游戏大厅</span>
        <small id="gpu">{gpu}　/　Zig WASM</small>
        <button
          id="settings"
          className={tab === 'settings' ? 'on' : ''}
          onClick={() => go(tab === 'settings' ? 'library' : 'settings')}
        >
          设置
        </button>
      </header>
      <aside id="profile">
        {!editing && (
          <>
            <div className="kicker">PLAYER　/　01</div>
            <h1 id="name">{c.name}</h1>
            <div id="level">
              我的空间 Lv.{level}
              <br />
              已拥有 {profile.owned.length} 件装扮
            </div>
            <div className="platform" />
          </>
        )}
        {editing ? (
          <PreviewBar {...{ stage, view, camera, busy }} />
        ) : (
          <div className="drag">◁　拖动旋转　▷</div>
        )}
      </aside>
      <main>
        <nav>
          {(Object.keys(tabs) as Tab[]).slice(0, 4).map((k) => (
            <button key={k} id={k} className={tab === k ? 'on' : ''} onClick={() => go(k)}>
              {tabs[k]}
            </button>
          ))}
        </nav>
        {tab === 'library' && <Library {...{ profile, enter, save, busy }} />}
        {editing && (
          <Editor
            stage={stage}
            db={db}
            original={saved}
            owned={profile.owned}
            start={part}
            draft={shown}
            rename={show}
            wardrobe={tab === 'wardrobe'}
            preview={preview}
            busy={busy}
            commit={(s) => {
              rememberWorn(profile, db, s)
              save()
              commit(s)
              show(s)
            }}
            zoom={camera}
          />
        )}
        {tab === 'bag' && <Bag profile={profile} cfg={db[c.gender]} tryOn={tryOn} />}
        {tab === 'settings' && (
          <section>
            <h2>画质设置</h2>
            <p>渲染比例</p>
            <div className="tools">
              {[0.66, 0.85, 1, 1.25].map((q) => (
                <button
                  key={q}
                  className={profile.quality === q ? 'on' : ''}
                  onClick={() => {
                    profile.quality = q
                    save()
                  }}
                >
                  {Math.round(q * 100)}%
                </button>
              ))}
            </div>
            <p>图形接口</p>
            <div className="tools">
              {['auto', 'webgl'].map((v, i) => (
                <button
                  key={v}
                  className={(profile.backend || 'auto') === v ? 'on' : ''}
                  onClick={() => {
                    profile.backend = v
                    save()
                    location.reload()
                  }}
                >
                  {i ? 'WebGL 2' : '自动 · 优先 WebGPU'}
                </button>
              ))}
            </div>
            <p>切换图形接口会重新加载大厅。</p>
            <ImportProgress profile={profile} save={save} />
          </section>
        )}
      </main>
    </>
  )
}
export function mount(props: Props) {
  const root = createRoot(document.getElementById('lobby')!)
  let version = 0
  function render(initial?: Appearance) {
    if (initial) {
      props.initial = initial
      version++
    }
    root.render(
      <Lobby
        key={version}
        {...props}
        save={() => {
          props.save()
          render()
        }}
      />
    )
  }
  render()
  return render
}
