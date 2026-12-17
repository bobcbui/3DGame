const sexes = ['female', 'male']
const clothing = ['top', 'pants', 'shoes']
const colors = /^#[0-9a-f]{6}$/i
export const storeKey = 'morph-character.v2'

export function validate(db, gender, input = {}) {
  input ??= {}
  const cfg = db[gender],
    out = structuredClone(cfg.default)
  for (const key in out) {
    const v = input[key]
    if (typeof out[key] === 'number' && Number.isFinite(v)) out[key] = Math.min(100, Math.max(0, v))
    if (key.endsWith('_color') && typeof v === 'string' && colors.test(v)) out[key] = v
  }
  if (typeof input.name === 'string')
    out.name =
      Array.from(
        input.name
          .replace(/[\n\t]/g, ' ')
          .replace(/\r/g, '')
          .trim()
      )
        .slice(0, 24)
        .join('') || out.name
  out.gender = gender
  out.vroid = true
  for (const key of ['studio_eye', 'body_proportions']) out[key] = Math.min(9, Math.round(out[key]))
  if (input.hair_style == null && Number.isInteger(input.bangs))
    out.hair_style = Math.min(2, Math.max(0, input.bangs))
  if (gender === 'male' && out.hair_style >= 40 && out.hair_style < 48)
    Object.assign(out, cfg.hair.find(([, p]) => p.hair_style === out.hair_style + 8)?.[1])
  if (!cfg.hair.some(([, preset]) => preset.hair_style === out.hair_style))
    Object.assign(out, cfg.hair[0][1])
  const items = input.wardrobe ?? {}
  const look = cfg.outfits.find(([, s]) => clothing.every((k) => s[k] === items[k]))
  out.wardrobe = {}
  if (look) {
    if (!(gender === 'male' && !input.male_outfit_version && items.top === 'cream_knit'))
      Object.assign(out.wardrobe, look[1])
  } else {
    const worn = clothing.filter(
      (k) =>
        typeof items[k] === 'string' && Object.hasOwn(cfg.pieces, items[k]) && cfg.pieces[items[k]][0] === k
    )
    if (worn.length === 1) tryPiece(cfg, out, items[worn[0]])
  }
  for (const [slot, choices] of Object.entries(cfg.extras)) {
    if (choices.some(([id]) => id === items[slot])) out.wardrobe[slot] = items[slot]
  }
  return out
}
export function readRecord(db, raw) {
  if (
    raw &&
    ((raw.version != null && ![1, 2].includes(raw.version)) ||
      (raw.format && raw.format !== 'morph-character') ||
      !sexes.includes(raw.character?.gender))
  )
    throw Error('请选择原版的 character.json 或捏脸导出的角色文件')
  const gender = raw?.character?.gender || 'female',
    appearances = {}
  for (const sex of sexes) {
    appearances[sex] = validate(db, sex, sex === gender ? raw?.character : raw?.appearances?.[sex])
  }
  return { gender, appearances }
}
export function encode(state) {
  return {
    format: 'morph-character',
    version: 2,
    character: state.appearances[state.gender],
    appearances: state.appearances,
  }
}
export async function loadStudio() {
  const db = await (await fetch('./data/tables/catalog.json')).json()
  let raw,
    legacy = false
  try {
    raw = JSON.parse(localStorage.getItem(storeKey))
  } catch {}
  if (!raw && location.protocol === 'niumaverse:') {
    const response = await fetch('./legacy-character.json')
    if (response.ok) {
      raw = await response.json()
      legacy = !!raw
    }
  }
  let state
  try {
    state = readRecord(db, raw)
    if (legacy) {
      try {
        localStorage.setItem(storeKey, JSON.stringify(encode(state)))
      } catch {}
    }
  } catch {
    state = readRecord(db)
  }
  return { db, state }
}
export function selected(cfg, c, section) {
  if (section === 'outfits')
    return cfg.outfits.findIndex(([, s]) => clothing.every((k) => c.wardrobe[k] === s[k]))
  if (section === 'hair') return cfg.hair.findIndex(([, p]) => p.hair_style === c.hair_style)
  if (section === 'builds') return c.body_proportions
  return cfg[section].findIndex(([, p]) => Object.keys(p).every((k) => c[k] === p[k]))
}
export function choose(cfg, c, section, index) {
  const data = cfg[section][index][1]
  if (section === 'outfits') {
    for (const key of clothing) delete c.wardrobe[key]
    Object.assign(c.wardrobe, data)
  } else Object.assign(c, data)
}
export function randomize(db, c, random = Math.random) {
  const cfg = db[c.gender]
  const index = (list) => Math.floor(random() * list.length)
  for (const section of ['builds', 'faces', 'eyes', 'hair']) choose(cfg, c, section, index(cfg[section]))
  for (const [key, choices] of Object.entries(db.swatches)) c[key] = choices[index(choices)]
}
export function resetPart(cfg, c, section) {
  if (section === 'outfits') return choose(cfg, c, section, 0)
  if (!Array.isArray(cfg[section])) {
    delete c.wardrobe[section]
    return
  }
  const keys = new Set(cfg[section].flatMap(([, params]) => Object.keys(params)))
  if (section === 'hair') keys.add('hair_color')
  if (section === 'eyes') keys.add('eye_color')
  if (section === 'builds' || section === 'faces') keys.add('skin_color')
  for (const k of keys) if (Object.hasOwn(cfg.default, k)) c[k] = cfg.default[k]
}
export function tryPiece(cfg, c, id) {
  if (Object.hasOwn(cfg.pieces, id)) {
    const [slot] = cfg.pieces[id]
    const index = cfg.outfits.findIndex(([, items]) => items[slot] === id)
    choose(cfg, c, 'outfits', Math.max(0, index))
    if (index < 0) c.wardrobe[slot] = id
    return 'outfits'
  }
  for (const [slot, choices] of Object.entries(cfg.extras)) {
    if (choices.some(([key]) => key === id)) {
      c.wardrobe[slot] = id
      return slot
    }
  }
}
