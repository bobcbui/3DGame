import { MathUtils } from 'three/webgpu'

// The fitted rewards use UV and UV2.x as bind-space XYZ. Apply ease once,
// before skinning, so it follows each animation without per-frame CPU work.
export function fitReward(g, part, archive, underJacket = false) {
  const { design, hip, fit, over } = part.cloth
  const [chest, hips, build] = fit
  const { position, normal, uv } = g.attributes
  const rest = archive.read(part.rest)
  const smooth = MathUtils.smoothstep
  for (let i = 0; i < position.count; i++) {
    const x = uv.getX(i),
      y = uv.getY(i),
      z = rest[i * 2],
      side = Math.abs(x)
    let ease = 0,
      dx = 0,
      dz = 0
    if (design >= 6) ease = 0.003 + smooth(y, 0.063, 0.119) * smooth(z, -0.09, -0.023) * build * 0.007
    else if (design >= 3) {
      // Fold the top edge down under the hem and leave space at moving joints.
      if (y > hip + 0.044) position.setY(i, position.getY(i) - (y - hip - 0.044) * 0.74)
      if (underJacket) {
        const waist = smooth(y - hip, -0.17, -0.05)
        dx = -position.getX(i) * 0.12 * waist
        dz = -position.getZ(i) * 0.23 * waist
      }
      const leg = (y - 0.09) / (hip - 0.09)
      const slack = design === 4 ? 0.02 : 0.012
      const seat = smooth(leg, 0.57, 0.85) * (1 - smooth(leg, 1, 1.09))
      const panel = smooth(leg, 0.08, 0.25) * (1 - smooth(leg, 0.73, 0.98)) * smooth(side, 0.018, 0.071)
      ease =
        0.004 +
        seat * (Math.max(-hips * 0.7, hips * 0.42) + 0.3 * Math.abs(build)) * slack +
        panel *
          ((Math.max(-build, build * 0.3) + 0.25 * Math.abs(hips)) * slack + (design === 4 ? 0.006 : 0))
    } else {
      const height = y - hip
      const trunk = 1 - smooth(side, 0.125, 0.21)
      const bib =
        smooth(height, 0.1, 0.23) * (1 - smooth(height, 0.31, 0.46)) * (1 - smooth(z, -0.066, -0.008))
      const room = Math.max(-build, build * 0.36) * 0.014
      ease =
        trunk *
          (bib * Math.max(0, chest) * (0.004 + (1 - smooth(side, 0.018, 0.11)) * 0.022) +
            room * (1 - smooth(height, 0.25, 0.42))) +
        smooth(side, 0.13, 0.24) * (1 - smooth(side, 0.38, 0.51)) * room
      if (over) {
        const flare = 1 - smooth(height, 0.025, 0.151)
        dx = x * 0.16 * flare
        dz = z * (0.32 + smooth(z, 0, 0.067) * (0.36 + 0.12 * Math.max(0, hips))) * flare
      }
    }
    position.setXYZ(
      i,
      position.getX(i) + dx + normal.getX(i) * ease,
      position.getY(i) + normal.getY(i) * ease,
      position.getZ(i) + dz + normal.getZ(i) * ease
    )
  }
}
