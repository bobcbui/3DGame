import { settings } from './shared/settings.ts'
export default {
  ...settings,
  name: '钢铁峡谷',
  genre: '坦克对战 · 3 对 3',
  cover: 'tanks.png',
  description:
    '驾驶「隼影」中型坦克，与两名友军穿过风车谷。利用石墙掩护，绕到敌车侧后方开火。全歼敌军或夺下中央据点即可取胜。',
  instructions: 'W/S 前进倒车　A/D 转向　鼠标或 Q/E 转炮塔　左键或空格开火　V 瞄准　M 地图　Esc 暂停',
  load: () => import('./client/index.js'),
}
