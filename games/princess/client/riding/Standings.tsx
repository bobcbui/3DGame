import { useEffect, useState } from 'react'

export type CourseBoard = {
  read: () => { name: string; ms: number }[]
  subscribe?: (update: () => void) => () => void
}

export default function Standings({ data }: { data: CourseBoard }) {
  const [times, show] = useState(data.read)
  useEffect(() => {
    const refresh = () => show(data.read())
    refresh()
    return data.subscribe?.(refresh)
  }, [data])
  return (
    <section className="course-times" aria-label="本版排名" aria-live="polite">
      <header>
        <svg
          width="18"
          height="18"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="1.7"
          aria-hidden="true"
        >
          <path d="M6 3h12v5a6 6 0 0 1-12 0Zm12 2h4v1q0 5-5 5M6 5H2v1q0 5 5 5m5 3v6m-5 1h10" />
        </svg>
        <strong>本版排名</strong>
        <span>{times.length ? '每人取最快成绩　·　前 8 名' : '尚无人完赛'}</span>
      </header>
      {times.length > 0 && (
        <ol>
          {times.map(({ name, ms }, i) => (
            <li key={i}>
              <b>{String(i + 1).padStart(2, '0')}</b>
              <span title={name}>{name}</span>
              <time dateTime={'PT' + ms / 1000 + 'S'}>{(ms / 1000).toFixed(2)} 秒</time>
            </li>
          ))}
        </ol>
      )}
    </section>
  )
}
