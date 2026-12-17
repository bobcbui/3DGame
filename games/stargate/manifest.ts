import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '星门遗址',
  genre: '区域争夺',
  cover: 'stargate.webp',
  description: '清除机械守卫，守住控制环三秒。占领后可以建立防御塔或召唤机器人。',
  night: true,
  load: () => import('./client/index.js'),
}
