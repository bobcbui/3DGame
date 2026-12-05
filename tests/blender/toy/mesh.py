"""Build small bevelled toy parts in game coordinates and write an indexed glTF with rigid joint weights."""
import json
import struct
from collections import defaultdict
from pathlib import Path

import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector


class Model:
    def __init__(self, bones=()):
        self.bones = bones
        self.rest = []
        self.joints = {}
        for i, (name, parent, offset) in enumerate(bones):
            self.rest.append(Vector(offset) + (self.rest[parent] if parent >= 0 else Vector((0, 0, 0))))
            self.joints[name] = i
        self.surfaces = defaultdict(list)

    def box(self, center, size, color, radius=.012, angle=(0, 0, 0), bone=None, role="Paint", group="Geometry"):
        mesh = bmesh.new()
        bmesh.ops.create_cube(mesh, size=1)
        for v in mesh.verts:
            v.co = Vector(tuple(x * s for x, s in zip(v.co, size)))
        if radius:
            bmesh.ops.bevel(mesh, geom=list(mesh.edges), offset=min(radius, min(size)*.43), segments=1, affect='EDGES')
        bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
        mesh.normal_update()
        rotation = Euler(angle).to_matrix()
        rgb = tuple(int(color[i:i+2], 16) / 255 for i in (0, 2, 4))
        linear = tuple(round(255 * (v / 12.92 if v <= .04045 else ((v+.055)/1.055)**2.4)) for v in rgb)
        batch = self.surfaces[(group, role)]
        for f in mesh.faces:
            normal = tuple(round(x, 6) for x in rotation @ f.normal)
            for v in f.verts:
                point = tuple(round(x, 6) for x in (rotation @ v.co + Vector(center)))
                batch.append((point, normal, (*linear,255), self.joints.get(bone,0)))
        mesh.free()

    def write(self, path, expressions=False):
        data = bytearray()
        doc = {"asset":{"version":"2.0","generator":"Loli Universe / Blender toy workshop"},"scene":0,
               "scenes":[{"nodes":[]}],"nodes":[],"meshes":[],"materials":[],"accessors":[],"bufferViews":[]}
        def field(values, dtype, components, kind, bounds=False):
            arr = np.asarray(values, dtype=dtype).reshape(-1, components)
            data.extend(bytes(-len(data)%4))
            view = {"buffer":0,"byteOffset":len(data),"byteLength":arr.nbytes}
            data.extend(arr.tobytes())
            idx = len(doc["accessors"])
            attr = {"bufferView":len(doc["bufferViews"]),"componentType":kind,"count":len(arr),
                    "type":{1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4",16:"MAT4"}[components]}
            if bounds:
                attr.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
            doc["bufferViews"].append(view)
            doc["accessors"].append(attr)
            return idx
        for i,(name,parent,offset) in enumerate(self.bones):
            doc["nodes"].append({"name":name,"translation":offset})
            if parent < 0: doc["scenes"][0]["nodes"].append(i)
            else: doc["nodes"][parent].setdefault("children",[]).append(i)
        if self.bones:
            inverses = [np.asarray(Matrix.Translation(-v)).T.flatten() for v in self.rest]
            doc["skins"] = [{"joints":list(range(len(self.bones))),"inverseBindMatrices":field(inverses,"<f4",16,5126)}]
        groups = {}
        names = {}
        for (group,role),triangles in self.surfaces.items():
            if group not in groups:
                groups[group] = {"name":group,"primitives":[]}
                node = {"name":group,"mesh":len(doc["meshes"])}
                if self.bones: node["skin"]=0
                doc["scenes"][0]["nodes"].append(len(doc["nodes"]))
                doc["nodes"].append(node)
                doc["meshes"].append(groups[group])
            if role not in names:
                names[role]=len(doc["materials"])
                doc["materials"].append({"name":role,"pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.58}})
            vertices=list(dict.fromkeys(triangles))
            lookup={v:i for i,v in enumerate(vertices)}
            pos,norm,col,joints=zip(*vertices)
            attrs={"POSITION":field(pos,"<f4",3,5126,True),"NORMAL":field(norm,"<f4",3,5126),
                   "COLOR_0":field(col,"u1",4,5121),"TEXCOORD_0":field([(x,y) for x,y,z in pos],"<f4",2,5126)}
            doc["accessors"][attrs["COLOR_0"]]["normalized"]=True
            if self.bones:
                attrs["JOINTS_0"]=field([(j,0,0,0) for j in joints],"<u2",4,5123)
                attrs["WEIGHTS_0"]=field([(1,0,0,0)]*len(joints),"<f4",4,5126)
            primitive={"attributes":attrs,"indices":field([lookup[t] for t in triangles],"<u4",1,5125),"material":names[role]}
            if expressions and group=="Face":
                groups[group]["extras"]={"targetNames":["Blink","EyesWide","BrowLift","BrowKnit"]}
                y=self.rest[self.joints["J_Bip_C_Head"]].y+.092
                primitive["targets"]=[]
                for pose in range(4):
                    shift=np.zeros((len(pos),3))
                    if ("Eye" in role or "Pupil" in role) and pose<2:
                        shift[:,1]=(np.array(pos)[:,1]-y)*(-.95 if pose==0 else .24)
                    if "Brow" in role and pose>=2: shift[:,1]=.014 if pose==2 else -.009
                    primitive["targets"].append({"POSITION":field(shift,"<f4",3,5126,True)})
            groups[group]["primitives"].append(primitive)
        data.extend(bytes(-len(data)%4))
        doc["buffers"]=[{"byteLength":len(data)}]
        header=json.dumps(doc,separators=(",",":")).encode()
        header+=b" "*(-len(header)%4)
        path=Path(path)
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(data),len(header),0x4e4f534a)+header
                         +struct.pack("<II",len(data),0x004e4942)+data)
