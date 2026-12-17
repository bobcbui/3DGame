"""Blender 4.5 offline contact shading for shipped vertex-painted models.

Run with --background --python this_file -- PROJECT. Read the original glTF
streams directly so skin bindings, VRM extensions, morphs and indices retain
their exact representation. Re-running on finished assets is a no-op.
"""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def contact(points, normals, triangles, spans, radius, strength):
    """Bake short-range occlusion into the paint, independently of the scene sun."""
    bvh = BVHTree.FromPolygons(points.tolist(), triangles.tolist(), all_triangles=True)
    result = np.ones(len(points), dtype=np.float32)
    # A short dome leaves large open surfaces clear. Only contacting details and
    # recesses cast into the sample. Reuse exact split-vertex samples at seams.
    samples = {}
    directions = [(0., 0., 1.)] + [(0.84*math.cos(i*math.tau/6),
                                      0.84*math.sin(i*math.tau/6), 0.54) for i in range(6)]
    for start, end in spans:
        for i in range(start, end):
            origin = Vector(points[i])
            normal = Vector(normals[i]).normalized()
            if normal.length_squared < 0.5:
                continue
            key = tuple(origin) + tuple(normal)
            value = samples.get(key)
            if value is None:
                u = normal.cross(Vector((0, 1, 0)) if abs(normal.y) < 0.85 else Vector((1, 0, 0))).normalized()
                v = normal.cross(u)
                origin += normal * (radius * 0.012)
                occlusion = 0.
                for x, y, z in directions:
                    hit = bvh.ray_cast(origin, u*x + v*y + normal*z, radius)
                    if hit[0] is not None:
                        occlusion += (1.0 - hit[3]/radius)**1.2
                value = 1.0 - strength * occlusion / len(directions)
                samples[key] = value
            result[i] = value
    return result


