const { contextBridge, ipcRenderer } = require('electron')
function bridge(channel) {
  return {
    remote: process.argv.includes('--online-game'),
    write: (msg) => ipcRenderer.send('room:write', msg),
    listen: (fn) => {
      const onMessage = (_, event) => fn(event)
      ipcRenderer.on(channel, onMessage)
      return () => ipcRenderer.removeListener(channel, onMessage)
    },
  }
}
contextBridge.exposeInMainWorld('roomLink', bridge('room:event'))
contextBridge.exposeInMainWorld('gameLink', bridge('game:event'))
