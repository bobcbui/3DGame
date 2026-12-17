import { bindPointer } from '@niumaverse/engine/input/pointer.js'
import { createRenderer } from '@niumaverse/engine/renderer/create.js'
import * as T from 'three/webgpu'
import { fittingRoom } from '@niumaverse/character/fitting.js'
import { avatar } from '@niumaverse/character/avatar.js'
import { loadGame } from './GameManager.js'
import { restore } from '../features/profile/progress.js'
import { loadStudio } from '@niumaverse/character/record.js'
import { compute } from '@niumaverse/engine/compute/index.js'
import { catalog } from '@niumaverse/games/registry.ts'
import { mountOverlay } from '../lobby/Overlay.tsx'
import { mount } from '../lobby/Lobby.tsx'
const $ = (id) => document.getElementById(id)
const canvas = $('game'),
  camera = new T.PerspectiveCamera(56, 1, 0.045, 650)
const lobby = new T.Scene()
const stage = fittingRoom(lobby)
const profile = {
  xp: 0,
  quality: 1,
}
try {
  Object.assign(profile, JSON.parse(localStorage.getItem('player.v1')))
} catch {}
let renderer,
  spatial,
  actor,
  world,
  selected = catalog[0],
  busy = false,
  paused = false
function save() {
  localStorage.setItem('player.v1', JSON.stringify(profile))
}
function modal(title, body, actions = []) {
  const card = $('modal').querySelector('article')
  card.replaceChildren()
  const h = document.createElement('h2'),
    p = document.createElement('p')
  h.textContent = title
  p.textContent = body
  card.append(h, p)
  actions.forEach(([text, fn], i) => {
    const btn = document.createElement('button')
    btn.textContent = text
    btn.onclick = fn
    if (!i) btn.className = 'primary'
    card.append(btn)
  })
  $('modal').hidden = false
}
function fail(error) {
  console.error(error)
  paused = true
  busy = false
  modal('加载遇到问题', error.message || String(error), [['返回大厅', () => location.reload()]])
}
function resize() {
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5) * profile.quality)
  renderer.setSize(innerWidth, innerHeight, false)
  camera.aspect = innerWidth / innerHeight
  camera.updateProjectionMatrix()
}
let db,
  revision = 0,
  refresh = () => {},
  pending = false
async function model(c) {
  const ticket = ++revision
  pending = true
  document.body.dataset.actor = 'loading'
  const next = await avatar(db, c, spatial)
  if (ticket !== revision) {
    next.dispose()
    return
  }
  stage.bind(next)
  actor?.dispose()
  actor = next
  lobby.add(actor.group)
  pending = false
  document.body.dataset.actor = c.gender
}
async function enter() {
  if (busy || pending) return
  stage.reset()
  busy = true
  pointer.reset()
  modal(selected.name, '正在装配场景与碰撞网格…')
  const id = selected.id
  let next
  try {
    next = await loadGame({
      selected,
      actor,
      spatial,
      db,
      profile,
      save,
      openPanel,
      notify(name) {
        $('unlock').textContent = '新装扮已入库　·　' + name
      },
    })
    world = next
    world.update(0, camera)
    $('zone').textContent = selected.name
    document.querySelector('.controls').textContent =
      selected.instructions ??
      'WASD / 方向键　移动　Shift　加速　空格　跳跃　M　地图　' +
        (selected.controls ?? 'T　回到起点　Esc　暂停')
    $('rain').hidden = !world.rain
    $('reticle').hidden = !!world.fire || (!world.enemies.length && !selected.reticle)
    $('hint').hidden = !!world.controls
    $('hud').hidden = false
    $('lobby').hidden = true
    busy = paused = false
    $('modal').hidden = true
    document.body.dataset.scene = id
  } catch (e) {
    next?.destroy()
    fail(e)
  }
}

