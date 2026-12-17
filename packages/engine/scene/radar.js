// North-up chart. Use the same coordinates as movement, vehicles and triggers.
export function radar(w, canvas) {
  const ctx = canvas.getContext('2d')
  let next = 0
  const [x0, x1, z0, z1] = w.bounds
  const style = w.entry?.radar ?? {}
  const marks = w.markers || []
  w.ticks.push((t) => {
    if (t < next) return
    next = t + 0.09
    const p = w.player.position
    const span = w.vault ? 39 : w.chart ? Math.max(x1 - x0, z1 - z0) * 1.08 : (style.span ?? 60)
    const cx = w.vault ? 0 : w.chart || style.span ? (x0 + x1) * 0.5 : p.x,
      cz = w.vault ? 0 : w.chart || style.span ? (z0 + z1) * 0.5 : p.z
    const unit = canvas.width / span
    ctx.setTransform(unit, 0, 0, unit, canvas.width / 2 - cx * unit, canvas.height / 2 - cz * unit)
    const left = cx - span / 2,
      top = cz - span / 2
    ctx.fillStyle = '#0b1a30'
    ctx.fillRect(left, top, span, span)
    ctx.fillStyle = '#172f45'
    ctx.fillRect(x0, z0, x1 - x0, z1 - z0)
    if (w.visits?.inside) {
      ctx.fillStyle = '#775745'
      ctx.fillRect(-5, -7, 10, 14)
      ctx.fillStyle = '#d5b991'
      for (const x of [-5, 1.1]) ctx.fillRect(x, -1.5, 3.9, 0.3)
      dot(0, 6.7, '#9afadc', '出口')
      dot(2, 1.45, '#ffdc92', '住户')
    } else if (w.vault) {
      ctx.fillStyle = '#38435d'
      ctx.fillRect(-14.8, -14.8, 29.6, 29.6)
      dot(0, 12, '#9afadc', '出口')
    } else if (w.roadTiles) {
      ctx.fillStyle = '#274945'
      ctx.fillRect(left, top, span, span)
      ctx.strokeStyle = '#af9871'
      ctx.lineWidth = 3.6
      ctx.beginPath()
      for (const line of w.roadTiles.get(Math.floor(cx / 128) + ',' + Math.floor(cz / 128)) ?? []) {
        ctx.moveTo(line.x, line.z)
        ctx.lineTo(line.x + line.dx, line.z + line.dz)
      }
      ctx.stroke()
    }
    if (style.columns) {
      ctx.fillStyle = '#516683'
      for (const x of style.columns) ctx.fillRect(x - 5, style.top, 10, style.height)
      for (const z of style.rows) ctx.fillRect(x0, z - 4, x1 - x0, 8)
    }
    if (style.pool) {
      ctx.fillStyle = '#0d6275'
      ctx.fillRect(-10, -8, 20, 16)
    }
    ctx.fillStyle = '#415972'
    for (const [x, y, z, a, b, c] of w.vault ? [] : w.buildings || [])
      if (b > 1 && y > 0) ctx.fillRect(x - a / 2, z - c / 2, a, c)
    ctx.strokeStyle = '#98ccf01f'
    ctx.lineWidth = 1 / unit
    for (let i = 0; i < 10; i++) {
      const x = left + (i * span) / 10,
        z = top + (i * span) / 10
      ctx.beginPath()
      ctx.moveTo(x, top)
      ctx.lineTo(x, top + span)
      ctx.moveTo(left, z)
      ctx.lineTo(left + span, z)
      ctx.stroke()
    }
    function dot(x, z, color, label) {
      ctx.fillStyle = color
      ctx.beginPath()
      ctx.arc(x, z, 6 / unit, 0, Math.PI * 2)
      ctx.fill()
      if (label) {
        ctx.font = 'bold ' + (w.chart ? 12 : 21) / unit + 'px sans-serif'
        ctx.fillText(label, x + 8 / unit, z + 4 / unit)
      }
    }
    for (const { x, z, name, object, category, color } of w.vault ? [] : marks)
      if (object?.visible !== false && Math.abs(cx - x) < span / 2 && Math.abs(cz - z) < span / 2)
        dot(
          x,
          z,
          color ?? (category === '世界首领' ? '#ff6479' : category === '采集' ? '#80ffba' : '#ffcd62'),
          style.labels ? style.labels[category] : style.hideNames && !w.chart ? undefined : name
        )
    if (w.net && !w.vault)
      for (const peer of w.net.members.values()) {
        if (peer.id !== w.net.self && peer.ready && peer.mode !== 'private')
          dot(peer.target.x, peer.target.z, '#65dfff', peer.name)
      }
    if (!w.vault && w.party) for (const m of w.party.list()) dot(m.x, m.z, '#8dfff2', m.name)
    const mission = !w.vault && w.commissions?.target()
    const guide = !w.vault && (w.garage?.guide() || w.courier?.guide() || (mission && { target: mission }))
    if (guide) {
      if (guide.path) {
        ctx.strokeStyle = '#7afbe2'
        ctx.lineWidth = 4 / unit
        ctx.beginPath()
        for (const [x, z] of guide.path) ctx.lineTo(x, z)
        ctx.stroke()
      }
      const { x, z } = guide.target
      const dx = x - p.x,
        dz = z - p.z
      const scale = Math.min(1, (span * 0.44) / Math.max(1, Math.abs(dx), Math.abs(dz)))
      dot(p.x + dx * scale, p.z + dz * scale, '#ffb942')
    }
    if (w.rider && !w.vault) {
      const h = w.rider.horse.position,
        flag = w.rider.race.marker
      if (!w.rider.mounted) dot(h.x, h.z, '#8dffe8', '栗子')
      if (flag.visible) dot(flag.position.x, flag.position.z, '#ff9960', '旗')
    }
    for (const f of w.enemies) if (f.obj.visible) dot(f.obj.position.x, f.obj.position.z, '#ff526e')
    for (const v of w.vehicles)
      dot(v.position.x, v.position.z, '#6affbe', w.chart && style.vehicle ? style.vehicle : 'F')
    ctx.translate(p.x, p.z)
    ctx.rotate(-w.yaw)
    ctx.scale(1 / unit, 1 / unit)
    ctx.fillStyle = '#fff'
    ctx.beginPath()
    ctx.moveTo(0, -16)
    ctx.lineTo(11, 12)
    ctx.lineTo(0, 7)
    ctx.lineTo(-11, 12)
    ctx.closePath()
    ctx.fill()
  })
}
