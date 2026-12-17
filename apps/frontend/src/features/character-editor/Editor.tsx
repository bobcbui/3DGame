import type { Stage } from '@niumaverse/ui/PreviewBar.tsx'
import { useRef, useState, useEffect } from 'react'
import {
  randomize,
  resetPart,
  choose,
  selected,
  readRecord,
  encode,
  storeKey,
} from '@niumaverse/character/record.js'

import {
  tile,
  type Character,
  type Camera,
  type Appearance,
  type Studio,
  type Part,
  type Dye,
  type Section,
} from '@niumaverse/character/studio.ts'
const parts: Record<Part, string> = { hat: '帽子', glasses: '眼镜', backpack: '背饰' }
const colors: Record<Dye, string> = { eye_color: '瞳色', hair_color: '发色', skin_color: '肤色' }
const tabs: Record<Section, string> = {
  builds: '身材',
  faces: '脸型',
  eyes: '眼型',
  hair: '发型',
  outfits: '套装',
}
const keys = <K extends string>(object: Record<K, unknown>) => Object.keys(object) as K[]
function download(data: Appearance) {
  const a = document.createElement('a')
  a.download = 'character.json'
  a.href = URL.createObjectURL(
    new Blob([JSON.stringify(encode(data), null, 2)], { type: 'application/json' })
  )
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 1500)
}
interface Props {
  stage: Stage
  db: Studio
  original: Appearance
  draft: Appearance
  rename: (s: Appearance) => void
  owned: string[]
  start: 'outfits' | Part
  wardrobe: boolean
  busy: boolean
  preview: (s: Appearance) => void
  commit: (s: Appearance) => void
  zoom: (v: Camera) => void
}
export function Editor({
  stage,
  db,
  owned,
  start,
  draft,
  rename,
  original,
  wardrobe,
  busy,
  preview,
  commit,
  zoom,
}: Props) {
  const [data, set] = useState(draft),
    [facePart, setFace] = useState<Section | Part>('builds'),
    [wearPart, setWear] = useState<Section | Part>(start)
  useEffect(() => {
    if (wardrobe) setWear(start)
    else setFace('builds')
  }, [wardrobe, start])
  const section = wardrobe ? wearPart : facePart
  const [error, notice] = useState('')
  const before = useRef<Appearance[]>([]),
    after = useRef<Appearance[]>([])
  const file = useRef<HTMLInputElement>(null)
  const typing = useRef(false)
  const sex = data.gender,
    c = data.appearances[sex],
    cfg = db[sex]
  function apply(next: Appearance, save = true) {
    if (save) {
      before.current = [...before.current.slice(-29), data]
      after.current = []
    }
    set(next)
    preview(next)
    notice('')
  }
  function edit(change: (item: Character) => void) {
    const next = structuredClone(data)
    change(next.appearances[sex])
    apply(next)
  }
  function history(from: Appearance[], to: Appearance[]) {
    const next = from.pop()
    if (next) {
      to.push(data)
      apply(next, false)
    }
  }
  useEffect(() => {
    function keys(e: KeyboardEvent) {
      if (
        !(e.ctrlKey || e.metaKey) ||
        e.target instanceof HTMLInputElement ||
        !['KeyZ', 'KeyY'].includes(e.code)
      )
        return
      e.preventDefault()
      if (e.shiftKey || e.code === 'KeyY') history(after.current, before.current)
      else history(before.current, after.current)
    }
    window.addEventListener('keydown', keys)
    return () => window.removeEventListener('keydown', keys)
  })
  function select(id: Section | Part) {
    if (wardrobe) setWear(id)
    else setFace(id)
    zoom(id === 'builds' || id === 'outfits' ? 'full' : id === 'backpack' ? 'waist' : 'face')
  }
  async function upload(source?: File) {
    if (!source) return
    try {
      if (source.size > 512 * 1024) throw Error('角色文件过大')
      const raw = JSON.parse(await source.text())
      if (!raw?.character) throw Error('请选择角色 JSON 文件')
      apply(readRecord(db, raw) as Appearance)
    } catch (e) {
      notice(e instanceof Error ? e.message : '无法读取角色文件')
    }
  }
  function save() {
    try {
      const next = readRecord(db, encode(data)) as Appearance
      localStorage.setItem(storeKey, JSON.stringify(encode(next)))
      commit(next)
      set(next)
      notice('已保存')
    } catch {
      notice('保存失败，请检查浏览器存储权限')
    }
  }
  const active = section in tabs ? selected(cfg, c, section) : -1
  const panel = section as Section,
    slot = section as Part
  const dye: Dye | undefined = (
    { faces: 'skin_color', builds: 'skin_color', eyes: 'eye_color', hair: 'hair_color' } as const
  )[section as 'faces' | 'eyes' | 'builds' | 'hair']
  return (
    <section className="studio">
      <div className="tools">
        {(['female', 'male'] as const).map((k) => (
          <button
            key={k}
            data-sex={k}
            className={sex === k ? 'on' : ''}
            onClick={() => apply({ ...data, gender: k })}
          >
            {k === 'male' ? '男' : '女'}
          </button>
        ))}
        <input
          aria-label="昵称"
          value={c.name}
          maxLength={24}
          onBlur={() => {
            typing.current = false
          }}
          onChange={(e) => {
            if (!typing.current) {
              before.current = [...before.current.slice(-29), data]
              after.current = []
              typing.current = true
            }
            const next = structuredClone(data)
            next.appearances[sex].name = e.target.value
            set(next)
            rename(next)
            notice('')
          }}
        />
        <button disabled={!before.current.length} onClick={() => history(before.current, after.current)}>
          撤销
        </button>
        <button disabled={!after.current.length} onClick={() => history(after.current, before.current)}>
          重做
        </button>
        <button
          onPointerDown={(e) => {
            e.currentTarget.setPointerCapture(e.pointerId)
            stage.set({ compare: true })
            preview(original)
          }}
          onLostPointerCapture={() => {
            stage.set({ compare: false })
            preview(data)
          }}
        >
          按住对比
        </button>
      </div>
      <div className="tools categories">
        {(wardrobe
          ? keys({ outfits: tabs.outfits, ...parts })
          : keys(tabs).filter((k) => k !== 'outfits')
        ).map((k) => (
          <button key={k} data-part={k} className={section === k ? 'on' : ''} onClick={() => select(k)}>
            {{ ...tabs, ...parts }[k]}
          </button>
        ))}
      </div>
      {dye && (
        <div className="tools swatches">
          <span>{colors[dye]}</span>
          {db.swatches[dye].map((v) => (
            <button
              aria-label={colors[dye] + v}
              key={v}
              className={c[dye] === v ? 'pick' : ''}
              style={{ background: v }}
              onClick={() => edit((o) => (o[dye] = v))}
            />
          ))}
        </div>
      )}
      <div className="options">
        {section in tabs ? (
          cfg[panel].map(([name, , , desc], i) => (
            <button
              data-choice={i}
              key={section + i}
              title={desc || name}
              className={active === i ? 'pick' : ''}
              onClick={() => edit((o) => choose(cfg, o, panel, i))}
            >
              <div style={tile(db, sex, panel, i)} />
              {name}
            </button>
          ))
        ) : (
          <>
            <button
              className={!c.wardrobe[slot] ? 'pick' : ''}
              onClick={() => edit((o) => delete o.wardrobe[slot])}
            >
              <div>―</div>不佩戴
            </button>
            {cfg.extras[slot]
              .filter(([id]) => owned.includes(id) || c.wardrobe[slot] === id)
              .map(([id, name, img]) => (
                <button
                  key={id}
                  className={c.wardrobe[slot] === id ? 'pick' : ''}
                  onClick={() => edit((o) => (o.wardrobe[slot] = id))}
                >
                  <div style={{ backgroundImage: 'url(./data/textures/characters/' + img + ')' }} />
                  {name}
                </button>
              ))}
          </>
        )}
      </div>
      {wardrobe && section === 'outfits' && <p>{cfg.outfits[active]?.[3] ?? '正在试穿背包中的单件奖励'}</p>}
      <footer className="tools">
        <input
          hidden
          type="file"
          accept=".json"
          ref={file}
          onChange={(e) => {
            upload(e.target.files?.[0])
            e.target.value = ''
          }}
        />
        <button onClick={() => file.current?.click()}>导入</button>
        <button onClick={() => download(data)}>导出</button>
        {!wardrobe && <button onClick={() => edit((o) => randomize(db, o))}>随机搭配</button>}
        <button onClick={() => edit((o) => resetPart(cfg, o, section))}>重置此项</button>
        <button title="恢复上次保存的造型" onClick={() => apply(original)}>
          还原
        </button>
        <small role="status">{busy ? '装配中…' : error || (data !== original ? '未保存' : '')}</small>
        <button className="primary" id="save" disabled={busy || !c.name.trim()} onClick={save}>
          保存造型
        </button>
      </footer>
    </section>
  )
}
