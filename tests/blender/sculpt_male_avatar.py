"""Bake a masculine bind mesh while preserving the shared VRM weights, UVs and bone names.

Run with Blender 4.5 in background mode. The source is the project's CC0 Shino rig.
GLB accessors are written directly so the VRM expression names and original skin remain intact.
"""
import json
import math
import struct
import sys
from pathlib import Path
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from rosewatch_tailoring import tailor

ROOT = Path(__file__).resolve().parents[2] / "content/models/source/characters"
SOURCE = ROOT / "Sendagaya_Shino.glb"
OUTPUT = ROOT / "Rosewatch_Adventurer.glb"


def ease(a, b, v):
    t = max(0.0, min(1.0, (v-a)/(b-a)))
    return t*t*(3-2*t)


def adult_head(p):
    x,y,z = p
    return .943*x, 1.450+(y-1.450)*.905, .009+(z-.009)*.96


def face(p):
    x,y,z=p
    front = ease(-.028,-.084,z)
    mandible = math.exp(-((y-1.422)/.032)**2-((abs(x)-.054)/.052)**2)
    cheek = math.exp(-((y-1.465)/.037)**2-((abs(x)-.076)/.026)**2)
    temple = ease(1.517,1.585,y)
    x *= 1.004 + .195*mandible - .083*cheek - .032*temple
    ear = ease(.084,.111,abs(x))*math.exp(-((y-1.479)/.055)**4)*ease(-.084,-.037,z)
    x *= 1-.081*ear
    y -= .12*(y-1.479)*ear
    chin = math.exp(-((y-1.397)/.032)**2-(x/.060)**4)
    y -= .019*chin + .004*mandible
    z -= .006*chin*front
    eye_x,eye_y=abs(x)-.042,y-1.477
    eyes=math.exp(-(eye_x/.039)**4-(eye_y/.039)**4)*front
    y -= .31*eye_y*eyes
    y += .084*eye_x*eyes
    x -= math.copysign(1.0,x)*.038*eye_x*eyes
    brow = math.exp(-((y-1.503)/.020)**2-((abs(x)-.041)/.041)**2)
    y -= .13*(y-1.504)*brow*front
    bridge = math.exp(-((y-1.473)/.033)**2-(x/.014)**2)
    tip = math.exp(-((y-1.454)/.017)**2-(x/.020)**2)
    z -= front*(.005*brow+.009*bridge+.008*tip)
    return adult_head((x,y,z))


def body(p):
    x,y,z=p
    if y > 1.352:
        shaped = face(p)
        w = ease(1.352,1.414,y)
        return tuple(a+(b-a)*w for a,b in zip(p,shaped))
    # Keep hands, feet and skinned leg joints at their shared attachment points.
    core = 1-ease(.152,.31,abs(x))
    shoulder = math.exp(-((y-1.277)/.105)**2)*core
    hip = math.exp(-((y-.908)/.125)**2)*core
    waist = math.exp(-((y-1.026)/.105)**2)*core
    neck = math.exp(-((y-1.343)/.044)**2)*math.exp(-(x/.086)**4)
    chest = math.exp(-((y-1.163)/.089)**4-(x/.131)**4)
    x *= 1.0+.072*shoulder-.075*hip+.055*waist+.102*neck
    z += .035*chest*ease(-.065,-.133,z)
    return x,y,z


SCALP = Vector((0,1.518,.014))


def scalp_point(angle, slope, lift=0.0):
    front = max(0,math.cos(angle))
    shape = Vector((.096*math.sin(angle)*math.sin(slope),.123*math.cos(slope),
                    -(.098+.022*front)*math.cos(angle)*math.sin(slope)))
    return SCALP + shape + shape.normalized()*lift


def cap_geometry(style):
    winding, rings=48,18
    vertices,uv,faces=[],[],[]
    for ring in range(rings+1):
        t=max(.002,ring/rings)
        for side in range(winding):
            u=side/winding
            angle=(u-.5)*math.tau
            edge=1.225+.705*ease(.30,1.67,abs(angle))+.31*ease(1.63,2.87,abs(angle))
            edge += (.048 if style == 1 else .071)*math.sin(6*angle+.4)
            edge -= .062*math.exp(-((angle+(.42 if style==2 else -.32))/.28)**2)
            back=ease(1.56,2.63,abs(angle))
            lift=(.000 if style==1 else .003)+.005*back*ease(.26,.88,t)
            vertices.append(scalp_point(angle,(edge+.071*back)*t,lift))
            uv.append((u,t))
            if ring<rings:
                # Hair is shaded in bind space. Share vertices at the back so
                # the rig and the LOD simplifier cannot pull the seam apart.
                i=ring*winding+side
                j=ring*winding+(side+1)%winding
                faces.append((i,j,j+winding,i+winding))
    return vertices,uv,faces


