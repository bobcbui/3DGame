import { useState } from 'react'
import { keys, slots, maxRank, maxStars, pets, petDamage } from '../../shared/combat/loadout.mjs'
import rules from '../../../../content/rules/combat.json'
type Tab = 'pets' | 'attributes' | 'skills' | 'armory'
type Data = {
  pet: string
  assist: boolean
  rank: number
  xp: number
  credits: number
  crystals: number
  hp: number
  endurance: number
  power: number
  damage: number[]
  equipped: number
  order: number[]
  gear: Record<string, string>
  arm: { level: number; stars: number; finish: string }
  available: string[]
  stats: typeof rules.base
}
export type LoadoutData = {
  page: Tab
  view: () => Data
  change: (kind: string, value?: string | number, key?: string | number) => string
}
const captions: Record<Tab, string> = {
  attributes: '角色属性',
  armory: '武器库',
  skills: '技能配置',
  pets: '出战宠物',
}
const paths = './data/icons/skills/'
const effects = [
  [
    '三段连击，第三击覆盖前方扇形',
    '向目标突进',
    '向前方扇形挥击',
    '获得 2 秒守护',
    '向前方大范围挥击',
    '剑气沿直线穿透',
    '扇形灼烧，守护 3 秒',
    '向前闪避并穿透沿途敌人',
  ],
  [
    '释放星光',
    '落点绽放冰霜',
    '恢复 16 点生命',
    '落点持续灼烧',
    '群星从上空坠落',
    '电光在敌人之间跳跃',
    '恢复 22 点生命并攻击周围敌人',
    '落点绽放冰晶',
  ],
  [
    '释放光矢',
    '两道光矢同时命中',
    '向后跳跃闪避',
    '光矢在落点散开',
    '向落点降下光雨',
    '五道光矢覆盖前方扇形',
    '穿透直线上的敌人',
    '落点爆开并灼烧',
  ],
]
const shared = [
  '恢复 45 点生命',
  '移速提高至 8.5 米/秒，持续 7 秒',
  '所受伤害降低 65%，持续 4 秒',
  '补满耐力',
  '重置当前武器冷却，单体技能溅射 8 秒',
]
function detail(index: number, id: number) {
  return id >= 5 && id < 10 ? shared[id - 5] : effects[index][id < 5 ? id : id - 5]
}
const pieces: Record<string, { title: string; tip: string }> = rules.items
const options: Record<string, string[]> = rules.options,
  labels: Record<string, string> = rules.labels
