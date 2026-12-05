"""Bake the toy palette into the project's vertex-painted environment and vehicle props."""
from pathlib import Path
import json
import struct
import numpy as np

ROOT=Path(__file__).resolve().parents[3]


def finish(path):
    source=path.read_bytes()
    length=int.from_bytes(source[12:16],"little")
    doc=json.loads(source[20:20+length])
    art=doc["asset"].setdefault("extras",{})
    if art.get("toyFinish")==1 or doc["asset"].get("generator","").endswith("Blender toy workshop"):
        return False
    payload=bytearray(source[28+length:])
    seen=set()
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            key=p["attributes"].get("COLOR_0")
            if key is None or key in seen:
                continue
            seen.add(key)
            attr=doc["accessors"][key]
            view=doc["bufferViews"][attr["bufferView"]]
            dt=np.dtype({5121:"u1",5123:"<u2",5126:"<f4"}[attr["componentType"]])
            width=int(attr["type"][-1])
            arr=np.ndarray((attr["count"],width),dt,buffer=payload,offset=view.get("byteOffset",0)+attr.get("byteOffset",0),
                           strides=(view.get("byteStride",dt.itemsize*width),dt.itemsize))
            scale=np.iinfo(dt).max if dt.kind=="u" else 1.
            rgb=arr[:,:3].astype(float)/scale
            luminance=rgb@np.array([.30,.57,.13])
            # Lift dark painted pieces and snap midtones into coordinated colour bands.
            color=np.clip((luminance[:,None]+(rgb-luminance[:,None])*1.14)*1.08+.012,0.,1.)
            color=.75*color+.25*np.round(color*16)/16
            arr[:,:3]=np.rint(color*scale) if scale!=1 else color
            if "min" in attr:attr["min"]=arr.min(axis=0).tolist()
            if "max" in attr:attr["max"]=arr.max(axis=0).tolist()
    if not seen:return False
    for mat in doc.get("materials",[]):
        surface=mat.setdefault("pbrMetallicRoughness",{})
        metal="metal" in mat.get("name","").lower()
        surface.update(metallicFactor=.34 if metal else .0,roughnessFactor=.36 if metal else .61)
    art["toyFinish"]=1
    header=json.dumps(doc,separators=(",",":")).encode()
    header+=b" "*(-len(header)%4)
    tmp=path.with_suffix(".glb.tmp")
    tmp.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(payload),len(header),0x4e4f534a)+header
                    +struct.pack("<II",len(payload),0x004e4942)+payload)
    tmp.replace(path)
    return True


if __name__=="__main__":
    print("TOY_SET_FINISH",sum(finish(f) for f in (ROOT/"games").glob("*/assets/*/*.glb")),flush=True)
