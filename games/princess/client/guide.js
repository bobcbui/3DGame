import * as T from 'three/webgpu'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { motions } from './motion.js'
import { region } from './loot.js'
import { trials } from './runs.js'

// A separate scene uses the active WebGPU/WebGL renderer while gameplay
// is paused. Mesh data is shared, animation state and bones are private.
function preview(w, hunt, herd, kind, element, ready) {
  let canceled = false,
    rig,
    object,
    angle = -0.66,
    action = 0
  const scene = new T.Scene()
  const camera = new T.PerspectiveCamera(32, 1, 0.01, 200)
  const sun = new T.DirectionalLight(0xffedca, 2.25)
  sun.position.set(3, 4, 5)
  scene.add(sun, new T.HemisphereLight(0xe5f7ff, 0xffe5c4, 2))
  const mount = new T.Group()
  scene.add(mount)
  herd
    .model(hunt.species[kind][1])
    .then((source) => {
      if (canceled) return
      object = clone(source)
      object.animations = hunt.clips(kind) ?? object.animations
      rig = motions(object)
      rig?.step(0.2, false, false, false)
      const bounds = new T.Box3().setFromObject(object)
      const center = bounds.getCenter(new T.Vector3())
      const size = bounds.getSize(new T.Vector3())
      const anchor = new T.Group()
      anchor.position.copy(center).negate()
      anchor.add(object)
      mount.add(anchor)
      mount.scale.setScalar(1 / Math.max(size.x, size.y, size.z, 0.001))
      ready('')
    })
    .catch(() => {
      if (!canceled) ready('预览加载失败')
    })
  function draw(dt, renderer) {
    const r = element.getBoundingClientRect()
    if (!r.width || !r.height) return
    camera.aspect = r.width / r.height
    camera.position.set(0, 0.22, 2.4 * Math.max(1, 1 / camera.aspect))
    camera.lookAt(0, 0, 0)
    camera.updateProjectionMatrix()
    rig?.step(dt, action === 1, action === 2, false)
    mount.rotation.y = angle
    renderer.setViewport(r.x, r.y, r.width, r.height)
    renderer.render(scene, camera)
  }
  w.inspect = draw
  return {
    turn(delta) {
      angle += 0.012 * delta
    },
    play(i) {
      action = i
    },
    stop() {
      canceled = true
      if (w.inspect === draw) w.inspect = null
      rig?.dispose()
      object?.traverse((o) => o.skeleton?.dispose())
    },
  }
}
export function guide(w, hunt, herd, map, court) {
  const pages = [[], [], [], [], []]
  const sightings = new Set()
  function add(kind, area, caption, open) {
    const [name, , , , , tier] = hunt.species[kind]
    pages[area].push({ kind, name, tier, caption, move: hunt.moves[kind], open })
  }
  function site(kind, x, z, level) {
    if (sightings.has(kind)) return
    sightings.add(kind)
    const name = hunt.species[kind][0]
    const caption = kind === 6 ? '营地按 6 追踪' : 'Lv.' + level
    add(kind, region(z), caption, () =>
      map.open({ x, z, name, category: '猎场', offset: kind === 6 ? 2 : 13, note: caption })
    )
  }
  for (const [, x, z, kind, level] of hunt.beasts) site(kind, x, z, level)
  site(6, ...w.atlas.camps[3])
  for (const entries of pages) entries.sort((a, b) => b.tier - a.tier || a.kind - b.kind)
  for (const [name, , waves] of trials) add(waves.at(-1)[0], 4, name, court.open)
  w.panel({
    title: '猎场图鉴',
    guide: {
      pages,
      start: region(w.player.position.z),
      counts: w.progress.beasts,
      preview: (kind, element, ready) => preview(w, hunt, herd, kind, element, ready),
    },
  })
}
