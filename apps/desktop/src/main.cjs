const { app, protocol, BrowserWindow, net, ipcMain } = require('electron')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { backend } = require('./backend.cjs')
const root = path.resolve(__dirname, app.isPackaged ? 'web' : '../../../build/web')
protocol.registerSchemesAsPrivileged([
  {
    scheme: 'niumaverse',
    privileges: {
      standard: true,
      secure: true,
      supportFetchAPI: true,
      corsEnabled: true,
    },
  },
])
app.whenReady().then(() => {
  protocol.handle('niumaverse', async (request) => {
    const url = new URL(request.url)
    const file = path.resolve(
      root,
      '.' + decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname)
    )
    if (url.host !== 'game' || !file.startsWith(root + path.sep)) return new Response('', { status: 403 })
    if (url.pathname === '/legacy-character.json' || url.pathname === '/legacy-progress.json') {
      const source = path.join(
        app.getPath('appData'),
        'Godot',
        'app_userdata',
        'MORPH · 二次元角色工坊',
        'character.json'
      )
      if (url.pathname === '/legacy-progress.json')
        return Response.json(await require('./progress.cjs').readProgress(path.dirname(source)))
      try {
        const { format, version, character, appearances } = JSON.parse(
          await require('node:fs/promises').readFile(source, 'utf8')
        )
        if (format === 'morph-character') return Response.json({ format, version, character, appearances })
      } catch {}
      return Response.json(null)
    }
    return net.fetch(pathToFileURL(file).href)
  })
  const win = new BrowserWindow({
    width: 1440,
    height: 920,
    minWidth: 880,
    minHeight: 560,
    backgroundColor: '#081025',
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      additionalArguments: process.env.NIUMA_SERVER ? ['--online-game'] : [],
      sandbox: true,
      contextIsolation: true,
      nodeIntegration: false,
    },
  })
  const service = backend(app, win)
  ipcMain.on('room:write', service.write)
  win.webContents.on('did-start-navigation', service.disconnect)
  win.webContents.on('render-process-gone', service.disconnect)
  win.on('closed', () => {
    ipcMain.off('room:write', service.write)
    service.close()
  })
  win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
  win.webContents.on('will-navigate', (event) => event.preventDefault())
  win.loadURL('niumaverse://game/')
})
app.on('window-all-closed', () => app.quit())