def spline(points,t):
    scaled=t*(len(points)-1)
    i=min(int(scaled),len(points)-2)
    t=scaled-i
    a,b,c,d=(points[max(0,i-1)],points[i],points[i+1],points[min(i+2,len(points)-1)])
    return .5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)


def add_lock(geometry, points, breadth, thickness, roll=0.0):
    vertices,uv,faces=geometry
    points=[Vector(p) for p in points]
    start=len(vertices)
    rings,sides=15,10
    for r in range(rings+1):
        t=r/rings
        center=spline(points,t)
        tangent=(spline(points,min(1,t+.008))-spline(points,max(0,t-.008))).normalized()
        radial=(center-SCALP).normalized()
        crest=(radial-tangent*radial.dot(tangent)).normalized()
        width_axis=tangent.cross(crest).normalized()
        crest=crest*math.cos(roll*t)+width_axis*math.sin(roll*t)
        width_axis=tangent.cross(crest).normalized()
        taper=.025+.975*(.46+.54*math.sin(math.pi*t*.86+.26))*(1-ease(.54,1.0,t))
        for side in range(sides+1):
            s=side/sides
            ang=(s-.5)*math.tau
            ridge=1+.12*math.cos(ang*3+3*t)
            point=center+taper*(width_axis*(math.sin(ang)*breadth)+crest*(math.cos(ang)*thickness*ridge))
            vertices.append(point)
            uv.append((s,t))
            if r<rings and side<sides:
                i=start+r*(sides+1)+side
                faces.append((i,i+sides+1,i+sides+2,i+1))


def strand_geometry(style):
    geometry=([],[],[])
    # Crown and nape follow the skull; the hand-placed front locks carry the silhouette.
    for i in range(17):
        angle=-math.pi+(i+.4)*math.tau/17
        if abs(angle)<.59:
            continue
        sweep=(.28 if style==0 else .14 if style==1 else .42)*(1 if angle>0 else -1)
        tail=1.73+.33*ease(.9,2.9,abs(angle)) + (.08 if style==2 else -.10 if style==1 else 0)
        points=[scalp_point(angle-sweep,.30,-.005),scalp_point(angle-sweep*.75,.81,.009),
                scalp_point(angle-sweep*.21,tail*.78,.009),scalp_point(angle,tail,.004)]
        add_lock(geometry,points,.021 if style==1 else .027,.007 if style==1 else .011,sweep)
    for i,(root,tip,width) in enumerate((
        ((-.052,1.626,-.036),(-.086,1.548,-.078),.016),
        ((-.046,1.635,-.050),(-.058,1.531,-.105),.019),
        ((-.044,1.643,-.054),(-.008,1.553,-.116),.023),
        ((-.031,1.647,-.041),(.041,1.542,-.112),.024),
        ((-.010,1.645,-.027),(.070,1.531,-.103),.024),
        ((.012,1.641,-.019),(.088,1.521,-.081),.021),
        ((.035,1.632,-.010),(.104,1.490,-.059),.019),
        ((.066,1.607,.006),(.105,1.476,-.029),.015),
    )):
        root,tip=Vector(root),Vector(tip)
        if style==1:
            tip.y+=.022 if i<6 else .015
            tip.x*=.93
            root.y-=.011
        if style==2:
            root.y+=.004
            tip.x=-tip.x*.91
            root.x=-root.x
            tip.y+=.008*math.sin(i*1.9)-.012
        middle=root.lerp(tip,.43)+Vector((-.019 if style==2 else .022,.027,-.027))
        bend=root.lerp(tip,.78)+Vector((-.006 if style==2 else .006,.023,-.012))
        embedded=root.lerp(SCALP,.23)
        add_lock(geometry,[embedded,root,middle,bend,tip],width*(.82 if style==1 else 1),.010 if style==1 else .013,(-.3 if style==2 else .28))
    for i in range(5):
        f=i/4
        flip=-1 if style==2 else 1
        start=Vector((flip*(-.052+.041*f),1.635-.014*(style==1),-.057+.005*f))
        center=Vector((flip*(-.036+.077*f),1.629-.016*(style==1),-.096+.017*f))
        tip=Vector((flip*(-.038+.102*f),1.562+.018*(style==1)-.012*(i%2),-.113+.010*f))
        add_lock(geometry,[start.lerp(SCALP,.19),start,center,tip],.008+.004*(i%3),.005,.23*flip)
    # Roots start below the crown and emerge in arcs over the occiput.
    # Project tips away from the ears and stagger them along the collar.
    for i in range(-6,7):
        angle=math.pi+i*.236
        side=math.sin(angle)
        stagger=math.cos(i*2.62+.35)
        sweep=(.15 if style==0 else -.07 if style==1 else -.18)+.09*side
        tip=angle+sweep*.49
        length=(.132,.091,.102)[style]-.032*side**2+.019*stagger
        add_lock(geometry,[
            scalp_point(angle-sweep,.60,-.011),
            scalp_point(angle-sweep*.59,1.25,.010),
            scalp_point(angle,1.79,.016+.004*stagger),
            scalp_point(angle+sweep*.45,1.79+.51*length/.132,.012),
            Vector((.087*math.sin(tip)+.005*stagger,1.518-length,.015-.079*math.cos(tip)+.008*stagger)),
        ], .024+.003*stagger,.008+.001*stagger,sweep)
    return geometry


