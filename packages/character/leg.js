import { Matrix4, Quaternion, Vector3 } from 'three/webgpu'

const rotation = new Matrix4(),
  q = new Quaternion()
const thigh = new Vector3(),
  shin = new Vector3(),
  knee = new Vector3()
const top = new Vector3(),
  end = new Vector3(),
  axis = new Vector3(),
  pole = new Vector3()

function segment(bone, old, from, to) {
  q.setFromUnitVectors(old.normalize(), axis.subVectors(to, from).normalize())
  bone.matrix.premultiply(rotation.makeRotationFromQuaternion(q)).setPosition(from)
}

// Studio bones have absolute transforms. Solve the knee between the new endpoints,
// then rotate each segment independently without scaling the leg or the shoe.
export function bendLeg(leg, hipOffset, footOffset) {
  const [upper, lower, foot] = leg
  top.setFromMatrixPosition(upper.matrix)
  knee.setFromMatrixPosition(lower.matrix)
  end.setFromMatrixPosition(foot.matrix)
  const l1 = thigh.subVectors(knee, top).length()
  const l2 = shin.subVectors(end, knee).length()
  if (hipOffset) top.add(hipOffset)
  pole.set(0, 0, -1)
  if (footOffset) {
    // Preserve the authored knee plane, including the small outward turn of each leg.
    axis.subVectors(end, top).normalize()
    pole.copy(thigh).addScaledVector(axis, -thigh.dot(axis))
    if (pole.z > -0.005) pole.set(0, 0, -1)
    end.add(footOffset)
    const reach = (l1 + l2) * 0.999
    const horizontalSq = (end.x - top.x) ** 2 + (end.z - top.z) ** 2
    end.y = Math.max(end.y, top.y - Math.sqrt(Math.max(0, reach * reach - horizontalSq)))
    const lift = end.y - foot.matrix.elements[13]
    foot.matrix.setPosition(end)
    for (let i = 3; i < leg.length; i++) {
      const toe = leg[i].matrix.elements
      toe[13] += lift
      toe[14] += footOffset.z
    }
  }
  const d = Math.max(0.001, axis.subVectors(end, top).length())
  axis.normalize()
  const along = (d * d + l1 * l1 - l2 * l2) / (2 * d)
  pole.addScaledVector(axis, -pole.dot(axis)).normalize()
  knee
    .copy(top)
    .addScaledVector(axis, along)
    .addScaledVector(pole, Math.sqrt(Math.max(0, l1 * l1 - along * along)))
  segment(upper, thigh, top, knee)
  segment(lower, shin, knee, end)
}
