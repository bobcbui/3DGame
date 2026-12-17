import { chromium, _electron } from 'playwright-core'
import { resolve } from 'node:path'
import { startTestServer } from './smoke-server.mjs'
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
const dir = resolve('build/check-three')
mkdirSync(dir, { recursive: true })
const online = process.argv.includes('--online')
let server,
  browser,
  app,
  pages = []
const key = (p, k) => p.keyboard.press(k)
const click = (p, name) => p.getByRole('button', { name, exact: true }).click()
const info = (p, t) => p.locator('#info').filter({ hasText: t }).waitFor()
const snap = (p, id) => p.screenshot({ path: resolve(dir, 'lan-' + id + '.png') })
const coords = (p) => p.locator('#coords').evaluate((el) => el.textContent.split('/').map(Number))
const ready = (p, id) =>
  p.waitForFunction((id) => document.body.dataset.scene === id, id, { timeout: 40000 })
const count = (p, n) => p.waitForFunction((n) => document.querySelectorAll('#room li').length === n, n)
async function enter(p, id) {
  await p.reload()
  await ready(p, 'lobby')
  const card = p.locator('[data-id="' + id + '"]')
  if (await card.count()) await card.click()
  await p.click('#play')
  await ready(p, id)
  const target = online || p !== pages[0] ? 'server' : 'embedded'
  assert.equal(await p.locator('body').getAttribute('data-simulation'), target)
  await key(p, 'n')
}
async function join(host, guest, id) {
  // On one machine avoid competing for memory while both clients decode the island.
  for (const page of pages) await enter(page, id)
  await click(host, '创建房间')
  await count(host, 1)
  const address = await host.getByLabel('房间地址').inputValue()
  assert.match(address, online ? /^room#[0-9a-f]{32}$/ : /^127\.0\.0\.1:/)
  await guest.getByLabel('房间地址').fill(address)
  await click(guest, '加入房间')
  for (const p of pages) {
    await count(p, 2)
    const names = await p.locator('#room ul').innerText()
    assert.match(names, /星河/)
    assert.match(names, /海风/)
  }
  await snap(guest, id + '-roster')
  await Promise.all(pages.map((p) => click(p, '返回游戏')))
  console.log('joined', id)
}
async function building(host, guest) {
  const piece = 'estate_sage_settee'
  for (const p of pages)
    await p.evaluate((owner) => {
      const state = JSON.parse(localStorage['player.v1'])
      state.games.princess = {
        home: owner ? [] : [{ id: 'rosewatch_stone_lamp', x: -142, z: 164, yaw: 0 }],
      }
      state.bag ??= {}
      state.bag.鼠尾草布沙发 = owner ? 0 : 1
      localStorage['player.v1'] = JSON.stringify(state)
    }, p === host)
  await join(host, guest, 'princess')
  const settee = guest.locator('[data-piece-id=' + piece + ']')
  const profile = (p) => p.evaluate(() => JSON.parse(localStorage['player.v1']))
  const waitRows = (n) =>
    host.waitForFunction((n) => JSON.parse(localStorage['player.v1']).games.princess.home.length === n, n)
  const settled = () =>
    guest.waitForFunction(() => {
      const b = Object.values(JSON.parse(localStorage['player.v1']).games.princess.workshops ?? {})[0]
      return b && !b.pending
    })
  await key(guest, 'F9')
  await guest.getByText(/需要房主在 N 面板允许共建/).waitFor()
  assert.ok(await settee.isDisabled())
  await key(host, 'n')
  await click(host, '允许共建')
  await guest.getByText(/使用自己的摆件/).waitFor()
  await snap(host, 'authorize')
  await snap(guest, 'permissions')
  await settee.click()
  await info(guest, 'F 确认')
  await key(guest, 'f')
  await waitRows(1)
  await settled()
  const before = (await profile(host)).games.princess.home[0]
  assert.equal(before.id, piece)
  assert.equal((await profile(guest)).bag.鼠尾草布沙发 ?? 0, 0)
  await click(host, '返回游戏')
  await host.waitForTimeout(550)
  await snap(host, 'furnished')
  await key(guest, 'F9')
  await click(guest, '附近物品')
  await click(guest, '移动')
  await key(guest, 'r')
  await info(guest, 'F 确认')
  await key(guest, 'f')
  await host.waitForFunction(
    (yaw) => JSON.parse(localStorage['player.v1']).games.princess.home[0]?.yaw !== yaw,
    before.yaw
  )
  await settled()
  await key(guest, 'F9')
  await click(guest, '撤销布置')
  await host.waitForFunction(
    (yaw) => JSON.parse(localStorage['player.v1']).games.princess.home[0]?.yaw === yaw,
    before.yaw
  )
  await settled()
  await key(host, 'n')
  await click(host, '撤销共建')
  await key(guest, 'F9')
  await guest.getByText(/需要房主在 N 面板允许共建/).waitFor()
  await click(guest, '附近物品')
  assert.equal(await guest.locator('#home .local-row button').count(), 0)
  for (const p of pages) await click(p, '返回游戏')
  await key(host, 'F9')
  await click(host, '附近物品')
  await click(host, '收回')
  await waitRows(0)
  await guest.waitForFunction(() => JSON.parse(localStorage['player.v1']).bag.鼠尾草布沙发 === 1)
  await host.waitForFunction(
    () => !Object.keys(JSON.parse(localStorage['player.v1']).games.princess.returns).length
  )
  assert.equal((await profile(host)).bag.鼠尾草布沙发 ?? 0, 0)
  await key(host, 'n')
  await click(host, '离开房间')
  await info(guest, '断开')
  await key(guest, 'F9')
  await guest
    .locator('#home header')
    .filter({ hasText: /1 \/ 200/ })
    .waitFor()
  const personal = (await profile(guest)).games.princess
  assert.equal(personal.home[0].id, 'rosewatch_stone_lamp')
  assert.deepEqual(Object.values(personal.workshops)[0].loans, {})
  console.log('BUILD_SYNC_OK')
}
async function gallery(host, guest) {
  for (const p of pages)
    await p.evaluate((owner) => {
      const state = JSON.parse(localStorage['player.v1'])
      const fish = { species: 0, length: owner ? 19.2 : 24.8, site: '游艇码头' }
      const best = { species: 1, length: 63.4, site: '河谷石桥', catcher: '星河' }
      const log = { 0: { count: 1, best: fish, last: fish } }
      if (owner) log[1] = { count: 1, best, last: best }
      state.games.princess = {
        clockEpoch: Date.now() / 1000 - (owner ? 320 : 800),
        fishing: { log, shown: fish },
      }
      localStorage.setItem('player.v1', JSON.stringify(state))
    }, p === host)
  await join(host, guest, 'princess')
  const localEpoch = await guest.evaluate(
    () => JSON.parse(localStorage['player.v1']).games.princess.clockEpoch
  )
  for (const p of pages) await p.locator('#estate-clock').filter({ hasText: '夜晚' }).waitFor()
  await snap(guest, 'moonlight')
  const tank = (p) => p.locator('.line').filter({ hasText: '水族缸' })
  await key(host, '9')
  await host.getByText('养入最长的红斑溪鳟').waitFor()
  await key(guest, '9')
  await tank(guest).filter({ hasText: '19.2' }).waitFor()
  assert.equal(await guest.getByText(/养入最长/).count(), 0)
  await click(host, '养入最长的红斑溪鳟')
  await tank(guest).filter({ hasText: '63.4' }).waitFor()
  await click(guest, '前往客厅水族缸')
  await info(guest, '水族缸')
  await snap(guest, 'aquarium')
  await key(guest, 'F7')
  await guest.waitForTimeout(450)
  await snap(guest, 'aquarium-eye')
  await key(guest, 'F7')
  for (const p of [guest, host]) {
    await key(p, 'l')
    await click(p, '野生动物摄影手记')
  }
  await click(host, '标记观察地点')
  await click(host, '传送至此')
  await host.waitForTimeout(850)
  await key(host, 'F4')
  await host.locator('#viewfinder .ready b').filter({ hasText: '角鹿低头饮水' }).waitFor({ timeout: 16000 })
  await host.mouse.click(660, 400)
  await host.waitForFunction(
    () => JSON.parse(localStorage['player.v1']).games.princess.photos?.album?.drink
  )
  await key(host, 'l')
  await click(host, '挂进我的书房')
  await guest.getByRole('button', { name: /查看房主照片/ }).click()
  const img = guest.locator('#album .paper img')
  await img.waitFor()
  assert.deepEqual(
    await img.evaluate(async (el) => {
      await el.decode()
      return [el.naturalWidth, el.naturalHeight]
    }),
    [512, 288]
  )
  const jpeg = await host.evaluate(
    () => JSON.parse(localStorage['player.v1']).games.princess.photos.frame.jpeg
  )
  assert.equal(await img.getAttribute('src'), 'data:image/jpeg;base64,' + jpeg)
  assert.equal(await guest.getByText('挂进我的书房').count(), 0)
  await snap(guest, 'shared-print')
  await click(guest, '前往书房')
  await info(guest, '查看书房照片')
  await guest.waitForTimeout(400)
  await snap(guest, 'study')
  await key(guest, 'F7')
  await guest.waitForTimeout(450)
  await snap(guest, 'study-eye')
  await key(guest, 'F7')
  await click(host, '返回游戏')
  await key(host, 'n')
  await click(host, '离开房间')
  await info(guest, '断开')
  await guest.locator('#estate-clock').filter({ hasText: '白天' }).waitFor()
  await key(guest, '9')
  assert.match(await tank(guest).innerText(), /24.8/)
  const own = await guest.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess)
  assert.equal(own.fishing.shown.length, 24.8)
  assert.equal(own.clockEpoch, localEpoch)
  console.log('CLOCK_SYNC_OK')
  assert.ok(!own.photos?.frame)
  console.log('EXHIBITS_OK', jpeg.length)
}
async function courses(host, guest) {
  for (const p of pages)
    await p.evaluate((isHost) => {
      const state = JSON.parse(localStorage['player.v1'])
      state.games.princess = {
        riding: {
          routes: [
            {
              name: isHost ? '石桥晨跑' : '客人的私人路线',
              mode: 0,
              revision: 2,
              gates: [
                [-142, 168],
                [-137.5, 174.6],
              ],
              jumps: [],
              trial: isHost,
            },
          ],
        },
      }
      localStorage.setItem('player.v1', JSON.stringify(state))
    }, p === host)
  await join(host, guest, 'princess')
  const open = async (p) => {
    await key(p, 'j')
    await click(p, '庄园路线册')
    await p.getByRole('dialog', { name: '庄园路线册' }).waitFor()
  }
  const select = async (p, name) => {
    await click(p, '切换路线与版本')
    await p.getByRole('button', { name }).click()
  }
  const run = async (p, button, finished) => {
    await click(p, button)
    await p.keyboard.down('w')
    try {
      await host.waitForFunction(finished, null, { timeout: 10000 })
    } finally {
      await p.keyboard.up('w')
    }
  }
  await open(host)
  await select(host, /石桥晨跑/)
  await open(guest)
  await guest.getByText('成绩由房主计时并保存').waitFor()
  assert.equal(await guest.getByText('切换路线与版本').count(), 0)
  await click(guest, '返回游戏')
  await run(
    host,
    '开始试跑',
    () => JSON.parse(localStorage['player.v1']).games.princess.riding.routes[0].best > 0
  )
  await open(host)
  await host.locator('.course-times li').filter({ hasText: '星河' }).waitFor()
  await open(guest)
  await select(guest, /石桥晨跑/)
  await run(
    guest,
    '开始挑战',
    () => JSON.parse(localStorage['player.v1']).games.princess.riding.routes[0].scores?.length === 1
  )
  await host.locator('.course-times li').filter({ hasText: '海风' }).waitFor()
  await guest.waitForTimeout(300)
  await open(guest)
  const board = (p) => p.locator('.course-times ol').innerText()
  assert.equal(await board(host), await board(guest))
  const own = await guest.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess.riding.routes)
  assert.equal(own.length, 1)
  assert.equal(own[0].name, '客人的私人路线')
  assert.equal(own[0].best, undefined)
  await snap(guest, 'courses')
  await click(host, '返回游戏')
  await click(guest, '返回游戏')
  await key(host, 'n')
  await click(host, '离开房间')
  await info(guest, '断开')
  await open(guest)
  await select(guest, /客人的私人路线/)
  console.log('COURSE_SYNC_OK')
}
async function hunt(host, guest) {
  for (const p of pages)
    await p.evaluate(() => {
      const state = JSON.parse(localStorage['player.v1'])
      state.games.princess = {}
      delete state.bag.世界首领宝箱钥匙
      localStorage.setItem('player.v1', JSON.stringify(state))
    })
  await join(host, guest, 'princess')
  await Promise.all(
    pages.map(async (p) => {
      await key(p, 'F3')
      await key(p, 'm')
      await p.locator('#atlas nav').getByText('世界首领', { exact: true }).click()
      await p.locator('#atlas .places button').filter({ hasText: '白石崖白虎' }).first().click()
    })
  )
  // The guest starts the encounter while the host is still at the castle with the atlas open.
  async function attack(p) {
    await p.locator('#atlas .primary').click()
    await p.locator('.beast-health.encounter span').filter({ hasText: '白石崖白虎' }).waitFor()
    await key(p, 'Tab')
    await p.locator('.beast-health.locked span').filter({ hasText: '白石崖白虎' }).waitFor()
    await key(p, 'e')
    await p.waitForFunction(() => {
      const hp = document.querySelector('.beast-health.encounter span')?.textContent.match(/(\d+) \/ (\d+)/)
      return hp && +hp[1] < +hp[2]
    })
  }
  await attack(guest)
  console.log('REMOTE_HUNT_OK')
  await attack(host)
  await guest.keyboard.down('d')
  await guest.waitForTimeout(600)
  await guest.keyboard.up('d')
  await snap(guest, 'hunt')
  await Promise.all(
    pages.map(async (p) => {
      await p.waitForFunction(() => JSON.parse(localStorage['player.v1']).games.princess.boss === 1, null, {
        timeout: 22000,
      })
      const profile = await p.evaluate(() => JSON.parse(localStorage['player.v1']))
      assert.equal(profile.bag.世界首领宝箱钥匙, 1)
      assert.equal(profile.games.princess.guards.boss_vault_00, true)
      await key(p, 'n')
      const report = await p.locator('#room p').filter({ hasText: '最近击败' }).innerText()
      assert.match(report, /海风\s+命中 [1-9]/)
      assert.match(report, /星河\s+命中 [1-9]/)
      console.log('HUNT_OK', report.replaceAll('\n', ' '))
    })
  )
  await snap(host, 'report')
  await click(host, '离开房间')
  await guest.locator('#room [role=status]').filter({ hasText: '断开' }).waitFor()
}
async function play(p, name, expected) {
  const lock = p.locator('.beast-health.locked span')
  for (let i = 0; i < 5; i++) {
    await key(p, 'Tab')
    await lock.waitFor({ timeout: 2200 })
    await p.waitForTimeout(120)
    if ((await lock.textContent()).trim() === name) {
      await key(p, 'e')
      await info(p, expected)
      return
    }
  }
  throw Error('missing ' + name)
}
async function bells(host, guest) {
  await join(host, guest, 'princess')
  await key(guest, 'm')
  await click(guest, '分享集合点')
  await host.locator('#party-marks').filter({ hasText: '星河 · 集合点' }).waitFor()
  await key(host, 'm')
  await click(host, '队伍标记')
  await host.locator('#atlas .places button').filter({ hasText: '星河 · 集合点' }).click()
  await snap(host, 'atlas')
  await key(host, 'm')
  console.log('PARTY_MARK_OK')
  await Promise.all(
    pages.map(async (p) => {
      await key(p, 'j')
      await click(p, '钟声接力')
      await click(p, '标记钟架')
      await click(p, '传送至此')
      await info(p, '钟声接力')
      await key(p, 'F3')
    })
  )
  await key(guest, 'j')
  await click(guest, '邀请队友')
  await info(host, '邀请你')
  await key(host, 'j')
  await click(host, '加入接力')
  await info(guest, '选钟')
  await play(guest, '金钟', '等待')
  await info(host, '金靶 1')
  await snap(host, 'relay')
  await play(host, '靶盘 1', '青靶 2')
  await play(host, '靶盘 2', '紫靶 3')
  await play(host, '靶盘 3', '第 2 轮')
  await key(host, 'j')
  await click(host, '敲响紫钟')
  await info(guest, '紫靶 1')
  await play(guest, '靶盘 3', '青靶 2')
  await play(guest, '靶盘 2', '金靶 3')
  await play(guest, '靶盘 1', '钟声合奏完成')
  for (const p of pages) {
    await info(p, '钟声合奏完成')
    assert.equal(await p.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess.bellBest), 6)
  }
  await snap(guest, 'finish')
  await Promise.all(
    pages.map(async (p) => {
      await key(p, 'k')
      await click(p, '前往栗子身边')
      await info(p, '骑上栗子')
    })
  )
  await key(guest, 'f')
  await guest.locator('#saddle').waitFor()
  const [, , fromZ] = await coords(host)
  await host.keyboard.down('s')
  await host.waitForFunction(
    (z) => Number(document.querySelector('#coords').textContent.split('/')[2]) > z + 4,
    fromZ
  )
  await host.keyboard.up('s')
  const origin = await coords(guest)
  await guest.keyboard.down('d')
  await guest.waitForFunction(([x, , z]) => {
    const [a, , b] = document.querySelector('#coords').textContent.split('/').map(Number)
    return Math.hypot(a - x, b - z) > 3
  }, origin)
  await guest.keyboard.up('d')
  await host.locator('.peer-label:not(.rendezvous):visible').waitFor()
  await host.waitForTimeout(360)
  await snap(host, 'horse')
  await key(host, 'n')
  await host.locator('#room li').filter({ hasText: '骑马' }).waitFor()
  console.log('HORSE_SYNC_OK')
  await click(host, '离开房间')
  await info(guest, '断开')
  console.log('relay 6/6')
}
try {
  server = await startTestServer(4620, online)
  app = await _electron.launch({
    executablePath: resolve('build/desktop/windows-x64/牛马宇宙.exe'),
    env: server.env,
    args: ['--user-data-dir=' + resolve(dir, 'qa-lan-' + Date.now())],
  })
  const desk = await app.firstWindow()
  browser = await chromium.launch({ channel: 'msedge', headless: true, args: ['--enable-gpu'] })
  const web = await browser.newPage({ viewport: { width: 1320, height: 800 } })
  pages = [desk, web]
  const errors = []
  for (const p of pages) {
    p.setDefaultTimeout(12500)
    p.on('pageerror', (e) => {
      console.log('error', e.message)
      errors.push(e.message)
    })
    p.on('console', (m) => {
      if (['error', 'warning'].includes(m.type())) console.log(m.type(), m.text().slice(0, 210))
    })
  }
  await web.goto(server.url + '/?webgl')
  for (const p of pages) {
    await ready(p, 'lobby')
    await p.evaluate(
      (character) => localStorage.setItem('morph-character.v2', JSON.stringify({ version: 2, character })),
      p === desk ? { name: '星河', gender: 'female' } : { name: '海风', gender: 'male' }
    )
  }
  const checks = {
    bells: () => bells(web, desk),
    hunt: () => hunt(desk, web),
    courses: () => courses(desk, web),
    gallery: () => gallery(desk, web),
    building: () => building(desk, web),
  }
  const wanted = Object.keys(checks).filter((k) => process.argv.includes('--' + k))
  for (const name of wanted.length ? wanted : Object.keys(checks)) await checks[name]()
  assert.deepEqual(errors, [])
  console.log(online ? 'ONLINE_OK' : 'LAN_OK')
} catch (error) {
  for (const [i, p] of pages.entries()) {
    console.log(
      i,
      await p
        .locator('body')
        .innerText()
        .then((s) => s.slice(-450))
        .catch(() => null)
    )
    await snap(p, 'fail' + i).catch(() => {})
  }
  throw error
} finally {
  await browser?.close()
  await app?.close()
  server?.stop()
}
