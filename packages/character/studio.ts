export type Sex = 'female' | 'male'
export type Part = 'hat' | 'backpack' | 'glasses'
export type Dye = 'skin_color' | 'hair_color' | 'eye_color'
export type Character = { gender: Sex; name: string; wardrobe: Partial<Record<Part, string>> } & Record<
  Dye,
  string
>
export type Appearance = { gender: Sex; appearances: Record<Sex, Character> }
export type Section = 'builds' | 'faces' | 'eyes' | 'hair' | 'outfits'
type Presets = Record<Section, [string, Partial<Character>, number?, string?, string?][]> & {
  pieces: Record<string, [string, string, string]>
  extras: Record<Part, [string, string, string][]>
}
export type Studio = Record<Sex, Presets> & {
  icons: Record<string, string>
  swatches: Record<Dye, string[]>
}
export type Camera = 'face' | 'waist' | 'full'

export function tile(db: Studio, sex: Sex, section: Section, i: number) {
  const male = sex === 'male'
  let file = '',
    cols = 5,
    rows = 1
  switch (section) {
    case 'builds':
      file = 'body_choice_icons'
      rows = 4
      if (male) i += 10
      break
    case 'faces':
    case 'eyes':
      file = 'portrait_choice_icons'
      rows = 8
      if (male) i += 20
      if (section === 'eyes') i += 10
      break
    case 'hair':
      file = male ? 'male_' : ''
      if (i < 5) file += 'portraits'
      else {
        file += 'studio_hair_icons'
        i -= 5
        rows = 3
      }
      break
    case 'outfits': {
      const option = db[sex].outfits[i]
      if (option[4]) return { backgroundImage: 'url(./data/textures/characters/' + option[4] + ')' }
      file = 'clothes_icons'
      cols = 6
      rows = 2
      i = (option[2] ?? i) + (male ? 6 : 0)
    }
  }
  return {
    backgroundImage: 'url(./data/textures/characters/' + db.icons[file] + ')',
    backgroundSize: cols * 100 + '% ' + rows * 100 + '%',
    backgroundPosition:
      (100 * (i % cols)) / (cols - 1) + '% ' + (100 * Math.floor(i / cols)) / Math.max(1, rows - 1) + '%',
  }
}
