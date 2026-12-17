const daySeconds = 960
const hourMs = (daySeconds * 1000) / 24
const wrap = (h: number) => ((h % 24) + 24) % 24
type Save = { clockEpoch?: number }

// Wall time accounts for time spent offline. Use a monotonic clock once loaded,
// keeping the local timeline intact even during a visit to another estate.
export function estateClock(
  state: Save,
  save: () => void,
  wall = Date.now() / 1000,
  now = () => performance.now()
) {
  if (!Number.isFinite(state.clockEpoch) || !(state.clockEpoch! > 0)) {
    state.clockEpoch = wall
    save()
  }
  const start = now()
  const local = 16 + (((wall - state.clockEpoch!) % daySeconds) * 24) / daySeconds
  let guest: { at: number; hour: number } | undefined
  return {
    hours: () => wrap((guest?.hour ?? local) + (now() - (guest?.at ?? start)) / hourMs),
    follow(hour: unknown) {
      if (typeof hour === 'number' && hour >= 0 && hour < 24) guest = { at: now(), hour }
    },
    home() {
      guest = undefined
    },
  }
}

export function caption(hours: number) {
  const minute = Math.floor(hours * 60) % 1440
  const period =
    minute < 310 || minute >= 1160 ? '夜晚' : minute < 420 ? '清晨' : minute < 1020 ? '白天' : '黄昏'
  const pad = (v: number) => String(v).padStart(2, '0')
  return period + '　' + pad(Math.floor(minute / 60)) + ':' + pad(minute % 60)
}

export function timeSync(
  clock: ReturnType<typeof estateClock>,
  room: {
    hosting: boolean
    broadcast: (row: { hour: number }) => void
  },
  now = () => performance.now()
) {
  let due = now() + 30000
  function send() {
    if (room.hosting) room.broadcast({ hour: clock.hours() })
  }
  return {
    joined: send,
    sync() {
      if (!room.hosting || now() < due) return
      due = now() + 30000
      send()
    },
    apply(hour: unknown) {
      if (!room.hosting) clock.follow(hour)
    },
    dispose: clock.home,
  }
}
