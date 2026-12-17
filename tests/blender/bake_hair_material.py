"""Bake strand normals, ribbon sheen and combed fibre density into one linear RGBA atlas."""
import sys
from pathlib import Path

import bpy
import numpy as np


def read_data(path):
    image = bpy.data.images.load(str(path), check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "CHANNEL_PACKED"
    size = tuple(image.size)
    pixels = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return size, pixels.reshape(-1, 4)


def main():
    directory = Path(sys.argv[sys.argv.index("--") + 1]) / "content/models/source/characters"
    inputs = []
    for role in ("nml", "spe"):
        maps = list(directory.glob(f"*_F00_000_Hair_00_{role}.png"))
        if len(maps) != 2 or maps[0].read_bytes() != maps[1].read_bytes():
            raise ValueError(f"The two character rigs must share their {role} texture")
        inputs.append(read_data(maps[0]))
    (size, normals), (gloss_size, gloss) = inputs
    assert size == gloss_size
    w, h = size
    v, u = np.mgrid[:h, :w].astype(np.float32)
    u = (u+.5)/w
    v = 1.-(v+.5)/h  # bpy pixel rows start at the bottom; imported glTF V starts at the crown.
    tau = 2.*np.pi
    # Warp a fine set of fibres along the authored normal field. Coarser lock
    # ridges and fine filaments average correctly in the mip chain at a distance.
    bend = normals[:, 0].reshape(h,w)-.5
    guide = u + .013*np.sin(tau*(2*u+.67*v)) + .006*bend
    bundle = np.cos(tau*(9*guide+.18*np.sin(tau*(v+.7*u))))
    fibres = np.sin(tau*(43*guide+.24*np.sin(tau*(3*u+.8*v))))
    fine = np.sin(tau*(87*guide+.19*np.sin(tau*(7*u-.42*v))))
    density = .50 + .24*bundle + .15*fibres + .065*fine
    # Use the same relief for pigment and normals. The envelope tapers the
    # groove towards the roots rather than cutting parallel grooves into the scalp.
    relief = (.52*bundle + .33*fibres + .15*fine) * (.45+.55*np.sin(np.pi*v))
    slope_v, slope_u = np.gradient(relief)
    normals[:, 0] = np.clip(normals[:, 0] - (.00095*w*slope_u).ravel(), 0., 1.)
    normals[:, 1] = np.clip(normals[:, 1] + (.00095*h*slope_v).ravel(), 0., 1.)
    # Bake the broad reflection ribbons into blue. The runtime light still
    # moves their anisotropic highlight as the camera or the character turns.
    arc = v - .36 - .068*np.cos(tau*u) - .024*(density-.5)
    ribbon = np.exp(-arc*arc*55.) + .32*np.exp(-(arc-.30)**2*94.)
    painted = gloss[:, 0].reshape(h, w)
    visibility = (.70+.46*density) * (.88+.12*bundle)
    normals[:, 2] = np.clip((.43*painted+.57*ribbon)*visibility, 0., 1.).ravel()
    normals[:, 3] = density.ravel()
    packed = bpy.data.images.new("Hair strands", *size, alpha=True, is_data=True)
    packed.alpha_mode = "CHANNEL_PACKED"
    packed.colorspace_settings.name = "Non-Color"
    packed.pixels.foreach_set(normals.ravel())
    destination = directory / "hair_strands.png"
    packed.filepath_raw = str(destination)
    packed.file_format = "PNG"
    packed.save()
    _, saved = read_data(destination)
    assert np.max(np.abs(normals - saved)) <= 1.0 / 255.0
    print(f"Verified {size[0]} x {size[1]} hair normal XY, sheen and fibre density")


if __name__ == "__main__":
    main()

