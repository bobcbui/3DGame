// Shared by the browser transport, the loopback bridge and the native room endpoint.
const limit = 64 * 1024
module.exports = {
  bridgePath: '/local-room',
  limit,
  maxBuffered: 4 * limit,
}