const overlay = mountOverlay()
let activePanel
function suspendGame() {
  world.pauseMatch?.()
  paused = true
  pointer.clearInput()
  document.exitPointerLock()
}
function openPanel(content) {
  if (!world || paused) return
  activePanel = content.room ? 'room' : content.atlas ? 'atlas' : world.controls?.panelKey(content) || true
  suspendGame()
  overlay(content, closePanel)
}
function closePanel() {
  overlay(null)
  paused = false
  activePanel = false
}
function exit() {
  document.exitPointerLock()
  pointer.reset()
  world.destroy()
  refresh(world.savedAppearance)
  world = null
  lobby.add(actor.group)
  actor.group.position.set(0, 0, 0)
  actor.group.rotation.y = Math.PI
  actor.pose(1, 0)
  $('hud').hidden = $('modal').hidden = true
  $('lobby').hidden = false
  paused = false
  document.body.dataset.scene = 'lobby'
}
function pause() {
  if (!world || busy) return
  if (activePanel) {
    closePanel()
    return
  }
  const end = world.complete || world.health <= 0
  if (paused && !end) {
    paused = false
    $('modal').hidden = true
    return
  }
  suspendGame()
  const buttons = [
    [
      '重新开始',
      () => {
        exit()
        enter()
      },
    ],
    ['返回大厅', exit],
  ]
  if (!end && world.controls)
    buttons.unshift([
      '操作设置',
      () => {
        pause()
        world.controls.options()
      },
    ])
  if (!end && world.net)
    buttons.unshift([
      '局域网同游',
      () => {
        pause()
        openPanel({ room: world.net })
      },
    ])
  if (!end) buttons.unshift(['继续', pause])
  modal(world.complete || (end ? '挑战结束' : '已暂停'), selected.description, buttons)
}
$('pause').onclick = pause
addEventListener('keydown', (e) => {
  if (!world || busy) return
  const controls = world.controls
  let code = e.code
  if (controls) {
    if (e.target.closest?.('input,textarea,select,[contenteditable]') && code !== 'Escape') return
    code = controls.resolve(code)
    if (!code) return
    if (code === 'KeyH' && e.shiftKey) code = 'KeyL'
    if (code === 'NumpadSubtract') code = 'Minus'
    if (!paused && code.startsWith('Alt')) {
      e.preventDefault()
      controls.setAlt(true)
      return
    }
    if (controls.alt) return
    if (!paused || code === 'F11') e.preventDefault()
    if (e.repeat) return
    if (activePanel) {
      if (
        activePanel === code ||
        ['KeyF', 'Enter'].includes(code) ||
        (activePanel === 'atlas' && code === 'KeyM')
      ) {
        e.preventDefault()
        return closePanel()
      }
      if (activePanel === 'atlas' && code === 'KeyG') document.querySelector('#atlas .share-point')?.click()
    }
    if (!paused && code === 'Escape' && controls.key(code)) return
    if (code === 'KeyP' || code === 'KeyY') code = 'KeyN'
  }
  if (world.net && code === 'KeyN' && !e.repeat && e.target.tagName !== 'INPUT') {
    if (activePanel === 'room') return closePanel()
    if (!paused) return openPanel({ room: world.net })
  }
  if (activePanel === 'atlas' && code === 'KeyM' && !e.repeat && e.target.tagName !== 'INPUT')
    return closePanel()
  if (!paused && world.entry.freeRoam) {
    if (e.code === 'Tab') {
      e.preventDefault()
      world.releasing = !!document.pointerLockElement
      document.exitPointerLock()
      return
    }
    if (e.code === 'F10' || e.code === 'Escape') {
      exit()
      return
    }
    if (e.code === 'KeyH' && !e.repeat) {
      $('hud').hidden = !$('hud').hidden
      return
    }
    if (e.code === 'KeyG' && !e.repeat) {
      $('rain').hidden = !$('rain').hidden
      return
    }
  }
  if (e.code === 'Escape' && !e.repeat) {
    if (!paused && world.photos?.active) world.press('Escape')
    else if (!paused && world.combat?.preview) world.combat.cancel()
    else if (!paused && world.placing) world.press('Escape')
    else pause()
    return
  }
  if (paused) return
  if (e.code === 'Tab') e.preventDefault()
  if (!e.repeat) {
    world.menuKey =
      controls && ['KeyL', 'KeyH', 'KeyO', 'KeyK', 'KeyJ', 'Digit9', 'F9'].includes(code) ? code : null
    try {
      world.press(code)
    } finally {
      world.menuKey = null
    }
  }
  if (!paused) world.keys.add(code)
})
const pointer = bindPointer(canvas, () => ({ world, paused, busy }), stage, $('hint'), pause)
let last = 0
function frame(now) {
  const dt = Math.min(0.066, (now - last) / 1000)
  last = now
  if (paused) {
    world?.net?.idle(dt)
    world?.inspect?.(dt, renderer)
    return
  }
  if (busy || !actor) return
  if (!world) {
    const w = Math.round(innerWidth * 0.38),
      h = innerHeight - (innerHeight <= 700 ? 50 : 68)
    renderer.setViewport(0, innerHeight - h, w, h)
    stage.update(dt, camera, w, h)
    renderer.render(lobby, camera)
    stage.present(canvas, w, h)
    return
  }
  renderer.setViewport(0, 0, innerWidth, innerHeight)
  camera.aspect = innerWidth / innerHeight
  camera.fov = world.photos?.active ? 43 : 56
  camera.updateProjectionMatrix()
  world.update(dt, camera)
  $('unlock').hidden = !(world.elapsed < world.noticeUntil)
  if (world.elapsed > 4) $('hint').hidden = true
  $('info').textContent = world.net?.message || world.prompt?.() || ''
  const healthBar = $('health-bar')
  if (healthBar.value !== world.health || !$('health-summary').textContent) {
    healthBar.value = world.health
    $('health-summary').textContent = '生命 ' + Math.ceil(world.health) + '　 /　'
  }
  if ($('experience').textContent !== String(profile.xp)) $('experience').textContent = profile.xp
  const pos = world.player.position
  $('coords').textContent = [pos.x, pos.y, pos.z].map((v) => v.toFixed(1)).join('  /  ')
  renderer.render(world.scene, camera)
  world.photos?.present(canvas)
  if (world.complete || world.health <= 0) pause()
}
async function boot() {
  renderer = await createRenderer(
    canvas,
    new URLSearchParams(location.search).has('webgl') || profile.backend === 'webgl'
  )
  resize()
  addEventListener('resize', resize)
  const gpu = renderer.backend.isWebGPUBackend ? 'WebGPU' : 'WebGL 2'
  const [grid, studio] = await Promise.all([compute(), loadStudio()])
  spatial = grid
  db = studio.db
  await restore(profile, db, studio.state)
  save()
  await model(studio.state.appearances[studio.state.gender])
  refresh = mount({
    db,
    initial: studio.state,
    profile,
    gpu,
    model,
    save: () => {
      resize()
      save()
    },
    stage,
    enter: (entry) => {
      selected = entry
      enter()
    },
  })
  renderer.setClearColor(0, 0)
  document.body.dataset.scene = 'lobby'
  $('modal').hidden = true
  await renderer.setAnimationLoop(frame)
}
window.addEventListener('error', (e) => fail(e.error || e.message))
window.addEventListener('unhandledrejection', (e) => fail(e.reason))
boot().catch(fail)
