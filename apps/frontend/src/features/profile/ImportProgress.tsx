import { useState } from 'react'
import type { Profile } from './profile.ts'
import { migrate, importFiles } from './progress.js'
export function ImportProgress({ profile, save }: { profile: Profile; save: () => void }) {
  const [status, report] = useState('')
  async function read(list: File[]) {
    try {
      const records = await importFiles(list)
      if (!records.length) return report('未找到支持的存档，请检查文件名和版本。')
      const next = structuredClone(profile)
      const count = migrate(next, records)
      if (!count) return report('这些进度已经导入。')
      Object.assign(profile, next)
      save()
      report('已导入 ' + count + ' 份进度或装扮。')
    } catch {
      report('无法保存进度，请检查本地存储空间。')
    }
  }
  return (
    <>
      <h3>原版存档</h3>
      <p>
        可多选 character.space.json、character.estate.json、character.library.json 和装扮目录内的 .owned
        文件。每份进度只合并一次，外观请在捏脸中导入。
      </p>
      <input
        id="import-progress"
        type="file"
        accept=".json,.owned"
        multiple
        onChange={(event) => {
          const list = Array.from(event.target.files ?? [])
          event.target.value = ''
          if (list.length) read(list)
        }}
      />
      <p role="status">{status}</p>
    </>
  )
}
