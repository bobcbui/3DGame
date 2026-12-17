import * as T from 'three/webgpu'
import { castleY, inHall } from '../../shared/home/catalog.mjs'
import { titles, regions, themes, print, imageUrl } from '../../shared/wildlife/album.mjs'

const study = {
  x: -117.6,
  z: 199.76,
  offset: -1.86,
  offsetX: 0.74,
  yaw: Math.PI,
  pitch: -0.13,
  focusY: 1.78,
  name: '书房相框',
  category: '摄影',
  note: '靠近相框按 F 查看手记',
}
const sites = { drink: [23, -609, 1.85, 5.36], bask: [-265, -1566, -7, 5], greet: [-360, -1573, 0, 10] }
const area = (k) => (k === 'drink' ? 0 : 1)
const chest = new T.Vector3(),
  ray = new T.Ray(),
  body = new T.Vector3()
function obscured(camera, animals, target, distance) {
  ray.origin.copy(camera.position)
  ray.direction.subVectors(chest, camera.position).normalize()
  for (const other of animals) {
    if (other === target || other.health <= 0 || !other.obj.visible) continue
    const size = other.size ?? 1
    body.copy(other.obj.position).y += size * 0.55
    if (
      body.distanceToSquared(camera.position) < distance * distance &&
      ray.distanceSqToPoint(body) < (size * 0.43) ** 2
    )
      return true
  }
  return false
}

// Use the bounds of the saved 16:9 print, even on portrait or ultrawide displays.
export function subject(camera, animals, physics) {
  camera.updateMatrixWorld()
  const ux = 0.5 * Math.max(1, (camera.aspect * 9) / 16)
  const uy = 0.5 * Math.max(1, 16 / 9 / camera.aspect)
  let best = '',
    distance = Infinity,
    wolf
  for (const animal of animals) {
    const key = animal.observation
    if (!key || animal.health <= 0 || !animal.obj.visible) continue
    const p = animal.obj.position
    chest.copy(p).y += 0.55
    const d = camera.position.distanceTo(chest)
    if (d < 4.6 || d > 43) continue
    if (obscured(camera, animals, animal, d)) continue
    chest.project(camera)
    if (chest.z < -1 || chest.z > 1) continue
    let x = chest.x * ux,
      y = -chest.y * uy
    if (x < -0.36 || x >= 0.36 || y < -0.36 || y >= 0.34 || !physics.clear(camera.position, p)) continue
    if (key === 'greet') {
      if (!wolf) {
        wolf = { x, y }
        continue
      }
      x = (x + wolf.x) * 0.5
      y = (y + wolf.y) * 0.5
    }
    const r = x * x + y * y
    if (r < distance) {
      best = key
      distance = r
    }
  }
  return best
}

function gallery(w, source, book) {
  const frame = source.clone()
  frame.position.set(study.x, castleY + 1.78, study.z)
  frame.rotation.y = Math.PI
  const ink = new T.MeshBasicMaterial({ toneMapped: false })
  const paper = new T.Mesh(new T.PlaneGeometry(1.28, 0.72), ink)
  paper.position.z = 0.062
  paper.visible = false
  frame.add(paper)
  w.scene.add(frame)
  let token = 0,
    closed = false
  w.clean.push(() => {
    token++
    closed = true
  })
  async function show(row) {
    if (closed) return
    const ticket = ++token
    if (!row) {
      ink.map?.dispose()
      ink.map = null
      ink.needsUpdate = true
      paper.visible = false
      return
    }
    try {
      const texture = await new T.TextureLoader().loadAsync(imageUrl(row))
      if (ticket !== token) {
        texture.dispose()
        return
      }
      texture.colorSpace = T.SRGBColorSpace
      ink.map?.dispose()
      ink.map = texture
      ink.needsUpdate = true
      paper.visible = true
    } catch {
      if (ticket === token) book.message('照片无法显示，请重新拍摄')
    }
  }
  show(w.progress.photos?.frame)
  return show
}

