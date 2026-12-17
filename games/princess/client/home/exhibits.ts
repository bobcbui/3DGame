import { importCatch } from '../../shared/angling/catch.mjs'
import { validPrint, themes, jpegLimit, regions } from '../../shared/wildlife/album.mjs'

type Fish = { species: number; length: number; site: string; catcher?: string }
type Theme = keyof typeof regions
type Print = { subject: Theme; jpeg: string; region: string }
type World = {
  progress: { fishing?: { shown?: Fish }; photos?: { frame?: Print } }
  angling: { display: (row?: Fish) => void }
  photos: { show: (row?: Print) => void }
}
type Room = {
  self: number
  hosting: boolean
  broadcast: (msg: object) => void
  request: (msg: object) => void
}
type Listing = {
  exhibit: 'listing'
  version: number
  fish: Fish | null
  subject: Theme | null
  size: number
}
type Page = { exhibit: 'page'; version: number; to: number; offset: number; data: string }
type Request = { exhibit: 'read'; version: number; offset: number }

// The bridge caps a packet at 64 KiB. Guests request one piece at a time
// and never pass partial or superseded JPEG data to the texture loader.
const chunk = 32768
function specimen(row?: Fish | null) {
  if (!row) return
  const fish = importCatch({ aquarium_fish: row })?.shown
  if (!fish) return
  return typeof row.catcher === 'string' && row.catcher.length <= 48
    ? { ...fish, catcher: row.catcher }
    : fish
}
export function exhibits(w: World, room: Room, clock = () => performance.now()) {
  const visiting = !room.hosting
  let shown: Fish | undefined, frame: Print | undefined, listing: Listing | undefined
  let bytes = '',
    retry = 0,
    version = 0,
    failures = 0
  const fishListeners = new Set<() => void>()
  const listeners = new Set<(row?: Print) => void>()
  function hang(row?: Print) {
    frame = row
    w.photos.show(row)
    for (const notify of listeners) notify(row)
  }
  function publish() {
    if (visiting) return
    const row = w.progress.photos?.frame
    const print = row && themes.includes(row.subject) && validPrint(row.jpeg) ? row : undefined
    bytes = print?.jpeg ?? ''
    listing = {
      exhibit: 'listing',
      version: ++version,
      subject: print?.subject ?? null,
      size: bytes.length,
      fish: specimen(w.progress.fishing?.shown) ?? null,
    }
    room.broadcast(listing)
  }
  function request(id: number, msg: Request) {
    if (visiting || msg.exhibit !== 'read') return
    if (!listing) return publish()
    const { offset } = msg
    if (msg.version !== listing.version) return room.broadcast(listing)
    if (!Number.isSafeInteger(offset) || offset < 0 || offset >= bytes.length || offset % chunk !== 0)
      return
    room.broadcast({ exhibit: 'page', version, to: id, offset, data: bytes.slice(offset, offset + chunk) })
  }
  function apply(msg: Listing | Page) {
    if (!visiting || !Number.isSafeInteger(msg.version)) return
    if (msg.exhibit === 'listing') {
      const { size, subject } = msg
      if (
        msg.version <= version ||
        !Number.isSafeInteger(size) ||
        size < 0 ||
        size > jpegLimit ||
        (size === 0 ? subject !== null : !subject || !themes.includes(subject))
      )
        return
      const fish = specimen(msg.fish)
      if (msg.fish !== null && !fish) return
      listing = msg
      version = msg.version
      bytes = ''
      failures = retry = 0
      shown = fish
      w.angling.display(shown)
      for (const notify of fishListeners) notify()
      if (!size) hang()
      return
    }
    if (
      msg.exhibit !== 'page' ||
      msg.to !== room.self ||
      !listing?.subject ||
      msg.version !== version ||
      msg.offset !== bytes.length ||
      typeof msg.data !== 'string' ||
      !msg.data.length ||
      msg.data.length !== Math.min(chunk, listing.size - bytes.length) ||
      !/^[a-zA-Z0-9+/=]+$/.test(msg.data)
    )
      return
    retry = failures = 0
    bytes += msg.data
    if (bytes.length !== listing.size) return
    const subject = listing.subject
    if (validPrint(bytes)) hang({ subject, region: regions[subject], jpeg: bytes })
    else hang()
  }
  function sync() {
    if (!visiting || listing?.size === bytes.length || clock() < retry || failures >= 5) return
    retry = clock() + 1500
    failures++
    room.request({ exhibit: 'read', version, offset: bytes.length })
  }
  if (visiting) {
    w.angling.display()
    hang()
  }
  return {
    visiting,
    apply,
    request,
    sync,
    publish,
    watchFish(fn: () => void) {
      fishListeners.add(fn)
      return () => {
        fishListeners.delete(fn)
      }
    },
    get fish() {
      return shown
    },
    get photo() {
      return frame
    },
    subscribe(fn: (row?: Print) => void) {
      listeners.add(fn)
      fn(frame)
      return () => {
        listeners.delete(fn)
      }
    },
    dispose() {
      if (visiting) {
        w.angling.display(w.progress.fishing?.shown)
        hang(w.progress.photos?.frame)
      }
      fishListeners.clear()
      listeners.clear()
      bytes = ''
    },
  }
}
