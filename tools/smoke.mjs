import { chromium, _electron as electron } from 'playwright-core'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { startTestServer } from './smoke-server.mjs'
const out = 'build/check-three'
mkdirSync(out, { recursive: true })
const staticWeb = process.argv.includes('--static')
const desktop = process.argv.includes('--desktop')
const args = process.argv.slice(2).filter((a) => !a.startsWith('--'))
const ids = args.length ? args : ['tanks', 'fogharbor', 'princess', 'stargate', 'shooter', 'defense']
let app, server
try {
  let page
  if (desktop) {
    app = await electron.launch({
      env: { ...process.env, NIUMA_SERVER: '' },
      executablePath: resolve('build/desktop/windows-x64/牛马宇宙.exe'),
      args: [
        '--user-data-dir=' +
          resolve(out, process.argv.includes('--fresh') ? 'qa-' + Date.now() : 'qa-profile'),
      ],
    })
    page = await app.firstWindow()
  } else {
    server = await startTestServer(4617)
    app = await chromium.launch({ channel: 'msedge', headless: true, args: ['--enable-gpu'] })
    page = await app.newPage({ viewport: { width: 1320, height: 800 } })
  }
  const errors = []
  page.on('console', (msg) => {
    if (['error', 'warning', 'info', 'log'].includes(msg.type)) {
      console.log(msg.type(), msg.text().slice(0, 350))
      if (msg.type() === 'error') errors.push(msg.text())
    }
  })
  page.on('pageerror', (e) => {
    console.error(e.message)
    errors.push(e.message)
  })
  if (staticWeb)
    await page.route('**/healthz', (route) =>
      route.fulfill({ status: 200, body: '<html>Static host</html>' })
    )
  if (!desktop) await page.goto(server.url + (process.argv.includes('--gl') ? '/?webgl' : ''))
  page.setDefaultTimeout(25000)
  const shot = (id) => page.screenshot({ path: out + '/' + (desktop ? 'desktop-' : 'web-') + id + '.png' })
  async function ready(id) {
    await page.waitForFunction(
      (id) =>
        document.body.dataset.scene === id ||
        document.querySelector('article h2')?.textContent.includes('问题'),
      id
    )
    await page.waitForTimeout(1100)
    await shot(id)
    if (!(await page.locator('#modal').isHidden())) throw Error(await page.locator('article').innerText())
  }
  await ready('lobby')
  console.log('backend', await page.locator('#gpu').innerText())
  if (process.argv.includes('--fitting')) {
    await page.click('#editor')
    const select = page.getByLabel('动作试穿')
    const capture = page.getByRole('button', { name: '保存透明立绘' })
    const pick = async (selector) => {
      await page.click(selector)
      await page.waitForSelector('#save:enabled')
    }
    const pose = async (label, delay = 300) => {
      await select.selectOption(label)
      await page.locator('.fitting-status').waitFor({ state: 'hidden' })
      await page.waitForTimeout(delay)
    }
    await pick('[data-sex=male]')
    await pick('[data-choice="4"]')
    await pick('#wardrobe')
    await pick('[data-choice="2"]')
    await pose('抬手', 1100)
    await page.click('[data-preview=paused]')
    await page.locator('[data-preview=paused][aria-pressed=true]').waitFor()
    // Let the compositor present the last submitted frame before comparing pixels.
    await page.evaluate(
      () =>
        new Promise((done) =>
          requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))
        )
    )
    await shot('fitting-raise')
    const left = await page.locator('#profile').boundingBox()
    const still = await page.screenshot({ clip: left })
    await page.waitForTimeout(280)
    await page.evaluate(
      () => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)))
    )
    if (!still.equals(await page.screenshot({ clip: left }))) throw Error('paused pose is moving')
    await page.click('[data-preview=shade]')
    await page.waitForTimeout(240)
    await shot('fitting-shade')
    await page.click('[data-preview=shade]')
    await page.getByRole('button', { name: '45°' }).click()
    await page.click('[data-preview=slow]')
    await pose('迈步上坡', 680)
    await shot('fitting-slope')
    await page.click('[data-preview=slow]')
    for (const name of ['行走', '奔跑', '走跑停', '转身']) await pose(name)
    await pose('跳跃', 940)
    await page.click('[data-preview=paused]')
    await shot('fitting-jump')
    await pick('#editor')
    await pick('[data-sex=female]')
    await pick('[data-choice="5"]')
    await pick('[data-part=eyes]')
    await pick('[data-choice="3"]')
    await page.keyboard.press('Control+z')
    await page.waitForSelector('#save:enabled')
    await page.keyboard.press('Control+y')
    await page.waitForSelector('#save:enabled')
    await page.locator('[data-choice="3"].pick').waitFor()
    await page.getByText('正面', { exact: true }).click()
    await pose('静立')
    await page.click('[data-preview=rotate]')
    await page.waitForTimeout(360)
    await page.click('[data-preview=rotate]')
    await page.evaluate(() => {
      const click = HTMLAnchorElement.prototype.click
      HTMLAnchorElement.prototype.click = async function () {
        HTMLAnchorElement.prototype.click = click
        const file = await (await fetch(this.href)).blob()
        const bmp = await createImageBitmap(file)
        const ctx = new OffscreenCanvas(bmp.width, bmp.height).getContext('2d')
        ctx.drawImage(bmp, 0, 0)
        const px = ctx.getImageData(0, 0, bmp.width, bmp.height).data
        let opaque = 0,
          clear = 0
        for (let i = 3; i < px.length; i += 4) {
          if (px[i] === 255) opaque++
          if (!px[i]) clear++
        }
        document.body.dataset.portrait = JSON.stringify({
          name: this.download,
          w: bmp.width,
          h: bmp.height,
          opaque,
          clear,
        })
      }
    })
    await capture.click()
    await page.waitForSelector('body[data-portrait]')
    const pic = JSON.parse(await page.getAttribute('body', 'data-portrait'))
    if (pic.opaque < 10000 || pic.clear < 10000 || pic.name !== 'portrait.png')
      throw Error('portrait ' + JSON.stringify(pic))
    await shot('fitting-face')
    await pick('button:has-text("随机搭配")')
    await pick('button:has-text("重置此项")')
    await pick('button:has-text("还原")')
    await page.click('#library')
    await page.waitForSelector('#play:enabled')
    console.log('STUDIO_OK', JSON.stringify(pic))
  }
  if (process.argv.includes('--bag')) {
    if (desktop) {
      const before = await page.evaluate(() => JSON.parse(localStorage.getItem('player.v1')))
      if (!before.legacyChecked) throw Error('legacy read incomplete')
      await page.reload()
      await ready('lobby')
      const after = await page.evaluate(() => JSON.parse(localStorage.getItem('player.v1')))
      if (JSON.stringify(before) !== JSON.stringify(after)) throw Error('progress changed on reload')
      console.log('MIGRATION_OK', before.imported)
    } else {
      await page.click('#settings')
      const entries = ['cargo', 'night_jacket', 'ink_shoes', 'jogger', 'amber_shoes'].map((id) => ({
        name: id + '.owned',
        mimeType: 'application/octet-stream',
        buffer: Buffer.alloc(0),
      }))
      await page.setInputFiles('#import-progress', entries)
      await page.getByText('已导入 5 份', { exact: false }).waitFor()
      await page.setInputFiles('#import-progress', entries)
      await page.getByText('这些进度已经导入。').waitFor()
    }
    await page.click('#bag')
    await page.locator('[data-piece] div').evaluateAll((nodes) =>
      Promise.all(
        nodes.map((node) => {
          const img = new Image()
          img.src = getComputedStyle(node).backgroundImage.slice(5, -2)
          return img.decode()
        })
      )
    )
    await shot('bag')
    for (const id of desktop
      ? ['forest_pack']
      : ['cargo', 'night_jacket', 'ink_shoes', 'jogger', 'amber_shoes', 'cream_knit']) {
      await page.click('#bag')
      await page.click('[data-piece=' + id + ']')
      await page.click('#try-on')
      await page.waitForSelector('#save:enabled')
      await page.waitForTimeout(320)
      await shot('try-' + id)
      await page.click('#save')
      const worn = await page.evaluate(
        () => JSON.parse(localStorage.getItem('morph-character.v2')).character.wardrobe
      )
      if (!Object.values(worn).includes(id)) throw Error('lost piece ' + id)
    }
    await page.reload()
    await ready('lobby')
    console.log('BAG_OK')
  }
  if (process.argv.includes('--figures')) {
    const apply = async (selector) => {
      await page.click(selector)
      await page.waitForSelector('#save:enabled')
      await page.waitForTimeout(300)
    }
    await page.click('#editor')
    await shot('body')
    await apply('[data-part=faces]')
    await apply('[data-choice="3"]')
    await shot('face')
    await apply('[data-part=eyes]')
    await apply('[data-choice="5"]')
    await shot('eyes')
    await apply('[data-part=hair]')
    await apply('[data-choice="11"]')
    await shot('hair')
    await apply('[data-sex=male]')
    await apply('[data-choice="19"]')
    await shot('male')
    await apply('[data-sex=female]')
    await page.click('#save')
    await page.click('#wardrobe')
    if (process.argv.includes('--outfits')) {
      for (const sex of ['male', 'female']) {
        await apply('[data-sex=' + sex + ']')
        for (let i = 0; i < 15; i++) {
          await apply('[data-choice="' + i + '"]')
          if (i === 1 || i === 3) await shot('outfit-' + sex + i)
        }
        console.log('CLOTHES_OK', sex)
      }
    }
    await apply('[data-choice="2"]')
    await shot('clothes')
    await apply('[data-part=hat]')
    await apply('.options button:nth-child(2)')
    await shot('hat')
    await page.click('#save')
    const record = await page.evaluate(() => JSON.parse(localStorage.getItem('morph-character.v2')))
    if (!record.character.wardrobe.hat || record.character.studio_eye !== 5)
      throw Error('avatar persist failed')
    await page.reload()
    await ready('lobby')
    await page.click('#library')
  }
  const night = process.argv.includes('--night')
  const checkTransit = process.argv.includes('--transit')
  const checkGarage = process.argv.includes('--garage')
  const checkVisits = process.argv.includes('--visits')
  const checkCourses = process.argv.includes('--courses')
  const checkFishing = process.argv.includes('--fishing')
  const checkRiding = process.argv.includes('--riding')
  const checkVault = process.argv.includes('--vault')
  const checkHome = process.argv.includes('--home')
  const checkQuarry = process.argv.includes('--quarry')
  const checkSkills = process.argv.includes('--skills')
  if (
    night ||
    checkTransit ||
    checkGarage ||
    checkVisits ||
    checkCourses ||
    checkFishing ||
    checkRiding ||
    checkVault ||
    checkHome ||
    checkQuarry ||
    checkSkills
  ) {
    if (desktop && !process.argv.includes('--fresh'))
      throw Error('Home, skills, quarry and vault checks require --fresh')
    await page.evaluate(
      ([riding, courses, visits, garage, night]) => {
        const state = JSON.parse(localStorage.getItem('player.v1'))
        if (garage) {
          state.bag ??= {}
          state.bag.海岬竞速卡丁车 = 1
          delete state.bag.峡谷旅行车
        }
        if (riding) state.bag.白虎纹马毯 = 1
        state.games ??= {}
        state.games.princess = { xp: visits ? 0 : 5776, home: [], credits: 24, crystals: 15 }
        if (night) state.games.princess.clockEpoch = Date.now() / 1000 - 320
        if (courses)
          state.games.princess.riding = {
            routes: [
              {
                name: '石桥晨跑',
                mode: 0,
                revision: 2,
                gates: [
                  [-142, 168],
                  [-137.5, 174.6],
                ],
                jumps: [],
                trial: true,
              },
            ],
          }
        Object.assign(state.bag, {
          鼠尾草布沙发: 1,
          木板: 16,
          港币: 0,
          木材: 8,
          麦种: 0,
          木镐: 1,
          火把: 3,
          斧头: 1,
          树苗: 1,
        })
        localStorage.setItem('player.v1', JSON.stringify(state))
      },
      [checkRiding, checkCourses, checkVisits, checkGarage, night]
    )
    await page.reload()
    await ready('lobby')
  }
  for (const id of ids) {
    const btn = page.locator('[data-id="' + id + '"]')
    if (await btn.count()) await btn.click()
    await page.click('#play')
    await ready(id)
    const service = await page.locator('body').getAttribute('data-simulation')
    if (service !== (desktop ? 'embedded' : staticWeb ? null : 'server'))
      throw Error('Missing simulation server for ' + id)
    await page.keyboard.press('m')
    await page.locator(id === 'princess' ? '#atlas' : '#radar.expanded').waitFor()
    if (id === 'princess') await shot('atlas')
    await page.keyboard.press('m')
    console.log('entered', id, await page.locator('#info').innerText())
    if ((await page.locator('#pause').isVisible()) !== (id !== 'princess'))
      throw Error('Unexpected pause button in ' + id)
    if (await page.locator('#room-badge').isVisible()) throw Error('Unexpected room button in ' + id)
    if (id === 'princess' && process.argv.includes('--cursor')) {
      const cursor = () => page.locator('#game').evaluate((el) => getComputedStyle(el).cursor)
      const sword = await cursor()
      if (!sword.includes('image/svg+xml') || !sword.includes('2 2')) throw Error('Sword cursor missing')
      const { width, height } = await page.locator('#game').boundingBox()
      const x = Math.round(width * 0.4),
        y = Math.round(height * 0.45)
      for (const button of ['left', 'right']) {
        await page.mouse.move(x, y)
        await page.evaluate(() => {
          window.releasePoint = new Promise((resolve) => {
            window.addEventListener('pointerup', (e) => resolve([e.clientX, e.clientY]), { once: true })
          })
        })
        await page.mouse.down({ button })
        await page.waitForFunction(() => document.pointerLockElement === document.getElementById('game'))
        await page.mouse.move(x + 100, y + 25, { steps: 5 })
        await page.locator('#game.orbit-drag').waitFor({ timeout: 3000 })
        if ((await cursor()) !== 'none') throw Error('Drag did not hide cursor')
        await page.mouse.up({ button })
        await page.waitForFunction(() => !document.pointerLockElement)
        const [upX, upY] = await page.evaluate(() => window.releasePoint)
        if (Math.hypot(upX - x, upY - y) > 1)
          throw Error('Cursor moved from ' + [x, y] + ' to ' + [upX, upY])
        if ((await cursor()) !== sword) throw Error('Drag did not restore cursor')
      }
      console.log('ESTATE_CURSOR_OK')
    }
    if (id === 'princess' && process.argv.includes('--hud')) {
      if (desktop && !process.argv.includes('--fresh'))
        throw Error('HUD checks require an isolated profile')
      const panel = page.locator('#QuickMenu')
      await page.locator('#GameplayTips').filter({ hasText: '游戏提示' }).waitFor()
      if ((await panel.locator('button').count()) !== 8) throw Error('missing estate buttons')
      const overlay = page.locator('#overlay')
      const life = page.locator('#combat .skill-health progress')
      await life.waitFor()
      const bar = await life.boundingBox()
      const skills = await page.locator('#combat .skill-row').boundingBox()
      if (!bar || !skills || bar.width < 30 || bar.y + bar.height > skills.y)
        throw Error('Health bar is not above skills')
      if (
        (await page.locator('#status').innerText()).includes('生命') ||
        (await page.locator('#combat').innerText()).includes('耐力') ||
        (await page.locator('#health-bar').isVisible())
      )
        throw Error('Duplicate health or visible stamina')
      await page.keyboard.press('n')
      await page.locator('#room').waitFor()
      await page.keyboard.press('n')
      await page.locator('#room').waitFor({ state: 'hidden' })
      console.log('ESTATE_HEALTH_OK')
      for (const [name, selector] of [
        ['地图', '#atlas'],
        ['手记', 'article:has-text("狩猎等级")'],
        ['背包', '#supplies'],
        ['技能', '#loadout:has-text("技能配置")'],
        ['属性', '#loadout:has-text("角色属性")'],
        ['宠物', '#loadout:has-text("出战宠物")'],
        ['帮助', 'article:has-text("游戏帮助")'],
        ['装备', '#estate-equipment'],
      ]) {
        await panel.getByRole('button', { name, exact: true }).click()
        await overlay.locator(selector).waitFor()
        if (name === '装备') {
          const dress = page.locator('#estate-equipment')
          await dress.getByRole('button', { name: '晴空漫步', exact: true }).click()
          await dress.getByRole('status').filter({ hasText: '已装备' }).waitFor()
          await shot('estate-equipment')
          await dress.getByRole('button', { name: /背饰/ }).click()
          const accessory = dress.locator('.dress-options button').nth(1)
          if (await accessory.count()) {
            await accessory.click()
            await dress
              .locator('.dress-options button[aria-pressed=true]')
              .filter({ hasText: await accessory.innerText() })
              .waitFor()
          }
          await dress.getByRole('button', { name: '返回游戏' }).click()
        } else await page.keyboard.press('Escape')
        await overlay.locator(selector).waitFor({ state: 'hidden' })
        console.log('HUD_BUTTON', name)
      }
      await page.keyboard.press('-')
      await overlay.getByText('游戏帮助', { exact: true }).waitFor()
      await page.keyboard.press('Escape')
      await page.waitForTimeout(600)
      await shot('estate-hud')
      if (!desktop) {
        for (const [width, height] of [
          [1280, 720],
          [1024, 640],
          [900, 540],
          [1320, 800],
        ]) {
          await page.setViewportSize({ width, height })
          await page.waitForTimeout(300)
          const ok = await page.evaluate(() => {
            const [tips, menu, bar] = ['GameplayTips', 'QuickMenu', 'combat'].map((id) =>
              document.getElementById(id).getBoundingClientRect()
            )
            return (
              tips.left >= 0 &&
              menu.right <= innerWidth &&
              tips.right < menu.left &&
              Math.abs(tips.bottom - menu.bottom) < 1 &&
              (bar.top >= menu.bottom || (bar.left > tips.right && bar.right < menu.left))
            )
          })
          if (!ok) throw Error('HUD overlap at ' + width)
          if (width === 1024) await shot('estate-compact')
        }
      }
      await page.keyboard.press('F8')
      await page.locator('#GameplayTips').filter({ hasText: '退出采建' }).waitFor()
      await page.keyboard.press('F8')
      await panel.getByRole('button', { name: '地图', exact: true }).click()
      await page.locator('#atlas nav').getByRole('button', { name: '城堡', exact: true }).click()
      await page.locator('#atlas .places button').filter({ hasText: '一楼客厅' }).first().click()
      await page.click('#atlas .primary')
      await page.locator('#GameplayTips').filter({ hasText: '选择猎区' }).waitFor()
      await page.waitForTimeout(450)
      await shot('estate-castle')
      await page.keyboard.press('End')
      await page.waitForTimeout(550)
      console.log('HUD_OK')
    }
    if (id === 'princess' && process.argv.includes('--controls')) {
      const key = (k) => page.keyboard.press(k)
      const pos = async () => (await page.locator('#coords').innerText()).split('/').map(Number)
      const tip = (s) => page.locator('.skill-tip').filter({ hasText: s })
      const wait = (ms) => page.waitForTimeout(ms)
      const check = (ok, msg) => {
        if (!ok) throw Error(msg)
      }
      await wait(400)
      await key('b')
      await tip('蹲下').waitFor()
      await wait(400)
      await shot('estate-crouch')
      await key('Shift')
      await tip('蹲下').waitFor({ state: 'hidden' })
      const start = await pos()
      await key('8')
      await tip('自动奔跑').waitFor()
      await wait(500)
      await key('ArrowDown')
      await tip('自动奔跑').waitFor({ state: 'hidden' })
      const end = await pos()
      check(Math.hypot(start[0] - end[0], start[2] - end[2]) > 0.35, 'auto run')
      await key('v')
      await wait(430)
      const dodge = await pos()
      check(Math.hypot(dodge[0] - end[0], dodge[2] - end[2]) > 1, 'dodge displacement')
      console.log('MOVEMENT_OK', start, end, dodge)
      await key('x')
      await key('c')
      check(!(await page.locator('#gather').isVisible()), 'food opened gathering')
      await key('i')
      const slot = page.getByLabel('X 补给')
      await slot.selectOption('麦香面包')
      check((await page.getByLabel('C 补给').inputValue()) !== '麦香面包', 'duplicate food')
      await key('Escape')
      await key('i')
      check((await slot.inputValue()) === '麦香面包', 'food not saved')
      await key('i')
      await key('u')
      await page
        .locator('#supplies')
        .getByText(/选择可用的配方/)
        .waitFor()
      await key('Escape')
      await key('F11')
      const settings = page.locator('#estate-controls')
      await settings.getByRole('button', { name: /地图/ }).click()
      await key('BracketLeft')
      await settings.getByText('已保存').waitFor()
      await shot('estate-input')
      await key('Escape')
      await key('BracketLeft')
      await page.locator('#atlas').waitFor()
      await key('BracketLeft')
      await key('F11')
      await settings.getByText('恢复默认').click()
      await key('F11')
      await key('p')
      await page.locator('#overlay [role=dialog]').waitFor()
      await key('y')
      await page.locator('#overlay [role=dialog]').waitFor({ state: 'hidden' })
      console.log('REMAP_OK')
      await key('End')
      await wait(550)
      const { width, height } = await page.evaluate(() => ({ width: innerWidth, height: innerHeight }))
      await page.mouse.move(width / 2, height / 2)
      await page.mouse.down({ button: 'right' })
      await page.mouse.move(width / 2 + 170, height / 2 + 30, { steps: 6 })
      await page.mouse.up({ button: 'right' })
      await wait(300)
      check(!(await page.evaluate(() => !!document.pointerLockElement)), 'mouse lock stuck')
      check(!(await page.locator('#modal').isVisible()), 'right drag paused')
      await page.keyboard.down('w')
      await wait(550)
      await page.keyboard.up('w')
      const rotated = await pos()
      const dx = rotated[0] - start[0],
        dz = rotated[2] - start[2]
      check(
        Math.abs(dx * (end[2] - start[2]) - dz * (end[0] - start[0])) > 0.1,
        'drag did not change movement'
      )
      console.log('ORBIT_OK', rotated)
      await key('F1')
      await page.keyboard.down('r')
      await page.mouse.move(width * 0.37, height * 0.62)
      await tip('右键取消').waitFor({ timeout: 4000 })
      await shot('estate-preview')
      await page.mouse.click(width * 0.37, height * 0.62, { button: 'right' })
      await page.keyboard.up('r')
      await tip('右键取消').waitFor({ state: 'hidden' })
      await key('End')
      await wait(450)
      await key('m')
      await page.locator('#atlas nav').getByRole('button', { name: '城堡', exact: true }).click()
      await page.locator('#atlas .places button').filter({ hasText: '训练场' }).first().click()
      await page.click('#atlas .primary')
      await page.locator('#info').filter({ hasText: '修习点' }).waitFor()
      const lock = page.locator('.beast-health.locked')
      await key('Tab')
      await lock.waitFor()
      const chosen = await lock.innerText()
      await key('Tab')
      await lock.filter({ hasNotText: chosen }).waitFor()
      await key('Shift+Tab')
      await lock.filter({ hasText: chosen }).waitFor()
      await key('Escape')
      await lock.waitFor({ state: 'hidden' })
      check(!(await page.locator('#modal').isVisible()), 'unlock paused game')
      await key('End')
      await wait(450)
      console.log('CONTROLS_OK')
    }
    if (id === 'princess' && night) {
      await page.locator('#estate-clock').filter({ hasText: '夜晚' }).waitFor()
      await page.waitForTimeout(850)
      await shot('midnight')
      console.log('NIGHT_OK', await page.locator('#estate-clock').innerText())
    }
    if (id === 'princess' && checkTransit) {
      const press = (k) => page.keyboard.press(k)
      const click = (name) => page.getByRole('button', { name, exact: true }).click({ timeout: 8000 })
      const info = (text) => page.locator('#info').filter({ hasText: text }).waitFor({ timeout: 8500 })
      try {
        for (const [from, to, kind] of [
          ['暮色湖港', '湖心岛渡口', 'ferry'],
          ['群岛高索道', '晚晴礁岛', 'gondola'],
        ]) {
          await press('m')
          await click('公共交通')
          await page.locator('#atlas .places button').filter({ hasText: from }).first().click()
          await click('传送至此')
          await info('去往' + to)
          await page.waitForTimeout(650)
          await shot(kind + '-dock')
          await press('f')
          await info('直接抵达')
          await page.waitForTimeout(4250)
          await shot(kind)
          await press('f')
          await info('已抵达' + to)
          await page.waitForTimeout(700)
          await shot(kind + '-arrival')
          await press('f')
          await info('前往' + from)
          await page.waitForTimeout(2300)
          await press('f')
          await info('已抵达' + from)
          await press('End')
        }
        console.log('TRANSIT_OK')
      } catch (e) {
        await shot('miss-transit')
        console.log(
          'TRANSIT FAILED',
          await page.locator('#info').textContent(),
          await page.locator('#coords').textContent()
        )
        throw e
      }
    }
    if (id === 'princess' && checkGarage) {
      const press = (k) => page.keyboard.press(k)
      const click = (name) => page.getByRole('button', { name, exact: true }).click({ timeout: 5000 })
      try {
        await press('j')
        await click('湖岸环道')
        await click('前往跑车收藏馆')
        await click('传送至此')
        await page.waitForTimeout(1150)
        await shot('garage')
        await press('f')
        await click('海岬竞速卡丁车')
        await click('湖蓝')
        await click('上一圈影子车 · 开')
        await page.waitForTimeout(260)
        await shot('paint')
        await click('取车出库')
        await page
          .locator('.controls')
          .filter({ hasText: '刹车' })
          .waitFor({ state: 'attached', timeout: 4000 })
        await page.waitForTimeout(1200)
        await shot('kart')
        await page.keyboard.down('w')
        await page.keyboard.down('d')
        await page.waitForTimeout(770)
        await page.keyboard.up('d')
        await page.waitForTimeout(600)
        await page.keyboard.up('w')
        await shot('driving')
        await page.keyboard.down('Space')
        await page.waitForTimeout(850)
        await page.keyboard.up('Space')
        await press('f')
        await page
          .locator('.controls')
          .filter({ hasText: '跳跃' })
          .waitFor({ state: 'attached', timeout: 4200 })
        await press('End')
        const car = await page.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess.garage)
        if (car.selected !== 'sprint' || car.paints.sprint !== '#539baa' || car.ghost !== false)
          throw Error('Lost vehicle settings')
        console.log('GARAGE_OK')
      } catch (e) {
        await shot('miss-garage')
        console.log(
          'GARAGE FAILED',
          await page.locator('#info').textContent(),
          await page.locator('#coords').textContent()
        )
        throw e
      }
    }
    if (id === 'princess' && checkVisits) {
      if (desktop && !process.argv.includes('--fresh'))
        throw Error('Visiting tests require an isolated profile')
      const press = (k) => page.keyboard.press(k)
      const click = (name) => page.getByRole('button', { name, exact: true }).click()
      const info = (text) => page.locator('#info').filter({ hasText: text }).waitFor({ timeout: 8000 })
      async function jobs() {
        await press('l')
        await click('冒险委托')
        await page.locator('#commissions').waitFor()
      }
      async function track(name) {
        await click(name)
        await click('传送至此')
        await page.waitForTimeout(650)
      }
      try {
        await jobs()
        await shot('commissions')
        await track('追踪新伙伴')
        await info('喂栗子')
        await press('f')
        await jobs()
        await click('领取新伙伴')
        await page.locator('#commissions .paid').filter({ hasText: '新伙伴' }).waitFor()
        await track('追踪街坊来信')
        await info('推门进入')
        await shot('doorstep')
        await press('f')
        await info('靠近住户')
        await page.waitForTimeout(1250)
        await shot('home-visit')
        await page.keyboard.down('w')
        try {
          await info('交谈 · ')
        } finally {
          await page.keyboard.up('w')
        }
        await press('f')
        await page.getByText(/欢迎来到/).waitFor()
        await shot('visit-talk')
        await click('返回游戏')
        await page.keyboard.down('s')
        try {
          await info('推门回到街上')
        } finally {
          await page.keyboard.up('s')
        }
        await press('f')
        await info('推门进入')
        await page.waitForTimeout(800)
        await jobs()
        await track('追踪港城见闻')
        await info('旅商绫川')
        await page.waitForTimeout(1400)
        await shot('port-speaker')
        await press('f')
        await page.getByRole('dialog', { name: /旅商绫川/ }).waitFor()
        await click('返回游戏')
        const log = await page.evaluate(
          () => JSON.parse(localStorage['player.v1']).games.princess.commissions
        )
        if (
          !log.paid.feed ||
          Object.keys(log.visited).length !== 1 ||
          Object.keys(log.met).length !== 1 ||
          !log.contacts.harbor_staff_0
        )
          throw Error('Missing visit or reward')
        await jobs()
        await click('停止追踪')
        await press('m')
        await page.locator('#atlas input').fill('灯巷花店')
        await page.locator('#atlas .places button').filter({ hasText: '灯巷花店' }).click()
        await click('传送至此')
        await info('推门进入 · 灯巷花店')
        await press('f')
        await info('灯巷花店　靠近住户')
        await page.waitForTimeout(1200)
        await shot('flower-shop')
        await press('End')
        await info('推门进入')
        await press('End')
        console.log('VISITS_OK')
      } catch (e) {
        await shot('miss-visits')
        console.log(
          'VISITS FAILED',
          await page.locator('#info').textContent(),
          await page.locator('#coords').textContent()
        )
        throw e
      }
    }
    if (id === 'princess' && checkCourses) {
      const button = (name) => page.getByRole('button', { name, exact: typeof name === 'string' }).click()
      await page.keyboard.press('j')
      await button('庄园路线册')
      await button('切换路线与版本')
      await button(/石桥晨跑/)
      await shot('run-trial')
      await button('开始试跑')
      await page.keyboard.down('w')
      try {
        await page.waitForFunction(
          () => {
            const route = JSON.parse(localStorage['player.v1']).games.princess.riding.routes[0]
            return route.best > 0 && !route.trial
          },
          null,
          { timeout: 8000 }
        )
      } finally {
        await page.keyboard.up('w')
      }
      await page.keyboard.press('j')
      await button('庄园路线册')
      await page
        .getByRole('dialog')
        .getByText(/^石桥晨跑/)
        .waitFor()
      await shot('run-result')
      await button('切换路线与版本')
      await button(/风向旗与浅渡/)
      await button('返回游戏')
      console.log('COURSES_OK')
    }
    if (id === 'princess' && process.argv.includes('--courier')) {
      if (desktop && !process.argv.includes('--fresh'))
        throw Error('Courier tests require an isolated profile')
      const press = (k) => page.keyboard.press(k)
      const button = (name) => page.getByRole('button', { name, exact: true }).click()
      const book = async () => {
        await press('j')
        await button('管家的托运单')
      }
      const info = (text) => page.locator('#info').filter({ hasText: text }).waitFor({ timeout: 6500 })
      const hint = (text) =>
        page.locator('.controls').filter({ hasText: text }).waitFor({ state: 'attached', timeout: 3500 })
      const stage = async (expected) =>
        page.waitForFunction(
          (s) => {
            const c = JSON.parse(localStorage['player.v1']).games?.princess?.courier
            return c && (c.order?.stage ?? 'none') === s
          },
          expected,
          { timeout: 5000 }
        )
      const jump = async () => {
        await button('传送至此')
        await page.waitForTimeout(800)
      }
      try {
        for (const kind of ['瓷器', '鲜花']) {
          await book()
          await button('拜访管家安德')
          await jump()
          await info('安德')
          await page.locator('.estate-placard').filter({ hasText: '安德' }).waitFor({ timeout: 5000 })
          await page.waitForTimeout(1000)
          await shot('steward')
          await press('f')
          await button('接取' + kind + '托运')
          await stage('pickup')
          await jump()
          if (kind === '鲜花') {
            await press('f')
            await page.locator('#saddle').waitFor({ timeout: 4000 })
          }
          await press('f')
          await stage('loaded')
          await page.waitForTimeout(350)
          if (kind === '瓷器') {
            await hint('刹车')
            await page.keyboard.down('w')
            await page.waitForTimeout(1150)
            await page.keyboard.up('w')
            await press('Space')
          }
          await shot(kind === '瓷器' ? 'porcelain' : 'flowers')
          if (kind === '瓷器') {
            await page.waitForTimeout(1400)
            await press('f')
            await hint('跳跃')
            await press('f')
            await hint('刹车')
            await info('瓷器完好度')
          }
          await press('End')
          await stage('pickup')
          await book()
          await button('退回托运货物')
          await stage('none')
        }
        console.log('COURIER_OK')
      } catch (e) {
        await shot('miss-courier')
        console.log(
          'COURIER FAILED',
          await page.locator('#info').textContent(),
          await page.locator('#coords').textContent()
        )
        throw e
      }
    }
    if (id === 'princess' && process.argv.includes('--bells')) {
      if (desktop && !process.argv.includes('--fresh'))
        throw Error('Bell tests require an isolated profile')
      const key = (k) => page.keyboard.press(k)
      const button = (name) => page.getByRole('button', { name, exact: true }).click()
      const info = (text) => page.locator('#info').filter({ hasText: text }).waitFor({ timeout: 6000 })
      const locked = page.locator('.beast-health.locked span')
      async function play(name, expected) {
        for (let i = 0; i < 5; i++) {
          await key('Tab')
          await locked.waitFor({ timeout: 1800 })
          await page.waitForTimeout(90)
          if ((await locked.textContent()).trim() === name) {
            await key('e')
            await info(expected)
            return
          }
        }
        throw Error('Could not select ' + name)
      }
      try {
        for (const name of [
          '栗子的马术课',
          '庄园路线册',
          '野生动物摄影手记',
          '湖畔渔获手册',
          '古岩巨像 · 双符石',
        ]) {
          await key('j')
          await button(name)
          await page.getByRole('dialog', { name, exact: true }).waitFor()
          await button('返回游戏')
        }
        await key('j')
        await button('古岩巨像 · 双符石')
        await button('标记古岩营地')
        await page.locator('#atlas').waitFor()
        await key('m')
        await key('j')
        await page.locator('#outings').waitFor()
        await shot('outings')
        await button('钟声接力')
        await button('标记钟架')
        await button('传送至此')
        await info('钟声接力')
        await page.waitForTimeout(500)
        await shot('bells')
        await key('f')
        await button('单人练习')
        await key('F3')
        await info('选钟')
        await play('金钟', '金靶 1')
        await shot('bell-target')
        await play('靶盘 2', '中断')
        await key('j')
        await shot('bell-retry')
        await button('从中断的那一靶继续')
        await info('金靶 1')
        await play('靶盘 1', '青靶 2')
        await play('靶盘 2', '紫靶 3')
        await play('靶盘 3', '第 2 轮')
        await key('j')
        await button('敲响紫钟')
        await info('紫靶 1')
        await play('靶盘 3', '青靶 2')
        await play('靶盘 2', '金靶 3')
        await play('靶盘 1', '钟声合奏完成')
        await key('j')
        await page.getByText('6 / 6', { exact: true }).waitFor()
        await shot('bell-finish')
        if (
          (await page.evaluate(() => JSON.parse(localStorage['player.v1']).games?.princess?.bellBest)) !== 6
        )
          throw Error('bell streak not persisted')
        await button('返回游戏')
        await key('F1')
        await page.reload()
        await ready('lobby')
        const princess = page.locator('[data-id="princess"]')
        if (await princess.count()) await princess.click()
        await page.click('#play')
        await ready('princess')
        await key('l')
        await button('钟声接力')
        await page.getByText('6 / 6', { exact: true }).waitFor()
        await button('返回游戏')
        console.log('BELLS_OK')
      } catch (e) {
        await shot('miss-bell')
        console.log('bell state', await page.locator('#info').textContent(), await locked.allTextContents())
        throw e
      }
    }
    if (id === 'princess' && process.argv.includes('--photos')) {
      if (desktop && !process.argv.includes('--fresh'))
        throw Error('Photography uses an isolated --fresh profile')
      const press = (k) => page.keyboard.press(k)
      const button = (name) => page.getByRole('button', { name, exact: true }).click()
      const shotData = async () =>
        page.evaluate(() => JSON.parse(localStorage['player.v1']).games?.princess?.photos)
      await press('l')
      await button('野生动物摄影手记')
      await page.locator('#album').waitFor()
      const names = ['角鹿低头饮水', '溪蛇在暖石上晒背', '两只林狼在林间相遇']
      for (const [i, key] of ['drink', 'bask', 'greet'].entries()) {
        await page.locator('#album aside button').filter({ hasText: names[i] }).click()
        await button('标记观察地点')
        await button('传送至此')
        await page.waitForTimeout(700)
        await press('F4')
        await page.locator('#viewfinder').waitFor()
        console.log('photo', key, await page.locator('#coords').textContent())
        try {
          await page
            .locator('#viewfinder .ready b')
            .filter({ hasText: names[i] })
            .waitFor({ timeout: 13000 })
          await shot('photo-' + key)
          await page.mouse.click(660, 400)
          await page.waitForFunction(
            (k) => JSON.parse(localStorage['player.v1']).games?.princess?.photos?.album?.[k],
            key,
            { timeout: 5000 }
          )
        } catch (e) {
          await shot('miss-' + key)
          console.log('finder', await page.locator('#info').textContent())
          throw e
        }
        await press('l')
        const photo = page.locator('#album .paper img')
        await photo.waitFor()
        const ok = await photo.evaluate(async (img) => {
          await img.decode()
          const test = document.createElement('canvas')
          test.width = 32
          test.height = 18
          const ctx = test.getContext('2d')
          ctx.drawImage(img, 0, 0, 32, 18)
          return (
            img.naturalWidth === 512 &&
            img.naturalHeight === 288 &&
            new Set(new Uint32Array(ctx.getImageData(0, 0, 32, 18).data.buffer)).size > 25
          )
        })
        if (!ok) throw Error('empty print ' + key)
        await button('挂进我的书房')
        await page.getByText('已挂入书房', { exact: true }).waitFor()
        await shot('album-' + key)
        if ((await shotData()).frame.subject !== key) throw Error('wrong print')
      }
      await page.reload()
      await ready('lobby')
      const game = page.locator('[data-id="princess"]')
      if (await game.count()) await game.click()
      await page.click('#play')
      await ready('princess')
      await press('l')
      await button('野生动物摄影手记')
      await page.locator('#album .hanging img').waitFor()
      await button('前往书房')
      await page.waitForTimeout(600)
      await press('F7')
      await page.waitForTimeout(300)
      await shot('study')
      await press('f')
      await page.locator('#album .paper img').waitFor()
      const data = await shotData()
      const { decodeLegacy, files } = await import('@niumaverse/games/princess/shared/legacy.mjs')
      const legacy = decodeLegacy(files[0], {
        format: 'morph-space',
        version: 3,
        items: {},
        settings: {
          wildlife_album: data.album,
          study_photo: { ...data.frame, photographer: 'private', crew: ['private'] },
        },
      })
      if (
        Object.keys(legacy.photos?.album ?? {}).length !== 3 ||
        legacy.photos?.frame?.jpeg !== data.frame.jpeg ||
        legacy.photos.frame.photographer ||
        legacy.photos.frame.crew
      )
        throw Error('legacy photo import failed')
      if (Object.keys(data.album).length !== 3 || data.frame.jpeg !== data.album.greet.jpeg)
        throw Error('album not restored')
      await button('返回游戏')
      await press('F7')
      await press('End')
      console.log('PHOTOS_OK')
    }
    if (id === 'princess' && checkFishing) {
      async function choose(name, key = '9') {
        await page.keyboard.press(key)
        await page.getByRole('button', { name, exact: true }).click()
        await page.locator('#overlay [role=dialog]').waitFor({ state: 'hidden' })
      }
      for (const [i, site] of ['游艇码头', '河谷石桥'].entries()) {
        await choose('前往' + site)
        await page.waitForTimeout(780)
        console.log('fishing', site, await page.locator('#coords').innerText())
        await choose(i ? '向右侧水纹抛竿' : '向左侧水纹抛竿', 'f')
        await page.waitForTimeout(480)
        await page.locator('#angling').waitFor()
        await shot('cast-' + i)
        await page.waitForFunction(() => document.getElementById('info').innerText.includes('咬钩'))
        await page.mouse.move(390, 265)
        await page.mouse.down()
        await page.locator('#angling i').first().waitFor()
        let held = true,
          captured = false,
          done = false
        try {
          for (let j = 0; j < 490; j++) {
            const info = await page.locator('#info').innerText()
            if (info.includes('记入渔获')) {
              done = true
              break
            }
            if (/挣脱|松口|未能/.test(info)) throw Error(info)
            const meter = await page.locator('#angling').allInnerTexts()
            const tension = Number(meter.join('').match(/张力 (\d+)%/)?.[1])
            if (held && tension > 62) {
              await page.mouse.up()
              held = false
              if (!captured) {
                captured = true
                await shot('reel-' + i)
              }
            } else if (!held && tension < 32) {
              await page.mouse.down()
              held = true
            }
            await page.waitForTimeout(65)
          }
        } finally {
          await page.mouse.up()
        }
        if (!done) throw Error('reel timeout: ' + (await page.locator('#info').innerText()))
      }
      await choose('养入最长的红斑溪鳟')
      await choose('前往客厅水族缸')
      await page.waitForTimeout(800)
      await page.keyboard.press('F7')
      await page.waitForTimeout(350)
      await shot('tank')
      await page.keyboard.press('F7')
      await page.keyboard.press('f')
      await page
        .getByText(/红斑溪鳟.*河谷石桥/)
        .first()
        .waitFor()
      await shot('fishing')
      await page.getByRole('button', { name: '养入最长的金鳍湖鲫' }).click()
      const data = await page.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess.fishing)
      if (data.shown.species !== 0 || data.log[0].count !== 1 || data.log[1].count !== 1)
        throw Error(JSON.stringify(data))
      await page.keyboard.press('End')
      console.log('FISHING_OK')
    }
    if (id === 'princess' && checkRiding) {
      const press = (key) => page.keyboard.press(key)
      const choose = async (name) => {
        await press('k')
        await page.getByRole('button', { name, exact: true }).click()
        await page.locator('#overlay [role=dialog]').waitFor({ state: 'hidden' })
      }
      const flag = (key) =>
        page.waitForFunction((k) => JSON.parse(localStorage['player.v1']).games.princess?.riding?.[k], key)
      await choose('前往马场')
      await page.waitForTimeout(500)
      await choose('练习听哨归来')
      await page.keyboard.down('s')
      await page.waitForFunction(
        () => Number(document.getElementById('coords').textContent.split('/')[2]) > -35
      )
      await page.keyboard.up('s')
      await press('F6')
      await flag('recall')
      await shot('horse-arrived')
      await press('f')
      await flag('ridden')
      await page.locator('#saddle').waitFor()
      await page.waitForTimeout(600)
      await shot('horse')
      await page.keyboard.down('Shift')
      await page.keyboard.down('d')
      await page.waitForTimeout(600)
      await page.keyboard.up('d')
      await page.keyboard.up('Shift')
      await page.waitForTimeout(680)
      await shot('horse-side')
      await press('j')
      await page.getByRole('button', { name: '标记起点' }).click()
      await page.waitForFunction(() => document.getElementById('info').textContent.includes('马场北口'))
      await shot('horse-course')
      await press('j')
      await page.getByRole('button', { name: '取消起点标记' }).click()
      await choose('换回酒红马毯')
      await page.waitForFunction(
        () => JSON.parse(localStorage['player.v1']).games.princess.riding.tiger === false
      )
      await page.keyboard.down('Shift')
      await page.keyboard.down('d')
      await page.waitForTimeout(550)
      const y = await page.evaluate(() =>
        Number(document.getElementById('coords').textContent.split('/')[1])
      )
      await press('Space')
      await page.waitForFunction(
        (base) => Number(document.getElementById('coords').textContent.split('/')[1]) > base + 0.7,
        y,
        { timeout: 4000 }
      )
      await shot('horse-jump')
      await page.keyboard.up('d')
      await page.keyboard.up('Shift')
      await page.waitForTimeout(1250)
      await press('f')
      await page.locator('#combat .skill-row').waitFor()
      await press('End')
      await page.waitForTimeout(500)
      console.log('RIDING_OK')
    }
    if (id === 'tanks') {
      await page.keyboard.press('Space')
      await page.locator('#info').filter({ hasText: '装填' }).waitFor()
      await page.keyboard.press('v')
      await shot('tanks-scope')
      await page.keyboard.press('v')
    }
    if (id === 'shooter') {
      await page.keyboard.press('g')
      await page.waitForFunction(() => document.getElementById('info')?.textContent.includes('/8'))
      await page.waitForTimeout(1400)
      await shot('ruin-wave')
      console.log('HORDE_OK')
    }
    if (id === 'princess') {
      if (checkSkills) {
        const tap = (k) => page.keyboard.press(k)
        const click = (label) => page.locator('#loadout button').filter({ hasText: label }).first().click()
        const shown = (name) => page.locator('#combat .skill-info').filter({ hasText: name }).waitFor()
        await shown('玫瑰长剑')
        await tap('o')
        await page.getByLabel('戒指', { exact: true }).selectOption('dawn_ring')
        await page.getByLabel('上衣', { exact: true }).selectOption('stone_top')
        await page.getByLabel('裤子', { exact: true }).selectOption('light_pants')
        await shot('attributes')
        await click('出战宠物')
        await page.locator('[data-pet=star_moth]').click()
        await click('仅跟随')
        await shot('pets')
        await click('返回游戏')
        await page.waitForTimeout(650)
        await page.locator('#combat .follower').filter({ hasText: '星斑蛾' }).waitFor()
        await shot('star-moth')
        await tap('o')
        await click('出战宠物')
        await page.locator('[data-pet=river_kingfisher]').click()
        await click('自动协战')
        await click('武器库')
        await click('强化')
        await click('精炼')
        await click('湖青')
        await shot('armory')
        await click('返回游戏')
        await page.locator('#combat .follower').filter({ hasText: '碧羽翠鸟' }).waitFor()
        await tap('h')
        await page.locator('.kit-keys button').nth(4).click()
        await page.locator('.kit-skills button').filter({ hasText: '星盾' }).click()
        await shot('skills')
        await click('返回游戏')
        const state = await page.evaluate(() => JSON.parse(localStorage['player.v1']).games.princess)
        if (state.combat.pet !== 'river_kingfisher' || !state.combat.assist)
          throw Error('pet selection failed')
        if (
          state.credits !== 22 ||
          state.crystals !== 13 ||
          state.combat.arms[0].finish !== 'lake' ||
          state.combat.gear.ring !== 'dawn_ring' ||
          state.combat.order[4] !== 7
        )
          throw Error('combat profile rollback')
        await page.locator('#combat').getByRole('button', { name: '星盾', exact: true }).click()
        await page.locator('.skill-tip').filter({ hasText: '守护' }).waitFor()
        await page.keyboard.down('r')
        await page.locator('.skill-tip').filter({ hasText: '松开释放' }).waitFor()
        await shot('fan')
        await page.keyboard.up('r')
        await page.locator('.skill-row>button:nth-child(2)[data-ready=false]').waitFor()
        await tap('q')
        await shown('流萤法杖')
        await page.waitForTimeout(350)
        await shot('staff')
        await tap('r')
        await page.locator('.skill-row>button:nth-child(2)[data-ready=false]').waitFor()
        await tap('F3')
        await shown('湖光长弓')
        await page.waitForTimeout(450)
        await tap('e')
        await page.locator('.skill-row>button:first-child[data-ready=false]').waitFor()
        await shot('bow')
        await tap('F1')
        await shown('玫瑰长剑')
        const beforeDodge = (await page.locator('#coords').innerText()).split('/').map(Number)
        await tap('w')
        await tap('w')
        await page.waitForFunction(([x, , z]) => {
          const pos = document.querySelector('#coords').textContent.split('/').map(Number)
          return Math.hypot(pos[0] - x, pos[2] - z) > 2
        }, beforeDodge)
        await tap('End')
        await tap('m')
        await page.locator('#atlas nav').getByRole('button', { name: '城堡', exact: true }).click()
        await page.locator('#atlas .places button').filter({ hasText: '训练场' }).first().click()
        await page.locator('#atlas .primary').click()
        await page.locator('#info').filter({ hasText: '修习点' }).waitFor()
        await tap('F2')
        await shown('流萤法杖')
        await tap('Tab')
        await page.locator('.beast-health.locked').filter({ hasText: '靶盘' }).waitFor()
        await shot('practice')
        await tap('e')
        await page.waitForFunction(
          () => JSON.parse(localStorage['player.v1']).games.princess.credits === 23
        )
        await tap('End')
        console.log('SKILLS_OK')
      }
      if (checkHome || checkQuarry) {
        const key = (k) => page.keyboard.press(k)
        const click = (parent, label) =>
          page.locator(parent).getByRole('button', { name: label, exact: true }).click()
        const saved = async (n) =>
          page.waitForFunction(
            (n) => JSON.parse(localStorage['player.v1']).games.princess.home.length === n,
            n
          )
        const valid = () =>
          page.waitForFunction(() => document.querySelector('#info').textContent.includes('F 确认'))
        const travelTo = async (name) => {
          await key('m')
          await click('#atlas nav', '城堡')
          await page.locator('#atlas .places button').filter({ hasText: name }).first().click()
          await page.locator('#atlas .primary').click()
          await page.locator('#atlas').waitFor({ state: 'hidden' })
          await page.waitForTimeout(850)
        }
        if (checkQuarry) {
          await travelTo('湖畔草地')
          await key('F8')
          await key('2')
          await page.locator('#gather [data-selected=true]').filter({ hasText: '木镐' }).waitFor()
          await page.waitForTimeout(400)
          await shot('quarry')
          const before = await page.evaluate(() => localStorage['player.v1'])
          const center = await page.locator('#game').boundingBox()
          await page.mouse.click(center.width / 2, center.height / 2)
          await page.waitForFunction(
            () => JSON.parse(localStorage['player.v1']).games.princess.earth.drops.length > 0
          )
          await page.waitForTimeout(270)
          await shot('quarry-dig')
          await key('f')
          await page.waitForFunction(
            () => JSON.parse(localStorage['player.v1']).games.princess.earth.drops.length === 0
          )
          await key('7')
          await page.mouse.down({ button: 'right' })
          await page.mouse.up({ button: 'right' })
          await page.waitForFunction(() =>
            Object.values(JSON.parse(localStorage['player.v1']).games.princess.earth.cells).includes('wood')
          )
          await page.waitForTimeout(400)
          await shot('quarry-build')
          await key('i')
          await click('#supplies', '快捷栏')
          await page.locator('#assign .tool-slots button').first().click()
          await page.click('[data-material=plank]')
          await page.locator('#assign [role=status]').filter({ hasText: '木板' }).waitFor()
          await shot('quarry-slots')
          const reload = async () => {
            await page.reload()
            await ready('lobby')
            if (await btn.count()) await btn.click()
            await page.click('#play')
            await ready('princess')
          }
          await reload()
          await travelTo('湖畔草地')
          await key('F8')
          await page.locator('#gather [data-selected=true]').filter({ hasText: '木板' }).waitFor()
          await page.locator('#info').filter({ hasText: '木材' }).waitFor()
          await shot('quarry-reloaded')
          await key('8')
          await page.mouse.click(center.width / 2, center.height / 2, { button: 'right' })
          await page.waitForFunction(() =>
            Object.values(JSON.parse(localStorage['player.v1']).games.princess.earth.cells).includes(
              'torch'
            )
          )
          await page.waitForTimeout(500)
          await shot('quarry-light')
          console.log('QUARRY_OK')
          await key('F8')
          await key('End')
          if (checkHome) {
            await page.evaluate((value) => {
              localStorage['player.v1'] = value
            }, before)
            await reload()
          }
        }
        if (checkHome) {
          await key('F9')
          await page.locator('#home').waitFor()
          await shot('home')
          await page.click('[data-piece-id=estate_sage_settee]')
          await valid()
          await key('r')
          await shot('home-preview')
          await key('f')
          await saved(1)
          await key('F9')
          await click('#home', '附近物品')
          await click('#home', '移动')
          await key('r')
          await valid()
          await key('f')
          await key('F9')
          await click('#home', '附近物品')
          await click('#home', '收回')
          await saved(0)
          await key('F9')
          await click('#home', '撤销布置')
          await saved(1)
          await travelTo('城门果林')
          await shot('orchard')
          await key('f')
          await page.waitForFunction(
            () => JSON.parse(localStorage['player.v1']).games.princess.trees?.removed['oak:-14200:18000']
          )
          await travelTo('水果店')
          await shot('courtyard')
          await key('f')
          await click('#market', '出售')
          await page.locator('#market button').filter({ hasText: '木材' }).click()
          await click('#market', '购买')
          await page.locator('#market button').filter({ hasText: '麦种' }).click()
          await page.locator('#market [role=status]').filter({ hasText: '已购买麦种' }).waitFor()
          await shot('market')
          await click('#market', '返回游戏')
          await travelTo('湖畔草地')
          let placed = 1
          for (const [name, turns] of [
            ['floor', 0],
            ['entrance', 0],
            ['window', 1],
            ['wall', 2],
            ['roof', 0],
          ]) {
            await key('F9')
            await click('#home', '房屋与农场')
            await page.click('[data-piece-id=' + name + ']')
            for (let i = 0; i < turns; i++) await key('r')
            await valid()
            await key('f')
            await saved(++placed)
          }
          await page.waitForTimeout(500)
          await shot('house')
          while (placed > 1) {
            await key('F9')
            await click('#home', '撤销布置')
            await saved(--placed)
          }
          await key('F9')
          await click('#home', '房屋与农场')
          await page.click('[data-piece-id=garden]')
          await valid()
          await key('f')
          await saved(2)
          await key('f')
          await page.waitForFunction(
            () => JSON.parse(localStorage['player.v1']).games.princess.home[1].ready > 0
          )
          await shot('garden')
          await page.reload()
          await ready('lobby')
          if (await btn.count()) await btn.click()
          await page.click('#play')
          await ready('princess')
          await travelTo('湖畔草地')
          await key('F9')
          await click('#home', '附近物品')
          await page.locator('#home .local-row').filter({ hasText: '菜畦' }).waitFor()
          await click('#home', '返回游戏')
          console.log('HOME_OK')
          await key('End')
        }
      }
      await page.keyboard.press('l')
      await page.locator('#overlay [role=dialog]').waitFor()
      await shot('journal')
      if (process.argv.includes('--guide')) {
        await page.getByRole('button', { name: '猎场图鉴' }).click()
        const guide = page.locator('#bestiary')
        await guide.locator('[data-kind="7"]').click()
        await guide.locator('[data-ready=true]').waitFor()
        await guide.getByText('移动', { exact: true }).click()
        await page.waitForTimeout(560)
        await shot('guide')
        const seen = new Set()
        for (const [i, tab] of (await guide.locator('nav button').all()).entries()) {
          await tab.click()
          await guide.locator('[data-ready=true]').waitFor()
          for (const k of await guide
            .locator('[data-kind]')
            .evaluateAll((nodes) => nodes.map((n) => n.dataset.kind)))
            seen.add(k)
          if (i === 4) await shot('guide-run')
        }
        if (seen.size !== 84) throw Error('incomplete bestiary ' + seen.size)
        await guide.locator('nav button').first().click()
        await guide.locator('[data-kind="7"]').click()
        await guide.locator('.primary').click()
        await page.locator('#atlas .places button.active').filter({ hasText: '白石崖白虎' }).waitFor()
        await page.keyboard.press('m')
        await page.keyboard.press('l')
        console.log('GUIDE_OK', seen.size)
      }
      await page.getByText('返回游戏', { exact: true }).click()
      await page.keyboard.press('m')
      await page.locator('#atlas .places button').filter({ hasText: '风铃营地' }).click()
      await page.getByText('传送至此', { exact: true }).click()
      await page.locator('#atlas').waitFor({ state: 'hidden' })
      await page.waitForTimeout(450)
      await page.keyboard.press('f')
      await page.waitForTimeout(300)
      const count = await page.evaluate(
        () => Object.keys(JSON.parse(localStorage.getItem('player.v1')).games.princess.camps).length
      )
      if (!count) errors.push('camp missing')
      if (process.argv.includes('--atlas')) {
        async function visit(category, place, id, immediately = false) {
          await page.keyboard.press('m')
          await page.locator('#atlas nav').getByText(category, { exact: true }).click()
          await page.locator('#atlas .places button').filter({ hasText: place }).first().click()
          await page.locator('#atlas .primary').click()
          await page.locator('#atlas').waitFor({ state: 'hidden' })
          if (immediately) return
          await page.waitForTimeout(1300)
          console.log(
            'visit',
            category,
            place,
            await page.locator('#coords').innerText(),
            await page.locator('#info').innerText()
          )
          await shot('atlas-' + id)
        }
        if (process.argv.includes('--guide')) {
          await page.keyboard.press('6')
          await visit('追踪', '角鹿', 'herd')
          console.log('TRAIL_OK')
        }
        await visit('宝箱', '遗落小宝箱·01', 'cache')
        await page.keyboard.press('f')
        await page.waitForFunction(
          () => JSON.parse(localStorage['player.v1']).games.princess.opened.road_cache_00
        )
        await visit('采集', '野生草药', 'herb')
        await page.keyboard.press('f')
        await page.waitForFunction(
          () => Object.keys(JSON.parse(localStorage['player.v1']).games.princess.collected).length > 0
        )
        await visit('世界首领', '白石崖白虎', 'tiger', process.argv.includes('--threats'))
        if (process.argv.includes('--threats')) {
          const phase = async (name, id) => {
            const label = page.locator('.beast-health b').filter({ hasText: name }).first()
            await label.waitFor({ timeout: 18000 })
            console.log('THREAT_OK', await label.innerText())
            await shot('threat-' + id)
          }
          await phase('伏身蓄势', 'tiger')
          await phase('再扑', 'double')
          await phase('破绽', 'exposed')
          await visit('营地', '风铃营地', 'rest')
          await page.keyboard.press('f')
          await visit('世界首领', '云海青龙', 'dragon', true)
          await phase('云雷落阵', 'storm')
        }
        await visit('村庄', '', 'village')
        await visit('地标', '风铃草坡', 'west')
      }
      await page.keyboard.press('i')
      await page.locator('#supplies').waitFor()
      await page.getByRole('button', { name: '配方', exact: true }).click()
      await page.locator('#supplies button.line').first().waitFor()
      await page.keyboard.press('Escape')
      await page.keyboard.press('End')
      await page.waitForTimeout(500)
      if (checkVault) {
        for (const [i, name] of ['苔光遗庭', '霜羽石窟', '熔星神殿'].entries()) {
          await page.keyboard.press('l')
          await page.getByRole('button', { name: '满级副本' }).click()
          await page.getByRole('button', { name: new RegExp(name) }).click()
          await page.waitForFunction(
            () => Number(document.querySelector('#coords').textContent.split('/')[1]) < -355
          )
          await page.waitForFunction(() => document.querySelector('#info').textContent.includes('剩余'))
          await page.keyboard.press('F3')
          await page.keyboard.press('Tab')
          await page.locator('.beast-health.locked').waitFor()
          await shot('vault-' + i)
          await page.keyboard.press('e')
          await page.waitForFunction(() => !document.querySelector('.beast-health.locked'))
          await page.keyboard.press('Shift+Tab')
          await page.locator('.beast-health.locked').waitFor()
          await page.keyboard.press('l')
          await page.waitForFunction(
            () => Number(document.querySelector('#coords').textContent.split('/')[1]) > 0
          )
          await page.waitForTimeout(400)
        }
        console.log('VAULT_OK')
      }
    }
    const before = await page.locator('#coords').innerText()
    if (id === 'defense') {
      for (const key of ['1', '2', '3', 'e']) await page.keyboard.press(key)
      await page.locator('#overlay [role=dialog]').waitFor()
      await page.keyboard.press('Escape')
      await page.keyboard.press('g')
      await page.keyboard.press('q')
      await page.waitForFunction(() => document.getElementById('info')?.textContent.includes('倍速'))
    }
    const forward = id === 'fogharbor' ? 'ArrowUp' : 'w'
    await page.keyboard.down(forward)
    await page.waitForTimeout(1200)
    await page.keyboard.up(forward)
    await shot(id + '-walk')
    const after = await page.locator('#coords').innerText()
    console.log('walk', before, '=>', after)
    const coord = (s) => s.split('/').map(Number)
    if (Math.hypot(...[0, 2].map((i) => coord(before)[i] - coord(after)[i])) < 0.6)
      errors.push(id + ' cannot walk')
    if (id === 'fogharbor') {
      await page.keyboard.press('g')
      if (!(await page.locator('#rain').isHidden())) errors.push('rain switch failed')
      await page.keyboard.press('g')
      await page.keyboard.press('Space')
      await page.waitForTimeout(280)
      const height = coord(await page.locator('#coords').innerText())[1]
      if (height < coord(after)[1] + 0.28) errors.push('jump failed')
      await page.waitForTimeout(600)
    }
    if (id === 'fogharbor') await page.keyboard.press('e')
    if (id === 'princess') await page.keyboard.press('Escape')
    else await page.click('#pause')
    await page.getByText('返回大厅', { exact: true }).click()
    await page.waitForSelector('body[data-scene=lobby]', { state: 'attached' })
    if (id === 'princess' && process.argv.includes('--hud')) {
      if ((await page.locator('#estate-hud').count()) || !(await page.locator('#hud > .stats').count()))
        throw Error('Estate HUD did not unmount')
      await page.click('#wardrobe')
      await page.locator('.options button.pick').filter({ hasText: '晴空漫步' }).waitFor()
      await page.click('#library')
      console.log('HUD_LOBBY_OK')
    }
  }
  if (errors.length) throw Error(errors.join(' | '))
  console.log('SCENES_OK')
} finally {
  await app?.close()
  server?.stop()
}
