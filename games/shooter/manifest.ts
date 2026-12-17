import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '汐港废墟',
  genre: '第一人称 · 丧尸生存',
  cover: 'ruin_cover_v2.png',
  description: '抵御尸潮，修复四门。穿过城门探索外环，救出三名幸存者，驾驶救援车前往东侧公路。',
  night: false,
  load: () => import('./client/index.js'),
}