export default function Loadout({ data, close }: { data: LoadoutData; close: () => void }) {
  const [tab, show] = useState<Tab>(data.page)
  const [key, select] = useState(1)
  const [info, report] = useState('')
  const [state, set] = useState(data.view)
  const {
    rank,
    xp,
    credits,
    crystals,
    hp,
    endurance,
    power,
    damage,
    equipped,
    order,
    gear,
    arm,
    available,
    stats,
  } = state
  const skills = rules.skills[equipped]
  function change(kind: string, value?: string | number, slot?: string | number) {
    const error = data.change(kind, value, slot)
    report(error || '已保存')
    set(data.view())
  }
  const next = rank * rank * 16
  return (
    <article id="loadout" role="dialog" aria-label={captions[tab]} aria-modal="true">
      <div className="kit-head">
        <div>
          <small>
            狩猎 Lv.{rank}　 /　{rank === 20 ? '满级' : xp + ' / ' + next + ' 经验'}
          </small>
          <h2>{captions[tab]}</h2>
        </div>
        <div>
          <b>战力 {power}</b>
          <span>
            修习点 {credits}　　星晶 {crystals}
          </span>
        </div>
      </div>
      <nav>
        {(Object.keys(captions) as Tab[]).map((id) => (
          <button
            key={id}
            aria-pressed={id === tab}
            onClick={() => {
              show(id)
              report('')
            }}
          >
            {captions[id]}
          </button>
        ))}
      </nav>
      <div hidden={tab === 'pets'} className="kit-arms">
        {rules.titles.map((name, i) => (
          <button key={i} aria-pressed={equipped === i} onClick={() => change('equip', i)}>
            <img src={paths + rules.skills[i][0].icon} alt="" />
            <span>
              {name}
              <small>
                F{i + 1}　{equipped === i ? '已装备' : '切换'}
              </small>
            </span>
          </button>
        ))}
      </div>
      {tab === 'pets' ? (
        <>
          <div className="kit-pets">
            {pets.map((p) => {
              const selected = p.id === state.pet
              return (
                <button
                  key={p.id}
                  data-pet={p.id}
                  aria-pressed={selected}
                  onClick={() => change('pet', selected ? '' : p.id)}
                >
                  <i
                    style={{
                      backgroundImage: 'url(./data/textures/portraits/portraits.webp)',
                      backgroundPosition:
                        (p.kind % 6) * 20 + '% ' + (Math.floor(p.kind / 6) * 100) / 13 + '%',
                    }}
                  />
                  <strong style={{ color: p.tint }}>{p.name}</strong>
                  <span>
                    {p.skill}　·　Lv.{rank}
                  </span>
                  <small>
                    伤害 {petDamage(p, rank)}　间隔 {p.interval} 秒　范围 20 米
                  </small>
                  <b>{selected ? '已出战　·　收回' : state.pet ? '切换出战' : '出战'}</b>
                </button>
              )
            })}
          </div>
          <nav>
            <button aria-pressed={state.assist} onClick={() => change('assist', 1)}>
              自动协战
            </button>
            <button aria-pressed={!state.assist} onClick={() => change('assist', 0)}>
              仅跟随
            </button>
          </nav>
          <p>
            {state.assist
              ? '优先协助攻击锁定的目标，只对最近 8 秒内与你交战的敌人出手。'
              : '伙伴会跟随移动，暂时不参与战斗。'}
          </p>
          <p>伙伴等级与狩猎等级同步。进入室内、游泳、布置家园或采建时会暂时离开。</p>
        </>
      ) : tab === 'attributes' ? (
        <>
          <div className="kit-stats">
            {[
              ['气血', hp + ' / 100'],
              ['耐力', endurance + ' / 100'],
              ['普攻伤害', damage[0]],
              ['攻击间隔', skills[0].time + ' 秒'],
              ['攻击距离', skills[0].reach + ' 米'],
              ['耐力回复', stats.regen + ' / 秒'],
              ['闪避消耗', stats.dodge_cost],
              ['武器等级', 'Lv.' + arm.level],
              ['直接伤害', '+' + stats.damage_pct + '%'],
              ['装备减伤', stats.reduction_pct + '%'],
              ['技能治疗', '+' + stats.healing_pct + '%'],
              ['武器精炼', '+' + (rank === 20 ? arm.stars : 0)],
            ].map(([label, n]) => (
              <span key={label}>
                {label} <b>{n}</b>
              </span>
            ))}
          </div>
          <p>战斗装备提供属性加成，点击右下角「装备」更换套装和配饰。</p>
          {slots.map((id) => (
            <label className="kit-piece" key={id}>
              <img src={paths + (gear[id] || id) + '.svg'} alt="" />
              {labels[id]}
              <select
                value={gear[id] || ''}
                aria-label={labels[id]}
                onChange={(e) => change('gear', e.target.value, id)}
              >
                <option value="">未穿戴</option>
                {options[id].map((k) => (
                  <option key={k} value={k}>
                    {pieces[k].title}　·　{pieces[k].tip}
                  </option>
                ))}
              </select>
            </label>
          ))}
        </>
      ) : tab === 'armory' ? (
        <>
          <div className="line">
            <span>
              修习　Lv.{arm.level} / {maxRank}
            </span>
            <button
              disabled={arm.level === maxRank || credits < 2 * arm.level}
              onClick={() => change('level')}
            >
              {arm.level === maxRank ? '修习已满' : '强化　' + arm.level * 2 + ' 修习点'}
            </button>
          </div>
          <div className="line">
            <span>
              精炼　+{rank === 20 ? arm.stars : 0} / {maxStars}
            </span>
            <button
              disabled={rank !== 20 || arm.stars >= maxStars || crystals < 2 + arm.stars}
              onClick={() => change('stars')}
            >
              {rank < 20
                ? '狩猎 Lv.20 开启'
                : arm.stars === maxStars
                  ? '精炼已满'
                  : '精炼　' + (2 + arm.stars) + ' 星晶'}
            </button>
          </div>
          <p>外观涂装　·　按 Z 拔出或收起，停止战斗 5 秒后自动收起。</p>
          <div className="kit-dyes">
            {Object.entries(rules.finishes).map(([id, [title, , color]]) => (
              <button
                key={id}
                disabled={!available.includes(id)}
                aria-pressed={arm.finish === id}
                onClick={() => change('finish', id)}
              >
                <i style={{ background: color }} />
                {title}
                <small>
                  {available.includes(id)
                    ? arm.finish === id
                      ? '使用中'
                      : '已拥有'
                    : id === 'dusk'
                      ? '汐港废墟 20 波'
                      : '往期奖励'}
                </small>
              </button>
            ))}
          </div>
        </>
      ) : (
        <>
          <p>选择按键，再选择下方技能。已在栏内的技能会互换位置，E 固定为普攻。</p>
          <div className="kit-keys">
            {order.map((id, i) => (
              <button key={i} disabled={!i} aria-pressed={key === i} onClick={() => select(i)}>
                {keys[i]}　{skills[id].name}
              </button>
            ))}
          </div>
          <div className="kit-skills">
            {skills.map((s, id) =>
              id === 0 ? null : (
                <button key={id} aria-pressed={id === order[key]} onClick={() => change('switch', id, key)}>
                  <img src={paths + s.icon} alt="" />
                  <span>
                    <b>
                      {s.name}　{keys[order.indexOf(id)]}
                    </b>
                    <small>
                      冷却 {s.time} 秒{s.reach ? '　' + s.reach + ' 米　伤害 ' + damage[id] : ''}
                    </small>
                    {detail(equipped, id)}
                  </span>
                </button>
              )
            )}
          </div>
        </>
      )}
      <div className="kit-foot">
        <small role="status">{info || 'Q 切换武器　·　双击方向键闪避'}</small>
        <button onClick={close}>返回游戏</button>
      </div>
    </article>
  )
}
