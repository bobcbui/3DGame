// The time limit applies to each individual plate. The two roles exchange
// places on the second round, which also reverses the direction of the melody.
export const notes = ['金', '青', '紫']
export function trial(clock = () => performance.now()) {
  let state, deadline
  function enter(phase, seconds = 0) {
    state.phase = phase
    deadline = clock() + seconds * 1000
  }
  function expire() {
    if (!state || state.phase === 'done' || clock() <= deadline) return false
    if (state.phase === 'shoot') enter('failed', 120)
    else state = null
    return true
  }
  function active() {
    return !!state && state.phase !== 'done'
  }
  function command(actor, kind, note) {
    if (expire()) return false
    if (kind === 'start' || kind === 'invite') {
      if (active()) return false
      state = { team: [actor], round: 0, step: 0, best: 0, streak: 0, sequence: [] }
      enter(kind === 'start' ? 'bell' : 'invite', 60)
      return true
    }
    if (!state) return false
    if (kind === 'join' && state.phase === 'invite' && actor !== state.team[0]) {
      state.team.push(actor)
      enter('bell', 60)
      return true
    }
    if (!state.team.includes(actor)) return false
    if (kind === 'leave') {
      state = null
      return true
    }
    if (kind === 'retry' && state.phase === 'failed') {
      state.streak = 0
      enter('shoot', 18)
      return true
    }
    if (!Number.isInteger(note) || note < 0 || note >= 3) return false
    if (
      kind === 'ring' &&
      state.phase === 'bell' &&
      actor === state.team[state.round % state.team.length]
    ) {
      const stride = state.round === 0 ? 1 : 2
      state.sequence = [0, 1, 2].map((i) => (note + i * stride) % 3)
      enter('shoot', 18)
      return true
    }
    if (
      kind !== 'hit' ||
      state.phase !== 'shoot' ||
      actor !== state.team[(state.round + 1) % state.team.length]
    )
      return false
    if (note !== state.sequence[state.step]) {
      enter('failed', 120)
      return true
    }
    state.best = Math.max(state.best, ++state.streak)
    if (++state.step === 3) {
      state.step = 0
      if (++state.round === 2) enter('done')
      else enter('bell', 60)
    } else enter('shoot', 18)
    return true
  }
  return {
    // Guests display the host's remaining time on their own monotonic clock.
    restore(snapshot, seconds) {
      state = snapshot
      deadline = clock() + seconds * 1000
    },
    command,
    active,
    expire,
    get state() {
      return state
    },
    seconds: () => Math.max(0, Math.ceil((deadline - clock()) / 1000)),
  }
}
