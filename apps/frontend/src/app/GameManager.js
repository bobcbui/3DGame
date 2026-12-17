import { enterSession } from '@niumaverse/networking/session.ts'
import { finishes } from '@niumaverse/games/princess/shared/legacy.mjs'
import { World } from '@niumaverse/engine/scene/world.js'
import { unlock } from '../features/profile/progress.js'

export async function loadGame({ selected, actor, spatial, db, profile, save, openPanel, notify }) {
  const id = selected.id
  let next
  try {
    const { simulation } = await import('@niumaverse/engine/physics/physics.js')
    next = new World(
      selected,
      await simulation(spatial, selected.physics, actor.eyeY),
      actor,
      (n, item) => {
        if (item) {
          profile.bag ??= {}
          profile.bag[item] = (profile.bag[item] || 0) + 1
        }
        const before = profile[id]
        profile.xp += n
        profile[id] = (before || 0) + n
        try {
          save()
        } catch (error) {
          profile.xp -= n
          profile[id] = before
          if (item) profile.bag[item]--
          throw error
        }
      }
    )
    profile.games ??= {}
    next.progress = profile.games[id] ??= {}
    next.bag = profile.bag ??= {}
    next.unlock = (item) => {
      if (!unlock(profile, item)) return
      save()
      const cfg = db.female
      const name =
        finishes[item] ??
        cfg.pieces[item]?.[1] ??
        Object.values(cfg.extras)
          .flat()
          .find(([id]) => id === item)?.[1]
      next.noticeUntil = next.elapsed + 3
      notify(name)
    }
    next.studio = db
    next.owned = profile.owned
    next.save = save
    next.panel = openPanel
    await next.load()
    const session = await enterSession(id)
    if (session) {
      next.session = session
      next.clean.push(session.close)
      next.ticks.push(() => session.update(next.player.position))
    }
    if (selected.room) {
      const { room } = await import('../features/multiplayer/roomSession.js')
      next.net = room(next)
    }
    return next
  } catch (error) {
    next?.destroy()
    throw error
  }
}
