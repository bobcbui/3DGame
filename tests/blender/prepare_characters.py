"""Run inside Blender 4.5: --python prepare_characters.py -- SOURCE_DIR OUTPUT_DIR.

Bake each VRoid hair strip before joining consecutive opaque/cutout draws. Keep
the original VRM container to retain spring bones, expressions and license data.
"""
import itertools
import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np


def aligned(data, pad=b"\0"):
    return data + pad * (-len(data) % 4)


def taper(points, uv):
    tips = uv >= 0.98
    upper = (uv >= 0.68) & (uv <= 0.89)
    if not tips.any() or not upper.any():
        return points
    tip = points[tips].mean(axis=0)
    direction = tip - points[upper].mean(axis=0)
    length = np.linalg.norm(direction)
    if length < 1e-8:
        return points
    direction /= length
    diff = points - tip
    lateral = diff - (diff @ direction)[:, None] * direction
    distance = np.linalg.norm(lateral, axis=1)
    radius = max(distance[tips])
    if radius < 0.001:
        return points
    edge = np.minimum(distance / radius, 1)
    # Thin the last few rings across the lock, preserving its bend along the guide.
    # Narrow tips end sooner than wide bangs, so their silhouettes separate in profile.
    curve = min(radius, 0.013) * (0.80 - 0.64 * edge**2)
    w = np.clip((uv - 0.75) / 0.25, 0, 1)
    w *= w * (3 - 2*w)
    return points + (curve[:, None] * direction - 0.64 * lateral) * w[:, None]