def process(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+size])
    extras = doc["asset"].setdefault("extras", {})
    if extras.get("morphContactPigment") == 1:
        return
    raw = data[28+size:]
    views = doc["bufferViews"]
    blocks = [raw[v.get("byteOffset", 0):v.get("byteOffset", 0)+v["byteLength"]] for v in views]
    accs = doc["accessors"]
    def read(index):
        a = accs[index]
        v = views[a["bufferView"]]
        dt = np.dtype({5121:"u1", 5123:"<u2", 5125:"<u4", 5126:"<f4"}[a["componentType"]])
        width = {"VEC4":4, "VEC3":3, "SCALAR":1}[a["type"]]
        return np.ndarray((a["count"],width), dt, buffer=blocks[a["bufferView"]],
                          offset=a.get("byteOffset",0), strides=(v.get("byteStride",width*dt.itemsize),dt.itemsize))
    character = path.parent.name == "characters"
    replaced = set()
    color_streams = {}
    original_color_views = {accs[p["attributes"]["COLOR_0"]]["bufferView"] for m in doc["meshes"] for p in m["primitives"] if "COLOR_0" in p["attributes"]}
    for mesh in doc["meshes"]:
        points, norms, faces, spans = [], [], [], []
        pieces = []
        offset = 0
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                continue
            attr = primitive["attributes"]
            if "NORMAL" not in attr:
                continue
            # glTF may share a large attribute buffer between disjoint materials.
            # Keep the original indices and bake just the used triangles.
            pos = read(attr["POSITION"])
            idx = read(primitive["indices"]).reshape(-1,3)
            used, compact = np.unique(idx.reshape(-1),return_inverse=True)
            if not len(used): continue
            points.append(pos[used]); norms.append(read(attr["NORMAL"])[used]); faces.append(compact.reshape(-1,3)+offset)
            spans.append((offset,offset+len(used))); offset += len(used)
            pieces.append((attr,used,len(pos),primitive.get("material",-1)))
        if not points:
            continue
        points = np.concatenate(points)
        extent = np.ptp(points,axis=0)
        radius = max(0.0001, min(max(extent)*0.075, max(np.sort(extent)[1],max(extent)*0.06)*0.22))
        shade = contact(points,np.concatenate(norms),np.concatenate(faces),spans,radius,0.49 if not character else 0.34)
        for (attr,used,count,mat_index),(start,end) in zip(pieces,spans):
            key = (attr["POSITION"],attr["NORMAL"],attr.get("COLOR_0",-1))
            if key not in color_streams:
                source = attr.get("COLOR_0")
                if source is None:
                    rgb = np.ones((count,4), dtype=np.float32)
                else:
                    rgb = read(source).astype(np.float32)
                    if accs[source].get("normalized"):
                        rgb /= {5121:255,5123:65535}[accs[source]["componentType"]]
                    if rgb.shape[1] == 3:
                        rgb = np.column_stack((rgb,np.ones(count,dtype=np.float32)))
                color_streams[key] = (rgb, np.ones(count, dtype=np.float32), [])
            rgb, darkest, attributes = color_streams[key]
            attributes.append(attr)
            scale = shade[start:end]
            role = doc["materials"][mat_index].get("name","") if mat_index >= 0 else ""
            if character and ("Face" in role or "Eye" in role):
                scale = 1.0 - (1.0-scale)*0.16
            elif any(word in role.lower() for word in ("glow","light","emiss")):
                scale = 1.0 - (1.0-scale)*0.22
            # A slightly cooler reflected light in the crevice keeps dark materials legible.
            np.minimum.at(darkest, used, scale)
    for key,(rgb,darkest,attributes) in color_streams.items():
        rgb[:,:3] *= np.stack([darkest,0.03+0.97*darkest,0.10+0.90*darkest],axis=-1)
        # Sixteen bits retain the dark indigos that band when stored as linear bytes.
        packed = np.rint(np.clip(rgb,0,1)*65535).astype("<u2").tobytes()
        old = key[2]
        if old >= 0 and old not in replaced:
            accessor = old
            replaced.add(old)
        else:
            accessor = len(accs); accs.append({})
        view = len(views)
        views.append({"buffer":0,"byteLength":len(packed),"target":34962})
        blocks.append(packed)
        accs[accessor] = {"bufferView":view,"componentType":5123,"normalized":True,"count":len(rgb),"type":"VEC4"}
        for attr in attributes: attr["COLOR_0"] = accessor
    # Repack views while preserving their indices, including embedded VRM image
    # and expression references. Old color-only views no longer consume space.
    used_views = {a["bufferView"] for a in accs if "bufferView" in a}
    old_color_views = {a for a in original_color_views if a not in used_views}
    payload = bytearray()
    for i,(v,block) in enumerate(zip(views,blocks)):
        if i in old_color_views:
            block = b"\0\0\0\0"
            v.pop("byteStride",None)
        v.update(byteOffset=len(payload),byteLength=len(block))
        payload.extend(block)
        payload.extend(b"\0"*(-len(payload)%4))
    doc["buffers"][0]["byteLength"] = len(payload)
    extras["morphContactPigment"] = 1
    serialized = json.dumps(doc,ensure_ascii=False,separators=(",",":")).encode()
    serialized += b" "*(-len(serialized)%4)
    encoded = struct.pack("<4sII", b"glTF",2,28+len(serialized)+len(payload))+struct.pack("<I4s",len(serialized),b"JSON")+serialized+struct.pack("<I4s",len(payload),b"BIN\0")+payload
    pending = path.with_suffix(".glb.tmp")
    pending.write_bytes(encoded)
    pending.replace(path)
    print(path.name, len(data), "->", len(encoded),flush=True)


if __name__ == "__main__":
    root = Path(sys.argv[sys.argv.index("--")+1])
    for path in sorted([*root.glob("content/models/source/characters/*.glb"), *root.glob("content/models/source/props/*.glb")]):
        process(path)

