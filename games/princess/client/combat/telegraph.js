import * as T from 'three/webgpu'

// Build only once per cast. Cache the sampled surface while the bright front
// moves along the lane (tiger) or from the inside to the outside (discs).
export function footprint(w, attack) {
  const vertices = [],
    triangles = [],
    phases = [],
    rim = []
  const { origin, heading, length, zones } = attack
  function grid(rows, cols, point) {
    const start = phases.length
    for (let i = 0; i <= rows; i++)
      for (let j = 0; j <= cols; j++) {
        const [x, z, edge] = point(i / rows, j / cols)
        const y = w.vault ? w.floor : w.physics.ground(x, w.elevation(x, z) + 0.25, z, origin.y)
        vertices.push(x - origin.x, y - origin.y + 0.075, z - origin.z)
        phases.push(i / rows)
        rim.push(edge)
        if (!i || !j) continue
        const b = start + i * (cols + 1) + j,
          a = b - cols - 2
        triangles.push(a, a + 1, b, b, b - 1, a)
      }
  }
  if (heading) {
    grid(30, 12, (t, u) => {
      const side = 2.1 * (u * 2 - 1)
      const cap = Math.sqrt(Math.max(0, 2.1 ** 2 - side ** 2))
      const back = Math.min(0.9, cap)
      const forward = (length + cap + back) * t - back
      return [
        origin.x + heading.x * forward + heading.z * side,
        origin.z + heading.z * forward - heading.x * side,
        u === 0 || u === 1 || t === 1 || t === 0 || Math.abs(side) < 0.01,
      ]
    })
  } else
    for (const { x, z, radius, inner } of zones) {
      grid(Math.max(9, Math.ceil((radius - inner) * 2)), Math.max(32, Math.ceil(radius * 9)), (t, u) => {
        const a = u * 2 * Math.PI,
          r = inner + (radius - inner) * t
        return [x + r * Math.cos(a), z + r * Math.sin(a), t === 1 || (t === 0 && inner > 0)]
      })
    }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
  geo.setIndex(triangles)
  const colors = new T.BufferAttribute(new Float32Array(phases.length * 4), 4).setUsage(T.DynamicDrawUsage)
  geo.setAttribute('color', colors)
  const ink = new T.Color('#' + attack.color)
  const mesh = new T.Mesh(
    geo,
    new T.MeshBasicMaterial({
      vertexColors: true,
      transparent: true,
      depthWrite: false,
      side: T.DoubleSide,
    })
  )
  mesh.material.forceSinglePass = true
  mesh.position.copy(origin)
  mesh.renderOrder = 12
  w.scene.add(mesh)
  function update(t) {
    const progress = Math.min(1, 1 - (attack.at - t) / attack.duration)
    for (let i = 0; i < phases.length; i++) {
      const diff = progress - phases[i]
      const light = rim[i] ? 0.5 : Math.max(0, 0.6 - 6 * Math.abs(diff))
      const opacity = rim[i] ? 0.98 : (diff >= 0 ? 0.37 : 0.19) + light * 0.65 + (attack.angry ? 0.1 : 0)
      colors.setXYZW(
        i,
        ink.r + (1 - ink.r) * light,
        ink.g + (1 - ink.g) * light,
        ink.b + (1 - ink.b) * light,
        opacity
      )
    }
    colors.needsUpdate = true
  }
  return {
    mesh,
    update,
    dispose() {
      mesh.removeFromParent()
      mesh.material.dispose()
      geo.dispose()
    },
  }
}

export function telegraphs(w, burst) {
  const active = new Map()
  function clear() {
    for (const cue of active.values()) cue.dispose()
    active.clear()
  }
  function sync(t) {
    for (const [a, cue] of active) {
      const f = cue.actor
      if (f.warning === a && f.health > 0 && f.obj.visible) continue
      if (t >= a.at && f.health > 0 && f.obj.visible && !f.shielded && f.alert && a.zones) {
        for (const area of a.zones) {
          const { x, z, radius } = area
          const y = w.vault ? w.floor : w.elevation(x, z)
          burst(new T.Vector3(x, y, z), parseInt(a.color, 16), radius, 0)
        }
      }
      cue.dispose()
      active.delete(a)
    }
    for (const f of w.enemies) {
      const a = f.warning
      if (!a || f.health <= 0) continue
      if (!active.has(a)) active.set(a, { actor: f, ...footprint(w, a) })
      active.get(a).update(t)
    }
  }
  return { clear, sync }
}
