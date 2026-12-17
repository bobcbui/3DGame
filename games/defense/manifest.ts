import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '保卫萝莉',
  genre: '机关塔防',
  cover: 'defense-card.webp',
  description: '抽取和升级机关，在十六个机关位布防。守护星灯堡的前哨、中继与核心，抵挡五波进攻。',
  night: false,
  load: () => import('./client/index.js'),
}
