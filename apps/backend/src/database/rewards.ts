import { DatabaseSync } from 'node:sqlite'
import type { Result } from '@niumaverse/shared/network/session.ts'

// The server records the grant and cooldown together, including across reconnects.
export function rewardStore(path: string) {
  const db = new DatabaseSync(path)
  db.exec(
    'PRAGMA busy_timeout=3000; PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS harvest (player TEXT, site TEXT, until_ms INTEGER NOT NULL, item TEXT NOT NULL, quantity INTEGER NOT NULL, xp INTEGER NOT NULL, PRIMARY KEY(player,site))'
  )
  const claim = db.prepare(`
    INSERT INTO harvest(player,site,until_ms,item,quantity,xp) VALUES(?,?,?,?,?,?)
    ON CONFLICT(player,site) DO UPDATE SET until_ms=excluded.until_ms, quantity=quantity+excluded.quantity,xp=xp+excluded.xp
    WHERE until_ms<=?`)
  return {
    grant(player: string, site: string, reward: NonNullable<Result['reward']>, now: number) {
      return claim.run(player, site, reward.until, reward.item, reward.count, reward.xp, now).changes === 1
    },
    close() {
      db.close()
    },
  }
}
