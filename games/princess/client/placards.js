import { Vector3 } from 'three/webgpu'
import { steward, wharf } from '../shared/courier/orders.mjs'
import { stops } from './transit/routes.js'
import { street } from './quests/visits.js'
import { base } from './quests/interior.js'
import { site } from './bells/stand.js'

export function placards(w, hud) {
  const veil = document.createElement('div')
  veil.style.cssText = 'position:absolute;inset:0;background:black;pointer-events:none;z-index:20;opacity:0'
  hud.append(veil)
  w.clean.push(() => veil.remove())
  const rows = [
    ...stops.map((s) => [[s.x, s.z], 2.45, 55, s.name, s.height]),
    ...street.map((s) => [[s.x, s.z], 2.16, 12, s.name, s.height]),
    [[2, 1.45], 2.12, 11, '', base],
    [[-36, 6], 3.6, 22, '跑车收藏馆'],
    [[-42, -63], 4.1, 45, '湖岸环道 · 起终点'],
    [steward, 2.15, 18, '安德 · 庄园管家'],
    [wharf, 1.7, 15, '码头收货处'],
    [site, 3.9, 17, '钟声接力'],
  ].map(([[x, z], height, radius, title, floor]) => {
    const node = document.createElement('span')
    node.className = 'estate-placard'
    node.textContent = title
    hud.append(node)
    const anchor = new Vector3(x, (floor ?? w.elevation(x, z)) + height, z)
    const sight = anchor.clone()
    sight.y -= 0.55
    return { node, anchor, sight, radius, indoor: floor === base }
  })
  const v = new Vector3()
  w.cameraUpdates.push((camera) => {
    if (w.visits.crossing || veil.style.opacity !== '0') veil.style.opacity = String(w.visits.fade)
    for (const { node, anchor, sight, radius, indoor } of rows) {
      if (indoor && node.textContent !== w.visits.speaker) node.textContent = w.visits.speaker
      const near = (indoor ? w.visits.inside : !w.vault) && w.near(anchor.x, anchor.z, radius)
      if (near) v.copy(anchor).project(camera)
      node.hidden =
        !near ||
        Math.abs(v.x) > 0.89 ||
        Math.abs(v.y) > 0.9 ||
        Math.abs(v.z) > 1 ||
        !w.physics.clear(camera.position, sight)
      if (!node.hidden) {
        node.style.left = 50 + v.x * 50 + '%'
        node.style.top = 50 - v.y * 50 + '%'
      }
    }
  })
  w.clean.push(() => rows.forEach(({ node }) => node.remove()))
}
