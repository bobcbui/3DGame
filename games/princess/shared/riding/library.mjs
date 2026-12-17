// A saved revision is self-contained. Keep the player's own time, leaving
// network identifiers and other players' names and scores in the old save.
function point(p) {
  return (
    Array.isArray(p) &&
    p.length === 2 &&
    p.every(Number.isFinite) &&
    p[0] >= -38303 &&
    p[0] <= 19297 &&
    p[1] >= -21031 &&
    p[1] <= 17369
  )
}
export function readRoute(row, revision) {
  if (
    !row ||
    row.revision !== revision ||
    ![0, 1, 2].includes(row.mode) ||
    typeof row.name !== 'string' ||
    !row.name.trim() ||
    !Array.isArray(row.gates) ||
    row.gates.length < 2 ||
    row.gates.length > 512 ||
    !row.gates.every(point)
  )
    return
  const jumps = row.jumps ?? []
  if (
    !Array.isArray(jumps) ||
    jumps.length > row.gates.length ||
    !jumps.every((i) => Number.isInteger(i) && i > 0 && i < row.gates.length)
  )
    return
  return {
    name: row.name.trim().slice(0, 64),
    revision,
    mode: row.mode,
    gates: row.gates.map((p) => [...p]),
    jumps: [...new Set(jumps)],
  }
}
export function oldRoutes(settings, player) {
  const book = settings.courses
  const routes = []
  for (const [id, series] of Object.entries(book?.routes ?? {})) {
    if (!id || !Array.isArray(series)) continue
    for (const [i, row] of series.entries()) {
      // Version 1 of the built-in course is supplied by the current atlas.
      if (id === 'stable_ford' && i === 0) continue
      const route = readRoute(row, i + 1)
      if (!route) continue
      const scores = book.records?.[id + '/' + route.revision + '/' + route.mode]
      const ms = typeof player === 'string' ? scores?.[player]?.ms : undefined
      if (Number.isSafeInteger(ms) && ms > 0 && ms <= 86400000) route.best = ms
      routes.push(route)
    }
  }
  const draft = settings.course_draft
  if (draft?.sealed === true && typeof draft.id === 'string' && draft.id) {
    const history = book?.routes?.[draft.id] ?? []
    const route = Array.isArray(history) && readRoute(draft, history.length + 1)
    if (route) routes.unshift({ ...route, trial: true })
  }
  if (routes.length) return routes
}