def rig_signature(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    rigs = {o.name: tuple(b.name for b in o.data.bones) for o in bpy.context.scene.objects if o.type == "ARMATURE"}
    meshes = {o.name: tuple(o.data.shape_keys.key_blocks.keys()) if o.data.shape_keys else ()
              for o in bpy.context.scene.objects if o.type == "MESH"}
    print("Blender rig inspection", {k: len(v) for k, v in rigs.items()}, {k: len(v) for k, v in meshes.items()})
    assert rigs and meshes
    return rigs, meshes


def shape_lock(points, uv):
    """Comb one lock in bind space, including its duplicated seam and end caps."""
    t = uv[:, 1]
    root = points[t < t.min()+.025].mean(axis=0)
    tip = points[t > t.max()-.025].mean(axis=0)
    drop = root[1]-tip[1]
    if drop < .055 or t.max()-t.min() < .6:
        return points  # Upturned decorative clips and knots keep their authored silhouette.

    # Every cross-section is a row in VRoid UV space. Weld coincident samples
    # only for computing its guide, so UV seams and bone weights stay intact.
    rows, row_ids = np.unique(np.round(t, 4),return_inverse=True)
    centers = np.array([np.unique(points[row_ids==k],axis=0).mean(axis=0) for k in range(len(rows))])
    center = centers[row_ids]
    radial = np.array([tip[0],0.,tip[2]-.018])
    radial /= max(np.linalg.norm(radial),.001)
    across = np.array([radial[2],0.,-radial[0]])
    phase = np.sin(31.*tip[0]+19.*tip[2]+11.*tip[1])
    long = np.clip((drop-.13)/.24,0.,1.)
    t = np.clip((t-rows[0])/(rows[-1]-rows[0]),0.,1.)
    free = t*t*(3.-2.*t)
    taper = np.clip((t-.61)/.39,0.,1.)
    taper *= taper*(3.-2.*taper)
    # Sweep sideways within the outer layer, opening small gaps between ends.
    sweep = (.0045+.016*long)*free*(.65*phase+.85*np.sin(np.pi*(t*1.38+.24*phase)))
    flutter = (.003+.008*long)*free*(.4+.6*phase)*np.sin(t*np.pi*.78)
    lift = .0055*(1.-long)*taper*(.4+.6*phase)
    return (points - (points-center)*(.42*taper)[:,None] + sweep[:,None]*across
            + flutter[:,None]*radial + lift[:,None]*np.array([0.,1.,0.]))


def polish_prepared(source, target):
    """Update only hair positions and normals in a prepared VRM container."""
    data = source.read_bytes()
    header_size = struct.unpack_from("<I",data,12)[0]
    doc = json.loads(data[20:20+header_size])
    extras = doc["asset"]["extras"]
    if extras.get("morphCombedHair") == 1:
        if source != target:
            target.write_bytes(data)
        return
    buffer = bytearray(data[28+header_size:])
    accessors, views = doc["accessors"], doc["bufferViews"]
    def values(index, dtype, width):
        a = accessors[index]
        v = views[a["bufferView"]]
        assert "byteStride" not in v and "sparse" not in a
        offset = v.get("byteOffset",0)+a.get("byteOffset",0)
        return np.frombuffer(buffer,dtype,count=a["count"]*width,offset=offset).reshape(-1,width)

    hair = next(mesh for mesh in doc["meshes"] if mesh["name"].startswith("Hair"))
    attrs = hair["primitives"][0]["attributes"]
    positions = values(attrs["POSITION"],"<f4",3)
    normals = values(attrs["NORMAL"],"<f4",3)
    uv = values(attrs["TEXCOORD_0"],"<f4",2)
    original = positions.copy()
    touched = np.zeros(len(positions),dtype=bool)
    lock_count = 0
    for prim in hair["primitives"]:
        assert prim["attributes"] == attrs
        index = accessors[prim["indices"]]
        assert index["componentType"] == 5123
        # The batcher retained the original VRM index accessors for its extensions.
        # Their byte boundaries still identify each complete lock, including caps.
        offsets = sorted(a.get("byteOffset",0)//2 for a in accessors if a["bufferView"]==index["bufferView"])
        indices = values(prim["indices"],"<u2",1).ravel()
        for lo, hi in zip(offsets, offsets[1:]+[len(indices)]):
            triangles = indices[lo:hi].reshape(-1,3)
            ids, local = np.unique(triangles, return_inverse=True)
            assert not touched[ids].any()
            touched[ids] = True
            old = original[ids]
            new = shape_lock(old,uv[ids])
            if np.array_equal(new,old):
                continue
            positions[ids] = new
            # Rotate the authored smooth normals with the bend of the new faces.
            # This preserves the split normals where the original card has a seam.
            faces = local.reshape(-1,3)
            def directions(coords):
                face = np.cross(coords[faces[:,1]]-coords[faces[:,0]], coords[faces[:,2]]-coords[faces[:,0]])
                summed = np.zeros_like(coords)
                for corner in faces.T:
                    np.add.at(summed,corner,face)
                return summed / np.maximum(np.linalg.norm(summed,axis=1,keepdims=True),1e-12)
            before, after = directions(old), directions(new)
            axis = np.cross(before,after)
            cos = (before*after).sum(axis=1,keepdims=True)
            n = normals[ids]
            n = n + np.cross(axis,n) + np.cross(axis,np.cross(axis,n))/np.maximum(1.+cos,1e-5)
            normals[ids] = n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
            lock_count += 1
    assert lock_count and np.isfinite(positions).all() and np.isfinite(normals).all()
    for name, stream in (("POSITION",positions),("NORMAL",normals)):
        accessor = accessors[attrs[name]]
        if "min" in accessor: accessor["min"] = stream.min(axis=0).tolist()
        if "max" in accessor: accessor["max"] = stream.max(axis=0).tolist()
    extras["morphCombedHair"] = 1
    header = aligned(json.dumps(doc,separators=(",",":")).encode(),b" ")
    packed = struct.pack("<4sIII4s",b"glTF",2,28+len(header)+len(buffer),len(header),b"JSON")
    pending = target.with_suffix(".tmp")
    pending.write_bytes(packed+header+struct.pack("<I4s",len(buffer),b"BIN\0")+buffer)
    pending.replace(target)
    print(target.name,lock_count,"combed locks; unchanged topology and skin streams")


def optimize(source, target):
    data = source.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+size])
    if doc["asset"].get("extras", {}).get("morphHairTipsBaked"):
        polish_prepared(source, target)
        return
    original_rig = rig_signature(source)
    raw = data[28+size:]
    views = doc["bufferViews"]
    blocks = [raw[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in views]
    accessors = doc["accessors"]

    def array(index):
        acc = accessors[index]
        assert "sparse" not in acc and "byteStride" not in views[acc["bufferView"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[acc["type"]]
        dtype = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[acc["componentType"]]
        return np.frombuffer(blocks[acc["bufferView"]], dtype, acc["count"] * width,
                             acc.get("byteOffset", 0)).reshape(-1, width)

    hair = next(m for m in doc["meshes"] if m["name"].startswith("Hair"))
    attr = hair["primitives"][0]["attributes"]
    points = array(attr["POSITION"]).copy()
    uv = array(attr["TEXCOORD_0"])[:, 1]
    seen = set()
    for strip in hair["primitives"]:
        assert strip["attributes"] == attr
        indices = np.unique(array(strip["indices"]))
        assert seen.isdisjoint(indices), "Shared vertices between hair locks"
        seen.update(indices)
        points[indices] = taper(points[indices], uv[indices])
    pos = accessors[attr["POSITION"]]
    blocks[pos["bufferView"]] = points.tobytes()
    pos.update(min=points.min(axis=0).tolist(), max=points.max(axis=0).tolist())

    # Keep index order (including eyelash layering), shared attribute streams,
    # and the original accessor numbering used by VRM extensions.
    for mesh in doc["meshes"]:
        groups = []
        signature = lambda p: {k: v for k, v in p.items() if k != "indices"}
        for _, run in itertools.groupby(mesh["primitives"], signature):
            run = list(run)
            first = run[0]
            idx = [accessors[p["indices"]] for p in run]
            arrays = [array(p["indices"]).ravel() for p in run]
            together = np.concatenate(arrays)
            assert together.max() < 65535
            view = idx[0]["bufferView"]
            offset = 0
            for acc, values in zip(idx, arrays):
                blocks[acc["bufferView"]] = b""
                acc.update(bufferView=view, byteOffset=offset, componentType=5123)
                offset += values.size * 2
            idx[0]["count"] = together.size
            blocks[view] = together.astype("<u2").tobytes()
            groups.append(first)
        mesh["primitives"] = groups

    packed = bytearray()
    remap = {}
    new_views = []
    for i, block in enumerate(blocks):
        if block:
            remap[i] = len(new_views)
            new_views.append(dict(views[i], byteOffset=len(packed), byteLength=len(block)))
            packed.extend(aligned(block))

    def remap_views(part):
        if isinstance(part, dict):
            for key, value in part.items():
                if key == "bufferView":
                    part[key] = remap[value]
                else:
                    remap_views(value)
        elif isinstance(part, list):
            for value in part:
                remap_views(value)

    remap_views(doc)
    doc["bufferViews"] = new_views
    doc["buffers"][0]["byteLength"] = len(packed)
    doc["asset"].setdefault("extras", {})["morphHairTipsBaked"] = True
    header = aligned(json.dumps(doc, separators=(",", ":")).encode(), b" ")
    target.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28+len(header)+len(packed), len(header), b"JSON")
                       + header + struct.pack("<I4s", len(packed), b"BIN\0") + packed)
    polish_prepared(target, target)
    assert original_rig == rig_signature(target)
    print(target.name, "surfaces", [len(m["primitives"]) for m in doc["meshes"]])


if __name__ == "__main__":
    src, dest = map(Path, sys.argv[sys.argv.index("--")+1:])
    dest.mkdir(parents=True, exist_ok=True)
    for name in ("Victoria_Rubin.glb", "Sendagaya_Shino.glb"):
        optimize(src / name, dest / name)
