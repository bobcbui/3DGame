import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '雾港九区',
  genre: '雨夜漫游',
  cover: 'fogharbor.webp',
  description: '沿着夜市灯牌步入雾港，看空轨驶过，走近夜隼跑车切换车漆。',
  night: true,
  load: () => import('./client/index.js'),
}
