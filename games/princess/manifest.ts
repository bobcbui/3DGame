import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '我的空间',
  genre: '城堡探索',
  cover: 'estate_cover.webp',
  description: '探索湖畔城堡，点亮四处营地。追踪白石崖的足迹，挑战世界首领与苔光遗庭。',
  night: false,
  load: () => import('./client/index.js'),
}
