"""Bake material-specific edge, cavity and pigment variation into cultivation models in Blender."""
import json
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_model_pigment import process as bake_contact


def surface_role(key):
    key = key.lower()
    families = (
        ("light", ("glow", "lamp/", "runes", "/eye")),
        ("metal", ("landmark_metal", "weapons.res", "crest_", "jade_pin", "hammer", "relic_")),
        ("cloth", ("wardrobe_", "silk", "_cap", "mantle", "ribbon", "hat", "hair", "ornaments.res")),
        ("stone", ("range", "crag", "schist", "cairn", "stele", "rock", "stone", "golem", "grotto")),
        ("glaze", ("pill_0", "salve_0", "jade_draught", "pine_dew", "pine_balm", "elixir", "gourd")),
        ("plant", ("pine", "willow", "broadleaf", "herb", "dew_", "sage_", "elm", "ginkgo",
                   "cherry", "grass", "flower", "bracken", "lotus", "hydrangea", "daisies")),
        ("coat", ("wolf.scn", "crane.scn", "stag.scn", "serpent.scn")),
        ("glaze", ("potion", "bottle", "elixir", "glaze", "tonic", "gourd")),
    )
    return next((role for role, words in families if any(word in key for word in words)), "joinery")


def unit(vectors):
    return vectors / np.maximum(np.linalg.norm(vectors, axis=1, keepdims=True), 1.e-12)


def facet_paint(points, normals, triangles, rgb, role):
    """Use connected geometry, not scene lighting. Weld UV/normal splits for this calculation only."""
    if not len(triangles) or not len(points):
        return rgb
    span = max(np.ptp(points, axis=0).max(), 1.e-5)
    local = (points-points.min(axis=0))/span
    _, first, lookup = np.unique(np.rint(local*300000).astype(np.int32), axis=0,
                                 return_index=True, return_inverse=True)
    lookup = lookup.reshape(-1)
    anchor = local[first]
    normal = np.zeros_like(anchor)
    for axis in range(3):
        normal[:,axis] = np.bincount(lookup, normals[:,axis], minlength=len(anchor))
    normal = unit(normal)
    faces = lookup[triangles]
    # Sort and deduplicate edges, including seams between materials or UV islands.
    edges = np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
    edges = np.unique(np.sort(edges, axis=1), axis=0)
    a,b = edges.T
    direction = unit(anchor[b]-anchor[a])
    curvature = np.bincount(a, -np.sum(normal[a]*direction,axis=1),minlength=len(anchor))
    curvature += np.bincount(b, np.sum(normal[b]*direction,axis=1),minlength=len(anchor))
    curvature /= np.maximum(1,np.bincount(a,minlength=len(anchor))+np.bincount(b,minlength=len(anchor)))
    bend = curvature[lookup]
    lip = np.clip((bend-.045)*2.4,0,1)
    recess = np.clip((-bend-.035)*2.7,0,1)
    x,y,z = local.T
    if role == "light":
        return np.clip(rgb*(.985+.045*lip[:,None]),0,1)
    weights = {
        "metal": (.31,.20,.031), "glaze": (.17,.16,.030), "stone": (.24,.27,.090),
        "plant": (.13,.16,.077), "cloth": (.13,.13,.032), "coat": (.12,.15,.036),
        "joinery": (.20,.21,.052),
    }
    highlight, shade, noise = weights[role]
    if role == "stone":
        stroke = np.sin(19*y+5*x+3*np.sin(z*9))*.65+np.cos(x*22+z*15)*.35
    elif role == "joinery":
        stroke = np.sin(17*x+13*z+1.7*np.sin(y*4))*.65+np.sin(32*y+3*z)*.35
    elif role == "plant":
        stroke = (y-.5)*1.25+.4*np.sin(x*11+z*8)
    else:
        stroke = np.sin(x*9+y*6+z*4)*.6+.4*np.cos(y*15-z*7)
    strength = noise*stroke + highlight*lip - shade*recess
    result = rgb*(1+strength[:,None])
    # Exposed edges pick up muted warm light. Keep dark tints and saturated petals recognizable.
    result += (np.sqrt(rgb)-rgb)*lip[:,None]*highlight*np.array([.42,.35,.24])
    result += rgb*recess[:,None]*np.array([-.033,.004,.047])
    return np.clip(result,0,1)


