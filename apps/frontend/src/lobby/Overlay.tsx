import Standings, { type CourseBoard } from '@niumaverse/games/princess/client/riding/Standings.tsx'
import Room, { type RoomData } from '../features/multiplayer/Room.tsx'
import Commissions, { type CommissionData } from '@niumaverse/games/princess/client/quests/Commissions.tsx'
import Outings, { type Activity } from '@niumaverse/games/princess/client/Outings.tsx'
import type { EquipmentData } from '@niumaverse/games/princess/client/Equipment.tsx'
import type { AlbumData } from '@niumaverse/games/princess/client/wildlife/Album.tsx'
import { Home, Market, type House, type Shop } from '@niumaverse/games/princess/client/home/Home.tsx'
import { createRoot } from 'react-dom/client'
import { lazy, Suspense, useSyncExternalStore } from 'react'
import type { Guide } from '@niumaverse/games/princess/client/Bestiary.tsx'
import type { LoadoutData } from '@niumaverse/games/princess/client/combat/Loadout.tsx'
const Equipment = lazy(() => import('@niumaverse/games/princess/client/Equipment.tsx'))
const Album = lazy(() => import('@niumaverse/games/princess/client/wildlife/Album.tsx'))
const Loadout = lazy(() => import('@niumaverse/games/princess/client/combat/Loadout.tsx'))
const Bestiary = lazy(() => import('@niumaverse/games/princess/client/Bestiary.tsx'))
import type { Chart } from '@niumaverse/games/princess/client/Atlas.tsx'
const Atlas = lazy(() => import('@niumaverse/games/princess/client/Atlas.tsx'))
import { Supplies, type Inventory } from '@niumaverse/games/princess/client/Supplies.tsx'
type LiveText = { subscribe: (notify: () => void) => () => void; read: () => string }
function LiveValue({ source }: { source: LiveText }) {
  return <>{useSyncExternalStore(source.subscribe, source.read)}</>
}
import Controls, { type ControlData } from '@niumaverse/games/princess/client/ControlSettings.tsx'
type Page = {
  controls?: ControlData
  room?: RoomData
  leaderboard?: CourseBoard
  commissions?: CommissionData
  activities?: Activity[]
  photos?: AlbumData
  loadout?: LoadoutData
  equipment?: EquipmentData
  estate?: House
  market?: Shop
  supplies?: Inventory
  atlas?: Chart
  guide?: Guide
  title: string
  body?: string
  lines?: [string, string | number | LiveText][]
  actions?: [string, () => void][]
}
export function mountOverlay() {
  const root = createRoot(document.getElementById('overlay')!)
  return (page: Page | null, close: () => void) => {
    root.render(
      page?.controls ? (
        <Controls data={page.controls} close={close} />
      ) : page?.room ? (
        <Room room={page.room} close={close} />
      ) : page?.commissions ? (
        <Commissions data={page.commissions} close={close} />
      ) : page?.activities ? (
        <Outings activities={page.activities} close={close} />
      ) : page?.photos ? (
        <Suspense fallback={<p>正在翻阅手记…</p>}>
          <Album data={page.photos} close={close} />
        </Suspense>
      ) : page?.loadout ? (
        <Suspense fallback={<p>正在加载装备…</p>}>
          <Loadout data={page.loadout} close={close} />
        </Suspense>
      ) : page?.equipment ? (
        <Suspense fallback={<p>正在打开装备…</p>}>
          <Equipment data={page.equipment} close={close} />
        </Suspense>
      ) : page?.estate ? (
        <Home data={page.estate} close={close} />
      ) : page?.market ? (
        <Market shop={page.market} close={close} />
      ) : page?.guide ? (
        <Suspense fallback={<p>正在翻阅图鉴…</p>}>
          <Bestiary guide={page.guide} close={close} />
        </Suspense>
      ) : page?.supplies ? (
        <Supplies bag={page.supplies} close={close} />
      ) : page?.atlas ? (
        <Suspense fallback={<p>正在展开地图…</p>}>
          <Atlas chart={page.atlas} close={close} />
        </Suspense>
      ) : page ? (
        <article role="dialog" aria-modal="true" aria-label={page.title}>
          <small>牛马宇宙　 /　探索日志</small>
          <h2>{page.title}</h2>
          <p>{page.body}</p>
          {page.lines?.map(([label, value], i) => (
            <div className="line" key={i}>
              <span>{label}</span>
              <b>
                {value && typeof value === 'object' && 'read' in value ? (
                  <LiveValue source={value} />
                ) : (
                  value
                )}
              </b>
            </div>
          ))}
          {page.leaderboard && <Standings data={page.leaderboard} />}
          <div className="row">
            <div>
              {page.actions?.map(([title, action]) => (
                <button
                  key={title}
                  className="primary"
                  onClick={() => {
                    close()
                    action()
                  }}
                >
                  {title}
                </button>
              ))}
            </div>
            <button onClick={close}>返回游戏</button>
          </div>
        </article>
      ) : null
    )
  }
}
