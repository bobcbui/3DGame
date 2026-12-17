// This module runs in Electron before IPC and in the browser's manual import.
// Project only recognized fields. Old saves also contain private multiplayer records.
import { oldLedger } from './quests/ledger.mjs'
import { oldRoutes } from './riding/library.mjs'
import { oldGarage } from './garage/records.mjs'
import { oldOrders } from './courier/orders.mjs'
import { legacyPhotos } from './wildlife/album.mjs'
import { importCatch } from './angling/catch.mjs'
import { normalize } from './combat/loadout.mjs'
import { legacyEarth, supplies } from './quarry/items.mjs'
import { legacyHome, props } from './home/catalog.mjs'
const games = {
  PlayCultivation: 'princess',
  PlayCargoShip: 'shooter',
  PlayDefense: 'defense',
  PlayFogHarbor: 'fogharbor',
  PlayStargate: 'stargate',
}
const items = {
  ...Object.fromEntries(Object.entries(props).map(([id, [label]]) => [id, label])),
  estate_white_crag_saddlecloth: '白虎纹马毯',
  ruin_aid_kit: '废墟急救包',
  world_boss_key: '世界首领宝箱钥匙',
  wild_beast_fang: '野兽利齿',
  wild_beast_hide: '柔韧兽皮',
  wild_beast_scale: '元素鳞片',
  wild_beast_feather: '风羽',
  wild_beast_core: '首领核心',
  wild_beast_fin: '灵溪鱼鳍',
  ruin_light_gun: '轻机枪携行证',
  ruin_rotary_gun: '便携加特林携行证',
  harbor_touring_car: '峡谷旅行车',
  racing_sprint_kart: '海岬竞速卡丁车',
}
export const starterBag = { 观景亭: 1, 鼠尾草布沙发: 1, 胡桃木书桌: 1, 蔷薇长剑: 1 }
export const starter = ['field_hat', 'forest_pack', 'cream_knit', 'denim', 'cream_shoes']
export const finishes = {
  weapon_skin_rally: '赛道夕照',
  weapon_skin_ruins: '暮紫守望',
  weapon_skin_runner: '远行琥珀',
}
const past = '往期奖励'
export const sources = {
  pine_water_hat: '我的空间 · 猎场战利品',
  pine_bamboo_hat: past,
  herb_lilac: past,
  herb_mugwort: past,
  navy_cap: '汐港废墟 · 首次击倒敌人',
  night_jacket: '汐港废墟 · 单局击倒 10 名敌人',
  cargo: '钢铁峡谷 · 首次击毁敌车',
  oval_teal: '钢铁峡谷 · 首次获胜',
  jogger: past,
  amber_shoes: past,
  mint_jacket: past,
  round_gold: past,
  berry_beanie: '保卫萝莉 · 守住第一波',
  violet_pack: '保卫萝莉 · 守住全部波次',
  sand_pack: past,
  ink_shoes: past,
  square_ink: past,
  weapon_skin_rally: past,
  weapon_skin_ruins: '汐港废墟 · 击退 20 波尸潮',
  weapon_skin_runner: past,
}
const valid = (value) => value && typeof value === 'object' && !Array.isArray(value)
const count = (n, limit = 999999) => (Number.isSafeInteger(n) && n > 0 ? Math.min(n, limit) : 0)
const ids = (values) => [
  ...new Set(
    (Array.isArray(values) ? values : [])
      .filter((v) => typeof v === 'string' && Object.hasOwn(games, v))
      .map((v) => games[v])
  ),
]
export const files = ['character.space.json', 'character.estate.json', 'character.library.json']
function legacyTrees(saved) {
  const removed = {},
    planted = {}
  if (Array.isArray(saved?.removed)) {
    for (const key of saved.removed)
      if (typeof key === 'string' && /^(oak|birch|fir|palm):-?\d{1,7}:-?\d{1,7}$/.test(key))
        removed[key] = true
  }
  for (const [key, row] of Object.entries(saved?.planted ?? {})) {
    if (!Array.isArray(row) || row.length !== 3 || !row.every(Number.isFinite)) continue
    const [x, z, time] = row
    if (
      x < -38303 ||
      x > 19297 ||
      z < -21031 ||
      z > 17369 ||
      key !== 'planted:' + Math.round(x * 100) + ':' + Math.round(z * 100)
    )
      continue
    planted[key] = [x, z, Math.max(0, Math.min(Date.now(), Math.round(time * 1000)))]
  }
  if (Object.keys(removed).length || Object.keys(planted).length) return { removed, planted }
}
export function decodeLegacy(name, raw) {
  if (!valid(raw)) return
  if (
    name === files[0] &&
    raw.format === 'morph-space' &&
    [1, 2, 3].includes(raw.version) &&
    valid(raw.items)
  ) {
    const bag = {},
      s = raw.settings ?? {},
      courseTime =
        typeof raw.player_id === 'string'
          ? count(s.courses?.records?.['stable_ford/1/1']?.[raw.player_id]?.ms, 86400000)
          : 0,
      tracks = {},
      opened = {},
      guards = {},
      materials = {},
      collected = {}
    const stash = s.estate_crafting
    for (const [id, title] of Object.entries(supplies)) {
      const n = stash?.items?.[id]
      if (Number.isSafeInteger(n) && n > 0 && n <= 1000000) materials[title] = n
    }
    const now = Date.now()
    for (const [id, sec] of Object.entries(stash?.world?.gathered ?? {})) {
      if (
        /^trail_gather_\d{2}$/.test(id) &&
        Number.isFinite(sec) &&
        sec * 1000 > now &&
        sec * 1000 <= now + 240000
      )
        collected[id] = Math.floor(sec * 1000)
    }
    for (const [id, value] of Object.entries(raw.awards ?? {})) {
      const m =
        /^wild_chest(_guard)?\/(road_cache_\d{2}|boss_vault_0[0-5]|(?:meadow|river|canyon|cliff|snow|summit)_cache)$/.exec(
          id
        )
      if (value === true && m) (m[1] ? guards : opened)[m[2]] = true
    }
    for (const [id, label] of Object.entries(items))
      if (count(raw.items[id])) bag[label] = count(raw.items[id])
    for (let i = 0; i < count(s.white_crag_track, 3); i++) tracks[i] = true
    return {
      kind: 'space',
      awards: [
        'ruin_wave_1',
        'ruin_wave_5',
        'ruin_wave_10',
        'ruin_wave_15',
        'ruin_permit_5',
        'ruin_permit_10',
      ].filter((id) => raw.awards?.[id] === true),
      bag,
      materials,
      home: legacyHome(raw),
      commissions: oldLedger(raw),
      routes: oldRoutes(s, raw.player_id),
      garage: oldGarage(s),
      courier: oldOrders(s, raw.awards),
      ...(Number.isFinite(s.estate_clock_epoch) && s.estate_clock_epoch > 0
        ? { clockEpoch: s.estate_clock_epoch }
        : {}),
      bellBest: count(s.bell_best, 6),
      fishing: importCatch(s),
      photos: legacyPhotos(s),
      combat: normalize(s),
      riding: {
        ...(courseTime ? { best: courseTime } : {}),
        ...(s.riding_lessons?.recall === true ? { recall: true } : {}),
        ...(s.riding_lessons?.scent === true ? { scent: true } : {}),
        ...(typeof s.tiger_cloth === 'boolean' ? { tiger: s.tiger_cloth } : {}),
      },
      earth: legacyEarth(stash),
      trees: legacyTrees(stash?.world?.trees),
      hasCraftStock: !!valid(stash?.items),
      state: {
        xp: count(s.hunter_xp, 5776),
        hunt: count(s.hunt_count),
        beasts: Array.from({ length: 84 }, (_, i) => count(s.beast_counts?.[i])),
        crystalReward: raw.awards?.estate_crystal_carbine_unlocked === true,
        boss: count(s.boss_count),
        dungeon: count(s.dungeon_clears?.[0]),
        clears: [0, 1, 2].map((i) => count(s.dungeon_clears?.[i])),
        step: count(s.main_story_step, 6),
        crystals: count(s.star_crystals),
        credits: count(s.practice_credits ?? 4, 99999),
        swordRank: Math.max(1, count(s.gear_level_sword, 5)),
        ...(count(s.world_seed, 2147483647) ? { seed: count(s.world_seed, 2147483647) } : {}),
        ...(Object.keys(opened).length ? { opened } : {}),
        ...(Object.keys(guards).length ? { guards } : {}),
        ...(Object.keys(collected).length ? { collected } : {}),
        tracks,
      },
    }
  }
  if (name === files[1] && raw.format === 'lakeside_journal' && raw.version === 1 && valid(raw.camps)) {
    const camps = {}
    for (let i = 0; i < 4; i++) if (raw.camps[i] === true) camps[i] = true
    return {
      kind: 'estate',
      camps,
      riding: {
        ...(raw.fed === true ? { fed: true } : {}),
        ...(raw.ridden === true ? { ridden: true } : {}),
        ...(count(raw.jumps, 7) ? { jumps: count(raw.jumps, 7) } : {}),
      },
      displayed: raw.displayed === true,
      targets: count(raw.targets, 7),
      swordHits: count(raw.sword_hits),
    }
  }
  if (name === files[2] && (Array.isArray(raw.favorites) || Array.isArray(raw.recent)))
    return { kind: 'library', stars: ids(raw.favorites), recent: ids(raw.recent) }
}
export function marker(filename) {
  if (!filename.endsWith('.owned')) return
  const id = filename.slice(0, -6)
  if (Object.hasOwn(sources, id)) return { kind: 'cosmetic', id }
}