def glb(path):
    bake_contact(path)
    source = path.read_bytes()
    length = struct.unpack_from("<I",source,12)[0]
    doc = json.loads(source[20:20+length])
    extras = doc["asset"].setdefault("extras",{})
    if extras.get("cultivationSurfaceFinish") == 1:
        return
    payload = bytearray(source[28+length:])

    def array(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        dt = np.dtype({5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]])
        width = {"VEC4":4,"VEC3":3,"SCALAR":1}[a["type"]]
        return np.ndarray((a["count"],width),dt,buffer=payload,
                          offset=view.get("byteOffset",0)+a.get("byteOffset",0),
                          strides=(view.get("byteStride",width*dt.itemsize),dt.itemsize))

    groups = {}
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            attrs = p["attributes"]
            if not {"COLOR_0","POSITION","NORMAL"}.issubset(attrs) or p.get("mode",4) != 4:
                continue
            material = doc["materials"][p["material"]]["name"] if "material" in p else ""
            role = surface_role(material+"/"+path.stem)
            key = (attrs["COLOR_0"],attrs["POSITION"],attrs["NORMAL"])
            groups.setdefault(key,[]).append((role,array(p["indices"]).reshape(-1,3)))
    for (col,pos,nor), entries in groups.items():
        colors = array(col)
        scale = np.iinfo(colors.dtype).max if colors.dtype.kind == "u" else 1.
        base = colors[:,:3].astype(np.float32)/scale
        for role,idx in entries:
            used, dense = np.unique(idx.ravel(),return_inverse=True)
            result = facet_paint(array(pos)[used],array(nor)[used],dense.reshape(-1,3),base[used],role)
            colors[used,:3] = np.rint(result*scale) if scale != 1. else result
        # Some exporters include bounds on COLOR_0.
        acc = doc["accessors"][col]
        for name,method in [("min",np.min),("max",np.max)]:
            if name in acc: acc[name] = method(colors,axis=0).tolist()
    for mat in doc["materials"]:
        role = surface_role(mat["name"]+"/"+path.stem)
        pbr = mat.setdefault("pbrMetallicRoughness",{})
        if "metal" in mat["name"].lower():
            pbr.update(metallicFactor=.62,roughnessFactor=.36)
        elif role != "light":
            pbr["roughnessFactor"] = {"plant":.71,"stone":.89,"cloth":.78,"metal":.67}.get(role,.76)
    extras["cultivationSurfaceFinish"] = 1
    hdr = json.dumps(doc,ensure_ascii=False,separators=(",",":")).encode()
    hdr += b" "*(-len(hdr)%4)
    pending = path.with_suffix(".glb.tmp")
    pending.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(hdr)+len(payload))
                        +struct.pack("<I4s",len(hdr),b"JSON")+hdr
                        +struct.pack("<I4s",len(payload),b"BIN\0")+payload)
    pending.replace(path)
    print(path.name,flush=True)


def native(folder):
    records = json.loads((folder/"surfaces.json").read_text(encoding="utf-8"))
    with (folder/"surface-input.bin").open("rb") as src, (folder/"surface-output.bin").open("wb") as out:
        for row in records:
            count = row["count"]
            points = np.frombuffer(src.read(count*12),"<f4").reshape(-1,3)
            normals = np.frombuffer(src.read(row["normals"]*12),"<f4").reshape(-1,3)
            indices = np.frombuffer(src.read(row["indices"]*4),"<i4")
            if not len(indices): indices = np.arange(count)
            raw = bytearray(src.read(row["bytes"]))
            colors = np.ndarray((count,4),np.uint8,buffer=raw,offset=row["offset"],strides=(row["stride"],1))
            role = surface_role(row["material"]+"/"+row["key"])
            if len(normals) == count:
                rgb = facet_paint(points,normals,indices.reshape(-1,3),colors[:,:3]/255.,role)
                colors[:,:3] = np.rint(rgb*255)
            out.write(raw)
        if src.read(1): raise ValueError("Unmatched native surface bytes")
    print("Finished native surfaces:",len(records),flush=True)


def joinery_template(folder):
    import bmesh
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=1.)
    bmesh.ops.bevel(mesh, geom=list(mesh.edges), offset=.1, segments=1, affect="EDGES")
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    mesh.verts.index_update()
    lines = ["# Unit joinery bevel, in metres. Generated by finish_cultivation.py."]
    for vert in mesh.verts:
        lines.append("v %.6f %.6f %.6f" % tuple(vert.co))
    mesh.normal_update()
    for face in mesh.faces:
        lines.append("vn %.6f %.6f %.6f" % tuple(face.normal))
    for index,face in enumerate(mesh.faces,1):
        lines.append("f "+" ".join(f"{v.index+1}//{index}" for v in face.verts))
    folder.mkdir(parents=True,exist_ok=True)
    (folder/"beam.obj").write_text("\n".join(lines)+"\n",encoding="ascii")
    mesh.free()


if __name__ == "__main__":
    mode, folder = sys.argv[sys.argv.index("--")+1:]
    if mode == "native":
        native(Path(folder))
    elif mode == "joinery":
        joinery_template(Path(folder))
    elif mode == "glb":
        for model in sorted(Path(folder).glob("*.glb")):
            glb(model)
