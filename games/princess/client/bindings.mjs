export const actions = [
  ['KeyW', '前进'],
  ['KeyS', '后退'],
  ['KeyA', '向左'],
  ['KeyD', '向右'],
  ['KeyF', '交互'],
  ['KeyM', '地图'],
  ['Home', '返回营地'],
  ['KeyP', '好友同游'],
  ['KeyG', '队伍标记'],
]
const punctuation = {
  BracketLeft: '[',
  BracketRight: ']',
  Backslash: '\\',
  Semicolon: ';',
  Quote: "'",
  Comma: ',',
  Period: '.',
  Slash: '/',
  Insert: 'Ins',
  Delete: 'Del',
}
export const label = (code) => punctuation[code] ?? code.replace(/^(Key|Digit)/, '').replace('Numpad', '№')
export function describe(keys, text) {
  return text.replace(/WASD|\bHome\b|\b[WASDFMPG]\b/g, (token) =>
    token === 'Home'
      ? label(keys.Home ?? 'Home')
      : Array.from(token, (c) => label(keys['Key' + c] ?? 'Key' + c)).join('')
  )
}
export function bind(keys, action, code) {
  if (!actions.some(([k]) => k === action)) throw Error('未知操作')
  if (
    !actions.some(([k]) => k === code) &&
    !/^(BracketLeft|BracketRight|Backslash|Semicolon|Quote|Comma|Period|Slash|Insert|Delete|F12|Numpad[0-9])$/.test(
      code
    )
  )
    throw Error('该键已保留，请选择其他按键')
  const clash = actions.find(([k]) => k !== action && (keys[k] ?? k) === code)
  if (clash) throw Error('已用于「' + clash[1] + '」')
  const result = { ...keys }
  if (action === code) delete result[action]
  else result[action] = code
  return result
}
export function resolve(keys, code) {
  const match = actions.find(([action]) => keys[action] === code)
  return match?.[0] ?? (Object.hasOwn(keys, code) ? '' : code)
}
export function direction(held, auto = false) {
  const key = (a, b) => held.has(a) || held.has(b)
  return [
    Number(key('KeyD', 'ArrowRight')) - Number(key('KeyA', 'ArrowLeft')),
    Number(key('KeyS', 'ArrowDown')) - Number(key('KeyW', 'ArrowUp') || auto),
  ]
}
