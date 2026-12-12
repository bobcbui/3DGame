"""Sculpt the three facial templates in Blender 4.5 without changing the live rigs.

Run portrait.gd, then Blender --background --factory-startup --python portrait.py,
then portrait.gd -- --install. Coordinates here use the Godot bind axes in metres.
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from refine import refine_surfaces, unit


def smoothstep(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def sculpt(name, base, targets):
    male = name == "Rosewatch_Adventurer"
    eyes = {"Victoria_Rubin": 1.5576, "Sendagaya_Shino": 1.4778, "Rosewatch_Adventurer": 1.4753}[name]
    if male:
        # The men's base has only 1,342 face triangles. Subdivide the weighted
        # edges in bind space, preserving all old indices for the distant LOD.
        parts, expressions = [base], [targets]
        refine_surfaces(parts, expressions, {"category": "avatar", "relative": False}, .00085, 3.0)
        base.update(parts[0])
        for pose, refined in zip(targets, expressions[0]):
            pose.update(refined)
        assert len(base[12]) > 5000
    pts = base[0].astype(np.float64)
    # Weld duplicate UV vertices only on the working copy. Sculpt either side
    # of the seam identically, then scatter back into the original UV islands.
    _, keep, restore = np.unique(np.rint(pts*1e6).astype(np.int64), axis=0,
                                  return_index=True, return_inverse=True)
    restore = restore.reshape(-1)
    mesh = bpy.data.meshes.new(name + "_portrait")
    mesh.from_pydata(pts[keep].tolist(), [], restore[base[12]].tolist())
    mesh.update()
    original = pts[keep]
    x, y, z = original.T
    height = y - eyes
    front = smoothstep(.014, -.037, z)
    jaw = smoothstep(-.013, -.060, height) * smoothstep(-.11, -.075, height) * front
    sides = smoothstep(.018, .053, abs(x))
    cheek = np.exp(-((height + .032)/.021)**2 - ((abs(x)-.058)/.032)**2) * front
    # Soften the angle under the cheeks while keeping a separate masculine jaw.
    offset = np.zeros_like(original)
    offset[:, 0] = -x * jaw * sides * (.091 if male else .038)
    offset[:, 1] = (.0012 if male else .0007) * jaw * sides
    offset[:, 2] = -.0015*cheek + .00125*front*np.exp(-(x/.013)**2 - ((height+.036)/.017)**2)
    # A small, localized fairing pass. The orbital rim, mouth opening, eyes,
    # ear boundary and neck seam remain locked.
    edges = np.zeros(len(mesh.edges)*2, dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    neighbors = edges.reshape(-1, 2)[:, ::-1].reshape(-1)
    count = np.maximum(1, np.bincount(edges, minlength=len(keep)))
    mask = jaw * sides
    steps = original.copy()
    for _ in range(3):
        sums = np.zeros_like(steps)
        np.add.at(sums, edges, steps[neighbors])
        steps += (sums / count[:, None] - steps) * (mask*.31)[:, None]
    offset += steps-original
    size = np.linalg.norm(offset, axis=1)
    offset *= np.minimum(1., .0045/np.maximum(size, 1e-9))[:, None]
    changed = original + offset
    mesh.vertices.foreach_set("co", changed.astype("f").ravel())
    mesh.update()
    assert not mesh.validate(verbose=True), "Invalid welded topology"
    for surface in [base] + targets:
        surface[0] += offset[restore]
        # Soft, art-directed cheek normals avoid the hard vertical terminator
        # that otherwise runs across the nose and the upper lip.
        n = surface[1]
        light = unit((changed - [0, eyes + .018, .017]) / np.array([.124, .165, .104])**2)
        weight = front * smoothstep(-.092, -.046, height) * smoothstep(.110, .049, height)
        amount = (weight * (.45 + .18*cheek))[restore, None]
        surface[1] = unit(n*(1-amount) + light[restore]*amount).astype("<f4")
    print(name, len(base[12]), "skin triangles, max shift mm", round(np.linalg.norm(offset,axis=1).max()*1000, 2))
    bpy.data.meshes.remove(mesh)


def main(folder):
    records = json.loads((folder/"source.json").read_text(encoding="utf8"))
    source = (folder/"source.bin").read_bytes()

    def read(fields):
        count = fields[0][2]//12
        result = {}
        for i, field in enumerate(fields):
            if not field:
                continue
            _, offset, size = field
            vals = np.frombuffer(source, "<i4" if i in (10,12) else "<f4", size//4, offset).copy()
            result[i] = vals.reshape(-1,3) if i == 12 else vals.reshape(count,-1)
        return result

    with (folder/"refined.bin").open("wb") as dest:
        for name, record in records.items():
            assert not record["relative"]
            groups = [record["base"]] + record["poses"]
            arrays = [read(g) for g in groups]
            sculpt(name, arrays[0], arrays[1:])
            for fields, data in zip(groups, arrays):
                assert len(data[0]) == len(arrays[0][0])
                for index, values in data.items():
                    assert np.isfinite(values).all()
                    fields[index][1:] = [dest.tell(), values.nbytes]
                    dest.write(values.tobytes())
    records["_blender"] = bpy.app.version_string
    (folder/"refined.json").write_text(json.dumps(records), encoding="utf8")
    print("PORTRAIT_SCULPT_OK", bpy.app.version_string)


if __name__ == "__main__":
    main(Path(__file__).resolve().parents[3] / "build" / "portrait")
