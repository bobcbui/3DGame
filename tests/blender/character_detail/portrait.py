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

EYE_HEIGHT = {"Victoria_Rubin": 1.5576, "Sendagaya_Shino": 1.4778, "Rosewatch_Adventurer": 1.4753}


def smoothstep(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def sweep_fringe(name, surface):
    """Curve whole front locks, keeping both sides of each hair card together."""
    pts = surface[0]
    mesh = bpy.data.meshes.new(name + "_fringe")
    mesh.from_pydata(pts.tolist(), [], surface[12].tolist())
    mesh.update()
    adjacent = [[] for _ in pts]
    for edge in mesh.edges:
        a, b = edge.vertices
        adjacent[a].append(b)
        adjacent[b].append(a)
    # Import splits the tip cap, sides and reverse surface at UV seams.
    # Treat their coincident points as linked only while finding a lock.
    seam = {}
    for i, point in enumerate(pts):
        j = seam.setdefault(tuple(point), i)
        if i != j:
            adjacent[i].append(j)
            adjacent[j].append(i)
    # Key by lateral position at the tip in mm. The remaining columns give
    # tip sweep, lift and forward clearance. The short cut keeps open brows.
    if name == "Victoria_Rubin":
        guide = [(-75,-4,-6,1), (-65,-9,4,2), (-45,-11,11,4), (-18,-15,-5,4),
                 (8,-12,-13,5), (34,-9,10,2), (51,-6,6,1), (65,4,9,1),
                 (77,4,-7,1), (85,3,-14,0)]
    elif name == "Sendagaya_Shino":
        guide = [(-58,-3,-5,1), (-53,-7,7,2), (-51,-9,4,2), (-34,-12,12,3),
                 (-20,-7,4,4), (4,6,-10,4), (9,12,-5,4), (44,13,5,2)]
    else:
        guide = [(-81,-2,-8,1), (-65,-3,-4,1), (-55,12,-9,3), (-36,9,-5,4),
                 (-12,15,-16,6), (-7,20,-8,5), (7,-9,-11,5), (12,-8,-12,4),
                 (38,-14,-15,5), (60,4,-3,2), (66,-6,-5,4), (81,2,-4,0)]
    visited = set()
    count = 0
    fringe = np.zeros(len(pts), dtype=bool)
    for start in range(len(pts)):
        if start in visited:
            continue
        pending, group = [start], []
        while pending:
            v = pending.pop()
            if v not in visited:
                visited.add(v)
                group.append(v)
                pending.extend(adjacent[v])
        if len(group) < 9:
            continue
        xyz = pts[group].astype(np.float64)
        x, y, z = xyz[xyz[:,1].argmin()]
        if not (-.012 < y-EYE_HEIGHT[name] < .074 and z < -.03 and abs(x) < .089):
            continue
        _, dx, dy, dz = min(guide, key=lambda row: abs(row[0]-x*1000))
        move = np.array([dx, dy, -dz]) * .001
        # A smooth cubic falloff leaves roots and the parting fixed. The
        # Jacobian maps tangents, its inverse transpose maps normals.
        span = EYE_HEIGHT[name] + .12 - y
        t = np.clip(1-(xyz[:,1]-y)/span, 0, 1)
        falloff = (t*t*(3-2*t))[:, None]
        gradient = (-6*t*(1-t)/span)[:, None]*move
        pts[group] = xyz + falloff*move
        fringe[group] = True
        normals = surface[1][group].astype(np.float64)
        normals[:,1] -= (gradient*normals).sum(axis=1)/(1+gradient[:,1])
        surface[1][group] = unit(normals)
        tangents = surface[2][group,:3]
        surface[2][group,:3] = unit(tangents + tangents[:,1:2]*gradient)
        count += 1
    mesh.vertices.foreach_set("co", pts.ravel())
    mesh.update()
    assert len(np.unique(pts, axis=0)) == len(seam), "Hair seam opened or separate locks merged"
    assert count and not mesh.validate(verbose=True)
    print(name, count, "swept fringe islands")
    bpy.data.meshes.remove(mesh)
    # Orthographic lower envelope over 20 cm, measured from the eye line.
    # Rasterize edges, including gaps between tips, into a single row.
    xs = (np.arange(256) + .5) / 256 * .20 - .10
    heights = np.full(len(xs), .12)
    for face in surface[12][fringe[surface[12][:,0]]]:
        for u, v in zip(face, np.roll(face, 1)):
            x0, y0 = pts[u,:2]
            x1, y1 = pts[v,:2]
            if abs(x0-x1) < 1e-7:
                continue
            t = (xs-x0)/(x1-x0)
            line = y0 + (y1-y0)*t - EYE_HEIGHT[name]
            heights = np.minimum(heights, np.where((t >= 0) & (t <= 1), line, .12))
    return np.rint(np.clip((heights+.03)/.15, 0, 1)*255).astype(int).tolist()


def sculpt(name, base, targets):
    male = name == "Rosewatch_Adventurer"
    eyes = EYE_HEIGHT[name]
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
    # Build the bridge, alar wings and cheek planes in metres. Localise the
    # displacement inside the eye corners so the lid/eyeball seam stays closed.
    bridge = front*np.exp(-(x/.010)**2 - ((height+.012)/.022)**2)
    tip = front*np.exp(-(x/.012)**2 - ((height+.031)/.011)**2)
    ala = front*np.exp(-((abs(x)-.010)/.006)**2 - ((height+.035)/.006)**2)
    hollow = front*np.exp(-((abs(x)-.057)/.024)**2 - ((height+.050)/.016)**2)
    offset[:, 2] = (-.0021*cheek - (.0026 if male else .0017)*bridge
                    - .0009*tip - .0007*ala + (.0013 if male else .0006)*hollow)
    offset[:, 0] -= x*.035*hollow
    # Soften the angular mandibular corner of the original male topology.
    if male:
        offset[:, 0] -= x*.048*jaw*sides
        offset[:, 1] += .0012*jaw*sides
    # A small, localized fairing pass. The orbital rim, mouth opening, eyes,
    # ear boundary and neck seam remain locked.
    edges = np.zeros(len(mesh.edges)*2, dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    neighbors = edges.reshape(-1, 2)[:, ::-1].reshape(-1)
    count = np.maximum(1, np.bincount(edges, minlength=len(keep)))
    mask = jaw * sides
    steps = original.copy()
    for _ in range(5 if male else 3):
        sums = np.zeros_like(steps)
        np.add.at(sums, edges, steps[neighbors])
        steps += (sums / count[:, None] - steps) * (mask*.31)[:, None]
    offset += steps-original
    size = np.linalg.norm(offset, axis=1)
    offset *= np.minimum(1., (.008 if male else .005)/np.maximum(size, 1e-9))[:, None]
    changed = original + offset
    mesh.vertices.foreach_set("co", changed.astype("f").ravel())
    mesh.update()
    assert not mesh.validate(verbose=True), "Invalid welded topology"
    # Blend the actual relief normal with the original custom normal. Apply
    # the same normal delta to each expression, keeping their eyelid motion.
    def normals(v):
        tri = restore[base[12]]
        a, b, c = v[tri].transpose(1, 0, 2)
        area = np.cross(c-a, b-a)  # Godot front faces are clockwise.
        sums = np.zeros_like(v)
        for idx in tri.T:
            np.add.at(sums, idx, area)
        return unit(sums)
    delta = normals(changed) - normals(original)
    relief = np.clip(bridge+tip+ala, 0, 1)
    for surface in [base] + targets:
        surface[0] += offset[restore]
        # Soft, art-directed cheek normals avoid the hard vertical terminator
        # that otherwise runs across the nose and the upper lip.
        n = unit(surface[1] + .84*delta[restore])
        light = unit((changed - [0, eyes + .018, .017]) / np.array([.124, .165, .104])**2)
        weight = front * smoothstep(-.092, -.046, height) * smoothstep(.110, .049, height)
        amount = (weight * (.31 + .17*cheek) * (1-.73*relief))[restore, None]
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
            if "/" in name:
                record["profile"] = sweep_fringe(name.split("/")[0], arrays[0])
            else:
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
