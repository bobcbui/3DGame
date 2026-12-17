export function samples(clean, generate, sampleRate, maxDistance) {
  let ctx
  const buffers = []
  clean.push(() => ctx?.close())
  return (index, range) => {
    if (!globalThis.AudioContext || range >= maxDistance) return
    try {
      ctx ??= new AudioContext()
      if (ctx.state === 'suspended') ctx.resume().catch(() => {})
      if (!buffers[index]) {
        const waveform = generate(index)
        const buffer = ctx.createBuffer(1, waveform.length, sampleRate)
        buffer.copyToChannel(waveform, 0)
        buffers[index] = buffer
      }
      const voice = ctx.createBufferSource(),
        volume = ctx.createGain()
      volume.gain.value = Math.min(1, 6 / Math.max(1, range))
      voice.buffer = buffers[index]
      voice.connect(volume).connect(ctx.destination)
      voice.start()
    } catch {
      // Browsers may disable audio. Visual events still run.
    }
  }
}
