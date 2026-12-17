import { archive } from '@niumaverse/engine/assets/assets.js'
import { decodeMotion } from '@niumaverse/engine/animation/motion.js'

// One pair of static, vehicle-local poses per cockpit. Keep the actor's
// physics origin on the vehicle, including when the aircraft banks.
export async function seats() {
  const bank = await archive('rigs/seats.rig')
  const clips = new Map()
  return function sit(actor, vehicle, passenger, dt) {
    const kind = vehicle.userData.vehicle
    const frame = (kind === 'plane' ? 4 : kind === 'boat' ? 2 : 0) + Number(passenger)
    if (!clips.has(actor.bank))
      clips.set(actor.bank, decodeMotion({ meta: bank.meta[actor.bank], read: bank.read }, actor, 'ride'))
    actor.group.position.copy(vehicle.position)
    actor.group.quaternion.copy(vehicle.quaternion)
    actor.group.rotateY(Math.PI)
    actor.ride(clips.get(actor.bank), dt, frame / 5, 0)
  }
}