def append_accessor(doc,binary,values,fmt,kind,target):
    binary.extend(b"\0"*(-len(binary)%4))
    offset=len(binary)
    for row in values:
        binary.extend(struct.pack("<" + fmt,*row))
    view=len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(binary)-offset,"target":target})
    accessor={"bufferView":view,"componentType":{"f":5126,"H":5123}[fmt[0]],"count":len(values),"type":kind}
    if kind=="VEC3" and fmt=="fff":
        accessor["min"]=[min(row[i] for row in values) for i in range(3)]
        accessor["max"]=[max(row[i] for row in values) for i in range(3)]
    doc["accessors"].append(accessor)
    return len(doc["accessors"])-1


def hair_primitive(doc,binary,geometry,material,head):
    vertices,uv,faces=geometry
    vertices=[adult_head(v) for v in vertices]
    # Blender builds the smooth vertex normals and triangulates each authored ribbon.
    mesh=bpy.data.meshes.new("Rosewatch layered hair")
    mesh.from_pydata(vertices,[],faces)
    for poly in mesh.polygons:
        poly.use_smooth=True
    mesh.update()
    mesh.calc_loop_triangles()
    # Both surfaces use an outward frame. Keep the sampling seam on the underside.
    outward=sum(v.normal.dot(v.co-SCALP) for v in mesh.vertices)>=0
    normals=[tuple(v.normal if outward else -v.normal) for v in mesh.vertices]
    indices=[(i,) for tri in mesh.loop_triangles for i in (tri.vertices if outward else reversed(tri.vertices))]
    bpy.data.meshes.remove(mesh)
    count=len(vertices)
    attrs={"POSITION":append_accessor(doc,binary,vertices,"fff","VEC3",34962),
           "NORMAL":append_accessor(doc,binary,normals,"fff","VEC3",34962),
           "TEXCOORD_0":append_accessor(doc,binary,uv,"ff","VEC2",34962),
           "JOINTS_0":append_accessor(doc,binary,[(head,0,0,0)]*count,"HHHH","VEC4",34962),
           "WEIGHTS_0":append_accessor(doc,binary,[(1.0,0.0,0.0,0.0)]*count,"ffff","VEC4",34962)}
    return {"attributes":attrs,"indices":append_accessor(doc,binary,indices,"H","SCALAR",34963),"material":material,"mode":4}


def replace_hair(doc,binary):
    old_node=next(i for i,node in enumerate(doc["nodes"]) if node.get("mesh")==2)
    group=next(node for node in doc["nodes"] if old_node in node.get("children",[]))
    joint=next(i for i,node in enumerate(doc["nodes"]) if node["name"]=="J_Bip_C_Head")
    skin=doc["nodes"][old_node]["skin"]
    head=doc["skins"][skin]["joints"].index(joint)
    doc["meshes"][1]["primitives"]=[p for p in doc["meshes"][1]["primitives"] if p["material"]!=14]
    materials=[]
    for name in ("Rosewatch_HairBack_HAIR","Rosewatch_Locks_HAIR"):
        materials.append(len(doc["materials"]))
        doc["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorFactor":[.54,.48,.44,1],"roughnessFactor":.56,"metallicFactor":0}})
    for style in range(3):
        cap=hair_primitive(doc,binary,cap_geometry(style),materials[0],head)
        locks=hair_primitive(doc,binary,strand_geometry(style),materials[1],head)
        mesh={"name":f"RosewatchHairMesh{style}","primitives":[cap,locks]}
        node={"name":f"MasculineHair{style}","mesh":2 if style==0 else len(doc["meshes"]),"skin":skin}
        if style==0:
            doc["nodes"][old_node]=node
            doc["meshes"][2]=mesh
        else:
            group["children"].append(len(doc["nodes"]))
            doc["nodes"].append(node)
            doc["meshes"].append(mesh)


def align_normal(warp, p, n):
    eps=.00008
    cols=[]
    for i in range(3):
        a,b=list(p),list(p)
        a[i]-=eps
        b[i]+=eps
        cols.append(Vector(warp(b))-Vector(warp(a)))
    x,y,z=cols
    result=y.cross(z)*n[0]+z.cross(x)*n[1]+x.cross(y)*n[2]
    return tuple(result.normalized()) if result.length_squared else n


