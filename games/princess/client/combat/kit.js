import * as T from 'three/webgpu'
import { glb, archive, dispose } from '@niumaverse/engine/assets/assets.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'
import rules from '../../../../content/rules/combat.json' with { type: 'json' }
import { mountSkills } from './Hud.tsx'
import { effects } from './effects.js'

export async function outfit(w, hud) {
  const actor = w.avatar,
    game = w.combat
  const rig = await archive('rigs/combat/kit-' + actor.bank + '.rig')
  const clips = Object.fromEntries(Object.keys(rig.meta.clips).map((k) => [k, decodeMotion(rig, actor, k)]))
  const library = await glb('kit')
  const bar = mountSkills(hud, game)
  const hand = w.player.getObjectByName('J_Bip_R_Hand')
  const chest = w.player.getObjectByName('J_Bip_C_Chest')
  const socket = new T.Group()
  const frame = library.getObjectByName('Bow')
  const parts = ['Lower', 'Upper', 'Glow'].map((k) => frame.getObjectByName(k))
  const models = rules.ids.map((id) => library.getObjectByName(id))
  w.range.display(models[2])
  const colors = new Map()
  for (const model of models) {
    if (model.name !== 'sword') model.scale.multiplyScalar(rig.meta.fit)
    model.traverse((obj) => {
      const m = obj.material
      if (m && !m.transparent && !m.emissive?.getHex()) colors.set(m, m.color.clone())
    })
  }
  let last = '',
    model = null
  function mount() {
    const { equipped, arms } = game.store.current()
    const finish = arms[equipped].finish
    socket.visible =
      !w.transit?.active &&
      !w.ride &&
      !w.visits?.inside &&
      !w.rider?.mounted &&
      !w.gather.active &&
      !w.placing &&
      !w.swim
    const key = [equipped, finish, game.drawn, actor.pack].join('/')
    if (key === last) return
    last = key
    if (model) library.add(model)
    model = models[equipped]
    socket.add(model)
    model.traverse((o) => {
      const m = o.material,
        base = colors.get(m)
      if (!base) return
      m.color.copy(base)
      if (finish !== 'original') {
        const color = new T.Color(rules.finishes[finish][2])
        m.color
          .convertLinearToSRGB()
          .lerp(color.convertLinearToSRGB(), m.metalness > 0.5 ? 0.46 : 0.66)
          .convertSRGBToLinear()
      }
    })
    if (game.drawn) {
      hand.add(socket)
      socket.rotation.set(-Math.PI / 2, 0, 0)
      socket.position.set(0.073, -0.022, 0.003)
    } else {
      chest.add(socket)
      socket.rotation.set(0, 0, equipped === 0 ? Math.PI + 0.66 : -0.66)
      socket.position.set(0, -0.03, actor.pack ? 0.335 : 0.18)
      if (equipped === 2) socket.translateX(0.028)
      else socket.translateY(equipped === 0 ? -0.32 : -0.15)
    }
  }
  function bow(row) {
    frame.rotation.y = row[0]
    parts[2].visible = row[1]
    for (let i = 0; i < 3; i++) {
      const o = parts[i]
      o.matrixAutoUpdate = false
      for (let j = 0; j < 12; j++) o.matrix.elements[j + Math.floor(j / 3)] = row[2 + i * 12 + j]
      o.matrixWorldNeedsUpdate = true
    }
  }
  function pose(speed) {
    mount()
    if (!socket.visible) return
    const playing = game.clip,
      elapsed = playing ? w.elapsed - playing.start : 0
    const track = playing && clips[playing.name]
    const active = track && elapsed < track.duration
    if (model === models[2]) {
      const frames = clips.bow_release.prop
      bow(
        active && playing.name === 'bow_release'
          ? frames[Math.floor((elapsed * frames.length) / track.duration)]
          : frames.at(-1)
      )
    }
    if (active) actor.playTool(track, elapsed, speed > 0.1 && playing.name !== 'dodge' ? 'upper' : false)
    else if (game.drawn) actor.playTool(clips[model.name], w.elapsed % 1, true)
  }
  game.pose = pose
  effects(w, hud, clips)
  w.ticks.push((t) => {
    mount()
    bar.draw(t, Math.ceil(w.health))
  })
  w.clean.push(() => {
    socket.removeFromParent()
    if (model) library.add(model)
    dispose(library)
    bar.dispose()
  })
}
