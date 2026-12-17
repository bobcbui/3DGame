import { Group, Box3 } from 'three/webgpu'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { glb, dispose } from '@niumaverse/engine/assets/assets.js'
import { motions } from './motion.js'
import { disengage } from './combat/foes.js'
import { sparkle } from './treasure.js'
import { habitats, poseAnimal } from './wildlife/habitats.js'
import course from '../../../content/rules/course.json' with { type: 'json' }
import { surface } from './terrain.js'
import { loot } from './loot.js'

// Original trail endpoints and pack formations, in world coordinates.
const packs = [
  [
    [0, 23, -609],
    [1, 26, -612],
  ],
  [
    [1, -364, -1573],
    [2, -265, -1566],
    [4, -325, -1570],
    [1, -356, -1573],
  ],
  [
    [2, 522, -3067],
    [3, 530, -3069],
    [5, 538, -3071],
  ],
  [
    [3, 91, -4774],
    [6, 99, -4776],
  ],
]
const origins = [
  [23, -607],
  [-339, -1556],
  [527, -3064],
  [96, -4771],
]

// Keep the small encounter records resident. Load and bind skeletons only near the player.
export function hunting(w, hunt, book, load = glb) {
  const data = w.progress,
    cache = new Map(),
    animals = []
  data.guards ??= {}
  data.respawns ??= {}
  const guards = new Map(hunt.chests.filter((c) => c[5] !== -1).map((c) => [c[5], c[0]]))
  let ended = false
  function model(id) {
    if (!cache.has(id)) {
      const result = load(id)
      cache.set(id, result)
      result.catch(() => cache.delete(id))
    }
    return cache.get(id)
  }
  function spawn(site, x, z, kind, level, run = false) {
    const [name, id, hp, size, speed, tier] = hunt.species[kind]
    const obj = new Group()
    obj.position.set(x, !run && w.vault ? surface(w.physics.compute, x, z) : w.elevation(x, z), z)
    obj.visible = false
    const boss = site < 0 && !run
    const uid = site + '/' + animals.filter((f) => f.site === site).length
    const max = 2 * Math.round(hp * (1 + 0.014 * (level - 1)) * 0.5)
    const foe = {
      obj,
      site,
      boss,
      id,
      uid,
      name,
      kind,
      level,
      size,
      tier,
      max,
      health: max,
      home: obj.position.clone(),
      speed,
      run,
    }
    if (boss)
      w.markers.push({
        name,
        x,
        z,
        category: '世界首领',
        offset: 13,
        note: 'Lv.' + level + '　击败后获得超级宝箱钥匙',
      })
    animals.push(foe)
    return foe
  }
  function bind(f) {
    if (f.loading) return
    const token = (f.loading = {})
    model(f.id)
      .then((src) => {
        if (ended || f.loading !== token) return
        const mesh = clone(src)
        const box = new Box3().setFromObject(mesh)
        const scale = (f.size * (f.tier === 2 ? 1.5 : 1)) / Math.max(0.01, box.max.y - box.min.y)
        const mount = new Group()
        mount.scale.setScalar(scale)
        mount.position.y = -box.min.y * scale
        mount.add(mesh)
        mesh.animations = hunt.clips?.(f.kind) ?? mesh.animations
        f.motion = motions(mesh)
        f.mount = mount
        f.bottom = mount.position.y
        f.obj.add(mount)
        f.ready = true
      })
      .catch((err) => {
        if (!ended && f.loading === token) {
          f.failed = true
          if (!f.run) w.loadError = err
          console.error(err)
        }
      })
  }
  for (const row of hunt.beasts) spawn(...row)
  function retire(f) {
    const shared = w.sharedHunt && !f.run
    if (!shared) disengage(f)
    f.mount = null
    if (!shared && f.shielded) w.ward.reset()
    f.loading = f.failed = f.ready = f.obj.visible = false
    if (!shared) f.burning = f.warning = null
    f.motion?.dispose()
    f.motion = undefined
    f.obj.removeFromParent()
    f.obj.traverse((o) => {
      if (o.skeleton) o.skeleton.dispose()
    })
    f.obj.clear()
  }
  let party = [],
    origin,
    away = 0
  const followed = new Set()
  function trailClue() {
    if (w.vault || party.length) return
    for (const [area, path] of course.trails.entries()) {
      if (followed.has(area)) continue
      for (const i of [1, 3])
        if (w.near(...path[i], 6)) return { area, prompt: 'F 循迹　' + course.clues[area][i] }
    }
  }
  function startHunt() {
    const area = w.atlas.camps.findIndex(([x, z]) => w.near(x, z, 9))
    if (area >= 0) begin(area)
  }
  function begin(area) {
    if (w.sharedHunt) return w.sharedHunt.begin(area)
    if (!w.vault) startPack(area, book.level())
  }
  function packLevel(area, i, rank) {
    const min = area * 5 + 1
    return Math.min(min + 4, min + i + Math.floor(Math.max(0, rank - min) / 4))
  }
  function startPack(area, rank) {
    if (party.length) return
    followed.add(area)
    origin = origins[area]
    away = 0
    party = packs[area].map(([kind, x, z], i) => {
      const level = packLevel(area, i, rank)
      const f = spawn('trail/' + area + '/' + i, x, z, kind, level)
      f.trail = true
      return f
    })
    habitats(party, area)
    book.message('营地追踪已开始　按 M 查看猎场')
  }
  function observe(area) {
    if (!w.sharedHunt && party.length && origin !== origins[area] && !w.near(...origin, 100)) endHunt()
    if (w.near(...origins[area], 100)) begin(area)
  }
  const trailMarks = () =>
    party
      .filter((f) => !f.dead)
      .map((f) => ({
        category: '追踪',
        name: f.name,
        x: f.home.x,
        z: f.home.z,
        offset: 4,
        note: '营地追踪　Lv.' + f.level,
      }))
  function status() {
    if (!party.length) return ''
    const living = party.filter((f) => !f.dead)
    if (!living.length) return ''
    const { x, z } = living[0].obj.position
    return (
      '营地追踪　剩余 ' +
      living.length +
      '　' +
      living[0].name +
      ' ' +
      Math.round(Math.hypot(w.player.position.x - x, w.player.position.z - z)) +
      ' 米　M 地图'
    )
  }
  function endHunt() {
    for (const f of party) {
      retire(f)
      animals.splice(animals.indexOf(f), 1)
    }
    party = []
  }
  w.ticks.push((_, dt) => {
    if (!party.length || w.sharedHunt) return
    away = !w.vault && w.near(...origin, 100) ? 0 : away + dt
    if (party.every((f) => f.dead) || away > 3 || w.vault) endHunt()
  })
  function clearRun() {
    w.enemies.length = 0
    for (let i = animals.length - 1; i >= 0; i--)
      if (animals[i].run) {
        retire(animals[i])
        animals.splice(i, 1)
      }
  }
  w.clean.push(() => {
    ended = true
    animals.forEach(retire)
    for (const m of cache.values()) m.then((obj) => dispose(obj)).catch(() => {})
  })
  // The LAN simulation owns only the outdoor population. Dungeons and
  // their numbered instances are always local.
  const roster = {
    animals,
    guards,
    book,
    origins,
    packs,
    packLevel,
    startPack,
    endHunt,
    get party() {
      return party
    },
    get area() {
      return party.length ? origins.indexOf(origin) : -1
    },
    retire,
    reset() {
      endHunt()
      w.ward.reset()
      for (const f of animals)
        if (!f.run) {
          if (f.loading) retire(f)
          disengage(f)
          f.health = f.max
          f.alert = f.usedWard = f.shielded = false
          f.burning = f.replica = f.contributors = f.contacts = null
          f.simulated = f.simMoving = false
          f.stagger = 0
          f.obj.position.copy(f.home)
        }
      w.enemies = w.enemies.filter((f) => f.run)
      w.combat.reset()
    },
  }
  w.herd = roster
  w.defeated = (f) => {
    if (f.run) {
      f.dead = true
      sparkle(w, f.obj, 0x91f0ff)
      return
    }
    w.unlock('pine_water_hat')
    if (f.trail) f.dead = true
    else data.respawns[f.uid] = Date.now() + (f.boss ? 480000 : 120000)
    const guard = guards.get(f.site)
    if (guard && !animals.some((o) => o.site === f.site && o.health > 0)) data.guards[guard] = true
    loot(w, book, f)
    if (f.trail && party.every((o) => o.dead)) book.message('本轮营地追踪完成　战利品已放入背包')
    sparkle(w, f.obj, 0x91f0ff)
  }
  w.ticks.push((t, dt) => {
    const now = Date.now()
    w.sharedHunt?.advance(dt)
    w.enemies.length = 0
    for (const f of animals) {
      const d = f.home.distanceTo(w.player.position)
      const guard = guards.get(f.site)
      if (
        w.transit?.active ||
        f.run !== !!w.vault ||
        f.dead ||
        d > 140 ||
        (w.sharedHunt && !f.run
          ? !w.sharedHunt.visible(f)
          : (!f.boss && guard && (data.guards[guard] || data.opened[guard])) || data.respawns[f.uid] > now)
      ) {
        if (f.loading) retire(f)
        continue
      }
      if (f.health <= 0) {
        f.burning = f.warning = null
        f.health = f.max
        f.obj.position.copy(f.home)
      }
      if (!f.ready) {
        bind(f)
        continue
      }
      if (!f.obj.parent) w.scene.add(f.obj)
      f.obj.visible = true
      w.enemies.push(f)
    }
    let boss
    for (const f of w.enemies) {
      const d = f.home.distanceTo(w.player.position)
      const p = f.obj.position
      const x = p.x,
        z = p.z
      if (w.sharedHunt && !f.run) w.sharedHunt.animate(f, dt)
      else if (d > 50) {
        if (f.alert) {
          disengage(f)
          f.alert = false
        }
        f.observation = ''
        f.drinking = false
        p.copy(f.home)
      } else w.combat.engage(f, p.distanceTo(w.player.position), dt)
      if (f.tier === 2 && (f.alert || f.shielded) && f.health > 0 && (!boss || f === w.target)) boss = f
      f.mount.position.y = f.bottom + (f.lift || 0)
      f.mount.rotation.x = f.stagger > t ? -0.85 * Math.min(1, (f.stagger - t) * 4) : f.pitch || 0
      if (f.motion && d <= 55)
        f.motion.step(
          dt,
          Math.abs(p.x - x) + Math.abs(p.z - z) > 0.0001 || (w.sharedHunt && f.simMoving),
          !!(f.warning || f.pounce),
          t - f.hurt < 0.24
        )
      poseAnimal(f, dt)
    }
    w.encounter = boss
    // Keep the player's yaw and manual look input when widening the boss view.
    const zoom = boss && !w.gather.active && !w.first && !w.placing && !w.swim ? 1 : 0
    const blend = zoom + ((w.orbitBlend ?? 0) - zoom) * Math.exp(-dt * 5)
    w.orbitBlend = blend
    w.orbitDistance = w.distance + 4.3 * blend
    w.orbitPitch = Math.min(1.24, w.pitch + 0.43 * blend)
  })
  return { spawn, clearRun, model, startHunt, trailMarks, trailClue, begin, observe, status }
}
