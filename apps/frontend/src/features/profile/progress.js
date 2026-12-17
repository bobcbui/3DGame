import { mergeGarage } from '@niumaverse/games/princess/shared/garage/records.mjs'
import {
  files,
  decodeLegacy,
  marker,
  sources,
  starter,
  starterBag,
} from '@niumaverse/games/princess/shared/legacy.mjs'
import { mergeLedger } from '@niumaverse/games/princess/shared/quests/ledger.mjs'
import { selected } from '@niumaverse/character/record.js'

const union = (a = [], b = []) => [...new Set([...a, ...b])]
export function unlock(profile, id) {
  if (!Object.hasOwn(sources, id) || profile.owned.includes(id)) return false
  profile.owned.push(id)
  return true
}
export function rememberWorn(profile, db, state) {
  profile.owned = union(starter, profile.owned)
  for (const c of Object.values(state.appearances)) {
    const cfg = db[c.gender]
    const slots = selected(cfg, c, 'outfits') < 0 ? Object.keys(c.wardrobe) : Object.keys(cfg.extras)
    for (const slot of slots) unlock(profile, c.wardrobe[slot])
  }
}
export function migrate(profile, records) {
  const games = (profile.games ??= {})
  const estate = (games.princess ??= {})
  const imported = (profile.imported ??= [])
  profile.owned = union(starter, profile.owned)
  let added = 0
  for (const row of records) {
    if (!row) continue
    if (row.kind === 'cosmetic') {
      if (unlock(profile, row.id)) added++
      continue
    }
    let supplemented = false
    if (row.kind === 'space' && row.clockEpoch && !estate.clockEpoch) {
      estate.clockEpoch = row.clockEpoch
      supplemented = true
    }
    // Supplement the atlas fields once without restoring previously spent items.
    if (row.kind === 'space' && !profile.importedAtlas) {
      profile.importedAtlas = true
      profile.bag ??= {}
      for (const [name, n] of Object.entries(row.materials ?? {}))
        profile.bag[name] = Math.max(profile.bag[name] ?? 0, n)
      for (const field of ['opened', 'guards', 'collected'])
        if (row.state[field]) {
          const dest = (estate[field] ??= {})
          for (const [id, n] of Object.entries(row.state[field]))
            dest[id] = field === 'collected' ? Math.max(n, dest[id] ?? 0) : true
        }
      if (row.state.seed) estate.seed ??= row.state.seed
      supplemented = true
    }
    if (row.kind === 'space' && row.state.beasts && !profile.importedHunt) {
      profile.importedHunt = true
      for (const field of ['beasts', 'clears']) {
        const dest = (estate[field] ??= {})
        for (const [i, n] of row.state[field].entries())
          if (n > (dest[i] ?? 0)) {
            dest[i] = n
            supplemented = true
          }
      }
      if (row.state.crystalReward) estate.crystalReward = true
      estate.dungeon = Math.max(estate.dungeon ?? 0, estate.clears[0] ?? 0)
    }
    if (row.kind === 'space' && row.combat && !profile.importedCombat) {
      profile.importedCombat = true
      if (!estate.combat) {
        estate.combat = structuredClone(row.combat)
        estate.combat.arms[0].level = Math.max(estate.swordRank ?? 1, estate.combat.arms[0].level)
        supplemented = true
      }
    }
    if (row.kind === 'space' && row.earth && !profile.importedEarth) {
      profile.importedEarth = true
      const current = estate.earth
      if (!current || (!current.changed && !Object.keys(current.cells).length && !current.drops.length)) {
        estate.earth = structuredClone(row.earth)
        supplemented = true
      }
    }
    if (row.kind === 'space' && !profile.importedHome && row.home) {
      profile.importedHome = true
      if (!estate.home?.length && row.home.length) {
        estate.home = row.home
        supplemented = true
      }
      if (row.state.swordRank > 1) estate.swordRank = Math.max(estate.swordRank ?? 1, row.state.swordRank)
      if (row.trees && !estate.trees) {
        estate.trees = row.trees
        supplemented = true
      }
      if (row.hasCraftStock) estate.craftStock = true
    }
    if (row.kind === 'space' && row.commissions && !profile.importedCommissions) {
      profile.importedCommissions = true
      mergeLedger(estate, row.commissions)
      supplemented = true
    }
    if (row.kind === 'estate' && row.displayed && !estate.displayed) {
      estate.displayed = true
      supplemented = true
    }
    if (row.kind === 'space' && row.routes && !profile.importedRoutes) {
      profile.importedRoutes = true
      estate.riding ??= {}
      estate.riding.routes ??= structuredClone(row.routes)
      supplemented = true
    }
    if (row.kind === 'space' && row.garage && !profile.importedGarage) {
      profile.importedGarage = true
      estate.garage = mergeGarage(row.garage, estate.garage)
      supplemented = true
    }
    if (row.kind === 'space' && row.courier && !profile.importedCourier) {
      profile.importedCourier = true
      const current = estate.courier
      estate.courier = {
        records: { ...row.courier.records, ...current?.records },
        order: current ? current.order : row.courier.order,
      }
      supplemented = true
    }
    if (row.kind === 'space' && row.bellBest && !profile.importedBells) {
      profile.importedBells = true
      estate.bellBest = Math.max(estate.bellBest ?? 0, row.bellBest)
      supplemented = true
    }
    if (row.photos && !profile.importedPhotos) {
      profile.importedPhotos = true
      estate.photos = {
        album: { ...row.photos.album, ...estate.photos?.album },
        frame: estate.photos?.frame ?? row.photos.frame,
      }
      supplemented = true
    }
    if (row.fishing && !profile.importedFishing) {
      profile.importedFishing = true
      const current = estate.fishing
      estate.fishing = {
        log: { ...row.fishing.log, ...current?.log },
        shown: current?.shown ?? row.fishing.shown,
      }
      supplemented = true
    }
    if (row.riding && !profile.importedRiding?.[row.kind]) {
      profile.importedRiding ??= {}
      profile.importedRiding[row.kind] = true
      const riding = estate.riding ?? {}
      for (const [key, value] of Object.entries(row.riding)) {
        const next =
          key === 'best'
            ? Math.min(riding.best ?? Infinity, value)
            : key === 'jumps'
              ? (riding.jumps ?? 0) | value
              : (riding[key] ?? value)
        if (riding[key] !== next) {
          riding[key] = next
          estate.riding = riding
          supplemented = true
        }
      }
      if (row.kind === 'space' && row.bag.白虎纹马毯 && !profile.bag?.白虎纹马毯) {
        profile.bag ??= {}
        profile.bag.白虎纹马毯 = 1
        supplemented = true
      }
    }
    if (row.kind === 'estate' && !profile.importedPractice) {
      profile.importedPractice = true
      if (row.targets || row.swordHits) {
        estate.targets = (estate.targets ?? 0) | (row.targets ?? 0)
        estate.swordHits = Math.max(estate.swordHits ?? 0, row.swordHits ?? 0)
        supplemented = true
      }
    }
    if (imported.includes(row.kind)) {
      if (supplemented) added++
      continue
    }
    switch (row.kind) {
      case 'space': {
        const ruins = (games.shooter ??= {})
        ruins.awards = union(ruins.awards, row.awards)
        profile.bag ??= {}
        for (const [label, n] of Object.entries(row.bag))
          profile.bag[label] = Math.max(n, profile.bag[label] ?? 0)
        for (const [key, n] of Object.entries(row.state)) {
          if (['opened', 'guards', 'collected', 'seed', 'clears', 'beasts', 'crystalReward'].includes(key))
            continue
          if (key === 'tracks') estate.tracks = { ...estate.tracks, ...n }
          else estate[key] = Math.max(estate[key] ?? 0, n)
        }
        const previous = profile.princess ?? 0
        profile.princess = Math.max(previous, estate.xp)
        profile.xp = (profile.xp ?? 0) + profile.princess - previous
        break
      }
      case 'estate':
        estate.camps = { ...estate.camps, ...row.camps }
        break
      case 'library':
        profile.stars = union(profile.stars, row.stars)
        profile.recent = union(profile.recent, row.recent)
        break
      default:
        continue
    }
    imported.push(row.kind)
    added++
  }
  if (!profile.initialItems) {
    if (!imported.includes('space')) profile.bag = { ...starterBag, ...profile.bag }
    profile.initialItems = true
  }
  return added
}
export async function restore(profile, db, state) {
  if (profile.bag?.潮汐港旅行车) {
    profile.bag.峡谷旅行车 = Math.max(profile.bag.峡谷旅行车 || 0, profile.bag.潮汐港旅行车)
    delete profile.bag.潮汐港旅行车
  }
  for (const key of ['stars', 'recent'])
    if (profile[key]) profile[key] = profile[key].filter((id) => id !== 'harbor')
  let rows = []
  if (
    location.protocol === 'niumaverse:' &&
    (!profile.legacyChecked ||
      !profile.atlasChecked ||
      !profile.huntChecked ||
      !profile.homeChecked ||
      !profile.commissionsChecked ||
      !profile.garageChecked ||
      !profile.routesChecked ||
      !profile.earthChecked)
  ) {
    try {
      const response = await fetch('./legacy-progress.json')
      if (response.ok) {
        const result = await response.json()
        rows = result.rows
        profile.commissionsChecked =
          profile.garageChecked =
          profile.routesChecked =
          profile.earthChecked =
          profile.homeChecked =
          profile.huntChecked =
          profile.atlasChecked =
          profile.legacyChecked =
            result.complete
      }
    } catch {
      console.warn('暂时无法读取原版存档，下次启动将重试')
    }
  }
  migrate(profile, rows)
  rememberWorn(profile, db, state)
}
export async function importFiles(list) {
  const rows = []
  for (const file of list) {
    const piece = marker(file.name)
    if (piece) rows.push(piece)
    else if (files.includes(file.name) && file.size <= 16 * 1024 * 1024) {
      try {
        const row = decodeLegacy(file.name, JSON.parse(await file.text()))
        if (row) rows.push(row)
      } catch {}
    }
  }
  return rows
}