export function photography(w, book, map, herd, source, encode = print) {
  const show = gallery(w, source, book)
  const p = w.player.position
  const destinations = themes.map((key) => {
    const [x, z, dx, dz] = sites[key]
    const height = w.elevation(x + dx, z + dz) + (w.avatar.eyeY ?? 1.48) - w.elevation(x, z) - 0.55
    return {
      x,
      z,
      offsetX: dx,
      offset: dz,
      yaw: Math.atan2(dx, dz),
      pitch: Math.atan2(height, Math.hypot(dx, dz)),
      name: titles[key],
      category: '摄影',
      note: '抵达后按 F4 举起相机，等待动物做出动作',
    }
  })
  let selected = 'drink',
    saved,
    pending = '',
    current = '',
    feedback = '',
    until = 0
  const active = () => !!saved
  const nearFrame = () => Math.abs(p.y - castleY) < 1.45 && w.near(study.x, study.z, 2.15)
  function announce(text) {
    feedback = text
    until = w.elapsed + 2
    book.message(text)
  }
  function commit(next) {
    const before = w.progress.photos
    w.progress.photos = next
    try {
      w.save()
      return true
    } catch {
      if (before) w.progress.photos = before
      else delete w.progress.photos
      announce('保存失败，请检查存储空间')
      return false
    }
  }
  function hang(key) {
    if (w.exhibits?.visiting) return false
    const data = w.progress.photos,
      row = data?.album[key]
    if (!row || !commit({ ...data, frame: row })) return false
    show(row)
    w.exhibits?.publish()
    announce('照片已挂进书房')
    return true
  }
  function stop() {
    if (!saved) return
    w.first = saved.first
    saved = null
    current = pending = feedback = ''
    w.keys.delete('Mouse')
  }
  function start() {
    if (active()) return
    if (
      w.rider.mounted ||
      w.vault ||
      w.placing ||
      w.gather.active ||
      w.swim ||
      w.angling.active ||
      inHall(p.x, p.z, true)
    ) {
      book.message('请在户外步行时使用相机')
      return
    }
    saved = { first: w.first }
    w.combat.reset()
    w.keys.delete('Mouse')
    w.first = true
    for (const key of themes) {
      const [x, z] = sites[key]
      if (w.near(x, z, 43)) {
        selected = key
        herd.observe(area(key))
        break
      }
    }
  }
  function panel(key = selected, viewFrame = false) {
    stop()
    selected = key
    const { album = {}, frame } = w.progress.photos ?? {}
    const visitor = w.exhibits?.visiting
    w.panel({
      title: '野生动物摄影手记',
      photos: {
        album,
        frame: visitor ? w.exhibits.photo : frame,
        watch: visitor ? w.exhibits.subscribe : undefined,
        viewFrame: visitor && viewFrame,
        selected,
        hang,
        start,
        select: (key) => (selected = key),
        study: () => map.jump(study),
        mark: (key) => map.open(destinations[themes.indexOf(key)]),
        revisit: ([x, z]) => map.open({ x, z, name: '拍摄位置', category: '摄影' }),
      },
    })
  }
  function action(k) {
    if (active()) {
      if (k === 'KeyL') {
        panel()
        return true
      }
      if (k === 'F4' || k === 'KeyF' || k === 'Escape') {
        stop()
        return true
      }
      if (['End', 'Home', 'KeyM'].includes(k)) {
        stop()
        return false
      }
      return k !== 'Space'
    }
    if (w.vault || w.placing || w.gather.active || w.angling.active || w.rider.mounted) return false
    if (k === 'F4') {
      start()
      return true
    }
    if (k === 'KeyF' && nearFrame()) {
      panel(w.progress.photos?.frame?.subject, true)
      return true
    }
    return false
  }
  w.cameraUpdates.push((camera) => {
    if (!active()) return
    if (w.health <= 0 || w.vault || w.swim || w.rider.mounted || inHall(p.x, p.z, true)) return stop()
    current = subject(camera, w.enemies, w.physics)
  })
  function shutter() {
    if (!active() || pending) return
    if (!current) return announce('请把正在饮水、晒背或相遇的动物放入框内')
    pending = current
  }
  function present(canvas) {
    if (!pending) return
    const key = pending
    pending = ''
    if (!active() || current !== key) return announce('动物离开了画面，请重新取景')
    let jpeg
    try {
      jpeg = encode(canvas)
    } catch {
      return announce('快门未取得画面，请重试')
    }
    const row = {
      subject: key,
      region: regions[key],
      jpeg,
      at: [p.x, p.z],
      time: Date.now(),
      photographer: w.avatar.playerName,
    }
    const data = w.progress.photos
    if (commit({ ...data, album: { ...data?.album, [key]: row } })) {
      selected = key
      announce('已收录「' + titles[key] + '」　L 摄影手记')
    }
  }
  function prompt() {
    if (!active()) return nearFrame() ? 'F 查看书房照片' : ''
    if (feedback && w.elapsed < until) return feedback
    return current ? titles[current] + '　·　左键拍摄' : '等待动物行为　·　L 查看摄影手记'
  }
  return {
    panel,
    action,
    stop,
    prompt,
    shutter,
    show,
    present,
    marks: [...destinations, study],
    get active() {
      return active()
    },
    get current() {
      return current
    },
  }
}
