import { corners } from './shortcuts.js'
import { estateClock } from './clock.ts'
import { sunCycle } from './sky.js'
import { mountViewfinder } from './wildlife/viewfinder.tsx'
import { seats } from '@niumaverse/character/seats.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'
import { ridingAssets } from './riding/horse.js'
import { outfit } from './combat/kit.js'
import { equipTools } from './quarry/tools.js'
import { archive } from '@niumaverse/engine/assets/assets.js'
import { poseLibrary } from './motion.js'
import { landscape } from './island.js'
import { partyLabels } from './party.js'
import { placards } from './placards.js'
import { enemyBars } from './target.js'
import { field } from './field.js'
export async function create(w) {
  w.clock = estateClock(w.progress, w.save)
  w.sunCycle = sunCycle(w)
  const [, hunt, chapters, poses, moves, riding, residents, driver, sit] = await Promise.all([
    landscape(w),
    fetch('./data/tables/hunt.json').then((r) => r.json()),
    fetch('./data/tables/chapters.json').then((r) => r.json()),
    archive('rigs/fauna.rig'),
    fetch('./data/tables/moves.json').then((r) => r.json()),
    ridingAssets(w.avatar),
    fetch('./data/tables/residents.json').then((r) => r.json()),
    archive('rigs/driver.rig'),
    seats(),
  ])
  w.sit = sit
  riding.steering = (a) => decodeMotion({ meta: driver.meta[a.bank], read: driver.read }, a, 'ride')
  riding.driver = riding.steering(w.avatar)
  hunt.moves = moves
  hunt.clips = poseLibrary(poses)
  await field(w, hunt, chapters, undefined, undefined, riding, residents)
  const hud = document.getElementById('hud')
  await equipTools(w, hud)
  enemyBars(w, hud)
  placards(w, hud)
  partyLabels(w, hud)
  await outfit(w, hud)
  corners(w, hud)
  const finder = mountViewfinder(hud, w.photos)
  w.cameraUpdates.push(finder.draw)
  w.clean.push(finder.dispose)
}
