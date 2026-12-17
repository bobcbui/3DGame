const symbols = {
  car: 'M2 17V9l3-5h14l3 5v8H2ZM3 9h18M5 17v3h2v-3m10 0v3h2v-3M6 13h2m8 0h2',
  parcel: 'M2 7l10-5 10 5v11l-10 5-10-5ZM2 7l10 5 10-5M12 12v11M7 4.5l10 5V14',
  route:
    'M4 8a3 3 0 1 0 0-6 3 3 0 0 0 0 6Zm16 14a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM7 5h9a3.5 3.5 0 0 1 0 7H8a3.5 3.5 0 0 0 0 7h9',
  camera: 'M2 7h5l2-3h6l2 3h5v13H2ZM17 13a5 5 0 1 1-10 0 5 5 0 1 1 10 0Z',
  horse: 'M5 21c0-7 3-8 5-11l-2-5 5 2 3-5 1 6 5 7-3 3-6-4-1 7ZM3 14q0-6 5-9m7 6h.3',
  fish: 'M2 12C7 5 14 5 18 10l4-4v12l-4-4C14 19 7 19 2 12ZM9 7q4 5 0 10m-2-6h.2M11 7l3-4 2 5',
  bell: 'M4 18h16l-2-4v-4a6 6 0 0 0-12 0v4ZM12 2v2m-2 16a2 2 0 0 0 4 0M2 10q0-4 3-7m14 0q3 3 3 7',
  rune: 'M12 2l9 10-9 10-9-10ZM12 2v20M3 12h18m-13 0 4-5 4 5-4 5Z',
}
export type Activity = {
  icon: keyof typeof symbols
  title: string
  description: string
  progress: string
  enter: () => void
}
export default function Outings({ activities, close }: { activities: Activity[]; close: () => void }) {
  return (
    <article id="outings" role="dialog" aria-modal="true" aria-label="庄园活动">
      <header>
        <div>
          <small>我的空间　 /　湖畔城堡</small>
          <h2>庄园活动</h2>
        </div>
        <button onClick={close}>返回游戏</button>
      </header>
      <div className="outings-list">
        {activities.map(({ title, description, progress, icon, enter }) => (
          <button
            key={icon}
            aria-label={title}
            onClick={() => {
              close()
              enter()
            }}
          >
            <svg
              width="30"
              height="30"
              viewBox="0 0 24 24"
              aria-hidden="true"
              fill="none"
              stroke="currentColor"
              strokeWidth="1.5"
              strokeLinejoin="round"
              strokeLinecap="round"
            >
              <path d={symbols[icon]} />
            </svg>
            <b>{title}</b>
            <span>{description}</span>
            <small>{progress}</small>
          </button>
        ))}
      </div>
    </article>
  )
}