def read_file():
    raw=SOURCE.read_bytes()
    size,kind=struct.unpack_from("<I4s",raw,12)
    assert kind==b"JSON"
    doc=json.loads(raw[20:20+size])
    binary=bytearray(raw[28+size:])
    return doc,binary


def rewrite():
    doc,binary=read_file()
    updated=set()
    source_positions={}
    geometry=(face,body)
    for mesh,warp in zip(doc["meshes"],geometry):
        for primitive in mesh["primitives"]:
            pos=primitive["attributes"]["POSITION"]
            if pos not in source_positions:
                source_positions[pos]=write_accessor(doc,binary,pos,warp)
            raw,shaped=source_positions[pos]
            # Normals use the inverse transpose of the sculpt's local frame.
            normal=primitive["attributes"].get("NORMAL")
            if normal is not None and normal not in updated:
                write_accessor(doc,binary,normal,lambda p,i:align_normal(warp,raw[i],p),indexed=True)
                updated.add(normal)
            for target in primitive.get("targets",[]):
                accessor=target.get("POSITION")
                if accessor is None or accessor in updated:
                    continue
                def delta(values,i):
                    old=raw[i]
                    sculpted=warp(tuple(a+b for a,b in zip(old,values)))
                    return tuple(a-b for a,b in zip(sculpted,shaped[i]))
                write_accessor(doc,binary,accessor,delta,indexed=True)
                updated.add(accessor)
    replace_hair(doc,binary)
    tailor(doc,binary,append_accessor)
    binary=share_textures(doc,binary)
    # Retain the source credit and distinguish the derivative in asset browsers.
    doc["asset"]["extras"]={"title":"Rosewatch Adventurer","sculpt":"MORPH"}
    payload=json.dumps(doc,ensure_ascii=True,separators=(",",":")).encode()
    payload+=b" "*(-len(payload)%4)
    binary+=b"\0"*(-len(binary)%4)
    chunks=struct.pack("<I4s",len(payload),b"JSON")+payload+struct.pack("<I4s",len(binary),b"BIN\0")+binary
    OUTPUT.write_bytes(struct.pack("<4sII",b"glTF",2,len(chunks)+12)+chunks)
    print("MASCULINE_BIND_MESH_OK",len(binary))


def share_textures(doc,binary):
    """Reference the same surface textures as Shino instead of packaging a second copy."""
    image_views=set()
    for i,image in enumerate(doc["images"]):
        image_views.add(image.pop("bufferView"))
        stem=f"Sendagaya_Shino_{image['name']}"
        alternate=ROOT/f"{stem}_{i}.png"
        source=alternate if alternate.exists() else ROOT/f"{stem}.png"
        assert source.is_file(),source
        image["uri"]=source.name
        image.pop("mimeType",None)
    mapping={}
    retained=[]
    new_data=bytearray()
    for i,view in enumerate(doc["bufferViews"]):
        if i in image_views:
            continue
        mapping[i]=len(retained)
        source=view.get("byteOffset",0)
        size=view["byteLength"]
        new_data+=b"\0"*(-len(new_data)%4)
        view["byteOffset"]=len(new_data)
        retained.append(view)
        new_data+=binary[source:source+size]
    for accessor in doc["accessors"]:
        if "bufferView" in accessor:
            accessor["bufferView"]=mapping[accessor["bufferView"]]
    doc["bufferViews"]=retained
    doc["buffers"][0]["byteLength"]=len(new_data)
    return new_data


def write_accessor(doc,binary,index,operation,indexed=False):
    accessor=doc["accessors"][index]
    view=doc["bufferViews"][accessor["bufferView"]]
    assert accessor["componentType"]==5126 and accessor["type"]=="VEC3" and "sparse" not in accessor
    offset=view.get("byteOffset",0)+accessor.get("byteOffset",0)
    stride=view.get("byteStride",12)
    raw=[]; shaped=[]
    for i in range(accessor["count"]):
        location=offset+stride*i
        p=struct.unpack_from("<fff",binary,location)
        new=operation(p,i) if indexed else operation(p)
        raw.append(p); shaped.append(new)
        struct.pack_into("<fff",binary,location,*new)
    if "min" in accessor:
        accessor["min"]=[min(v[i] for v in shaped) for i in range(3)]
    if "max" in accessor:
        accessor["max"]=[max(v[i] for v in shaped) for i in range(3)]
    return raw,shaped


if __name__ == "__main__":
    try:
        rewrite()
    except Exception:
        import os
        import traceback
        log = os.environ.get("MORPH_BAKE_LOG")
        if log:
            Path(log).write_text(traceback.format_exc(), encoding="utf-8")
        raise
