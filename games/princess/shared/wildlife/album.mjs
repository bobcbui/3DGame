export const themes = ['drink', 'bask', 'greet']
export const titles = { drink: '角鹿低头饮水', bask: '溪蛇在暖石上晒背', greet: '两只林狼在林间相遇' }
export const regions = { drink: '风铃草原', bask: '深林河谷', greet: '深林河谷' }
export const tips = {
  drink: '与角鹿相距五米以上，等它低头饮水。',
  bask: '在河岸暖石旁安静观察，和溪蛇保持八米以上距离。',
  greet: '在林间静候双狼相向而立，让两只林狼同时入镜。',
}
export const jpegLimit = 190000
export const imageUrl = (row) => 'data:image/jpeg;base64,' + row.jpeg

// Both the original album and this client store 512 by 288 JPEG prints.
// Check the dimensions before passing legacy data to a texture decoder.
export function validPrint(value) {
  if (typeof value !== 'string' || value.length > jpegLimit || !value.startsWith('/9j/')) return false
  try {
    const raw = atob(value)
    const byte = (i) => raw.charCodeAt(i)
    const word = (i) => byte(i) * 256 + byte(i + 1)
    if (word(raw.length - 2) !== 0xffd9) return false
    let size = false
    for (let i = 2; i + 4 < raw.length; ) {
      if (byte(i) !== 255) return false
      const marker = byte(i + 1),
        len = word(i + 2)
      if (len < 2 || i + 2 + len > raw.length) return false
      if (marker === 0xda) return size
      if (marker === 0xc0 || marker === 0xc2) {
        if (len < 8 || word(i + 5) !== 288 || word(i + 7) !== 512) return false
        size = true
      }
      i += 2 + len
    }
  } catch {}
  return false
}
export function legacyPhotos(settings) {
  function shot(row, key) {
    if (row?.subject !== key || !themes.includes(key) || !validPrint(row.jpeg)) return
    const at = row.at
    const result = { subject: key, region: regions[key], jpeg: row.jpeg }
    if (
      Array.isArray(at) &&
      at.length === 2 &&
      at.every(Number.isFinite) &&
      at[0] >= -38303 &&
      at[0] < 19297 &&
      at[1] >= -21031 &&
      at[1] < 17369
    )
      result.at = [...at]
    if (typeof row.time === 'string' && /^\d{4}-\d\d-\d\d[ T]\d\d:\d\d:\d\d$/.test(row.time))
      result.time = row.time
    return result
  }
  const album = {}
  for (const key of themes) {
    const photo = shot(settings.wildlife_album?.[key], key)
    if (photo) album[key] = photo
  }
  const frame = shot(settings.study_photo, settings.study_photo?.subject)
  if (frame || Object.keys(album).length) return { album, frame }
}

export function crop(width, height) {
  const w = Math.min(width, Math.round((height * 16) / 9)),
    h = Math.round((w * 9) / 16)
  return [Math.floor((width - w) / 2), Math.floor((height - h) / 2), w, h]
}

export function print(canvas) {
  const paper = document.createElement('canvas')
  paper.width = 512
  paper.height = 288
  const context = paper.getContext('2d')
  context.imageSmoothingQuality = 'high'
  context.drawImage(canvas, ...crop(canvas.width, canvas.height), 0, 0, 512, 288)
  const jpeg = paper.toDataURL('image/jpeg', 0.78).split(',')[1]
  if (!validPrint(jpeg)) throw Error('画面读取失败')
  return jpeg
}
