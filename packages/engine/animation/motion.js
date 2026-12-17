export function decodeMotion(bank, actor, name) {
  const { names, clips, scale, gender, body } = bank.meta
  const clip = clips[name]
  if (
    !clip ||
    gender + '-' + body !== actor.bank ||
    names.length !== actor.names.length ||
    !names.every((n, i) => actor.names[i] === n) ||
    clip.data[1] !== names.length * clip.frames * 24
  )
    throw Error('试穿动作与角色骨骼不匹配')
  const raw = bank.read(clip.data, Int16Array)
  const data = new Float32Array(raw.length)
  for (let i = 0; i < raw.length; i++) data[i] = raw[i] / scale
  return { ...clip, data, peak: Math.max(0, ...clip.arc) }
}
