import atlas from '../../../content/tables/atlas.json' with { type: 'json' }
const [x, z] = atlas.origin
export const settings = {
  id: 'princess',
  room: { port: 29762, capacity: 6 },
  physics: { navigation: true, crouch: true, kart: true, horse: true },
  radar: { labels: { 世界首领: '首领', 宝箱: '箱', 采集: '采', 营地: '营', 踪迹: '迹' } },
  controls: '双击方向键　闪避　End　回城　Esc　暂停',
  bounds: [x, x + atlas.width * atlas.metresPerPixel, z, z + atlas.height * atlas.metresPerPixel],
} as const
