import { AnimationMixer, AnimationClip, VectorKeyframeTrack, QuaternionKeyframeTrack } from 'three/webgpu'

// A few species share geometry but use different gaits. Keep clips indexed
// by species and let Three blend local transforms on each visible clone.
export function poseLibrary(bank) {
  const cache = new Map()
  return (kind) => {
    if (!bank.meta[kind]) return
    if (cache.has(kind)) return cache.get(kind)
    const clips = Object.entries(bank.meta[kind]).map(([name, { frames, duration, tracks }]) => {
      const time = Float32Array.from({ length: frames + 1 }, (_, i) => (i * duration) / frames)
      const keys = []
      for (const [part, span] of Object.entries(tracks)) {
        const raw = bank.read(span)
        if (raw.length !== frames * 10) throw Error('野怪动作长度无效')
        const path = part === '.' ? '' : part
        for (const [field, start, width, Track] of [
          ['position', 0, 3, VectorKeyframeTrack],
          ['quaternion', 3, 4, QuaternionKeyframeTrack],
          ['scale', 7, 3, VectorKeyframeTrack],
        ]) {
          const data = new Float32Array(width * (frames + 1))
          for (let f = 0; f <= frames; f++) {
            const off = (f % frames) * 10 + start
            data.set(raw.subarray(off, off + width), width * f)
          }
          keys.push(new Track(path + '.' + field, time, data).optimize())
        }
      }
      return new AnimationClip(name, duration, keys)
    })
    cache.set(kind, clips)
    return clips
  }
}

// Quaternius and KayKit clips retain their authoring names. Only activate
// animations on the visible clone, never on the cached source skeleton.
export function motions(model) {
  const clips = model.animations
  if (!clips.length) return
  const find = (pattern) => clips.find((c) => pattern.test(c.name))
  const idle = find(/^idle$/i) ?? find(/^flying_idle$|_(idle|flying)$/i)
  const run = find(/^(run|running_a)$|_run$/i) ?? find(/^(walk|walking_a)$|_(walk|jump)$/i) ?? idle
  const attack = find(/^(punch|bite_front|unarmed_melee_attack_punch_a)$|_attack$/i) ?? idle
  const hit = find(/^(hit_a|hitreact|hitrecieve)$/i) ?? find(/_hit$/i)
  const mixer = new AnimationMixer(model)
  let active
  function play(clip) {
    if (!clip || clip === active?.getClip()) return
    active?.fadeOut(0.14)
    active = mixer.clipAction(clip).reset().fadeIn(0.14).play()
  }
  return {
    step(dt, moving, close, hurt) {
      play(hurt && hit ? hit : close ? attack : moving ? run : idle)
      mixer.update(dt)
      return active?.getClip().name
    },
    dispose() {
      mixer.stopAllAction()
      mixer.uncacheRoot(model)
    },
  }
}
