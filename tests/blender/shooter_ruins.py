"""Bake the angular concrete terraces and weathered steel of Giant Ruins."""
import json
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

CONTENT = Path(__file__).resolve().parents[2] / "content"
LAYOUT = json.loads((CONTENT / "tables/source/ruin_layout.json").read_text(encoding="utf-8"))
OUT = CONTENT / "models/ruin_district.glb"
rng = random.Random(4471)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def paint(name, color, rough=.83, metal=0.0, glow=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = glow
    return mat


concrete = [paint("Concrete " + str(i), c) for i, c in enumerate(
    [(.22,.24,.222),(.275,.263,.226),(.169,.192,.185),(.251,.236,.208)])]
brick = [paint("Kiln brick " + str(i), c) for i, c in enumerate(
    [(.31,.126,.081),(.42,.181,.10),(.25,.116,.079)])]
steel = paint("Oxidized steel",(.116,.139,.141),.66,.34)
void = paint("Dark window shaft",(.038,.047,.043),.92)
drab = paint("Dusty teal enamel",(.095,.228,.225),.68,.24)
gold = paint("Amber anti-slip paint",(.68,.38,.115),.67)
red = paint("Red emergency signal",(.82,.072,.058),.46,.12,.55)
cyan = paint("Supply station lights",(.115,.80,.67),.4,0,.75)


def box(x,y,z,w,h,d,mat,bevel=.04):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    ob=bpy.context.object
    ob.dimensions=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        mod=ob.modifiers.new("Rounded concrete edges","BEVEL")
        mod.width=bevel
        mod.segments=2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.materials.append(mat)
    return ob


def beam(a,b,width,mat):
    a,b=Vector((a[0],-a[2],a[1])),Vector((b[0],-b[2],b[1]))
    bpy.ops.mesh.primitive_cube_add(size=1,location=(a+b)/2)
    ob=bpy.context.object
    ob.scale=(width,width,(b-a).length)
    ob.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler()
    ob.data.materials.append(mat)


def fracture(x,y,z,width,depth,height,mat):
    """One rough, asymmetric chunk with a split crest and spalled edges."""
    verts = [(-.51,-.46,0),(.46,-.58,0),(.57,.45,0),(-.48,.52,0),
             (-.44,-.38,.58),(.32,-.50,.8),(.45,.41,.62),(-.55,.37,.92),
             (-.14,-.08,1.15),(.29,.25,.93)]
    faces = [(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),
             (4,5,8),(5,6,9),(5,9,8),(6,7,9),(7,8,9),(7,4,8)]
    mesh=bpy.data.meshes.new("Broken aggregate")
    mesh.from_pydata([(a*width,b*depth,c*height) for a,b,c in verts],[],faces)
    mesh.update()
    chunk=bpy.data.objects.new("Spalled slab",mesh)
    bpy.context.collection.objects.link(chunk)
    chunk.location=(x,-z,y)
    chunk.rotation_euler.z=rng.uniform(-.45,.45)
    for paint in [mat,concrete[2],concrete[1]]:
        mesh.materials.append(paint)
    for face in mesh.polygons:
        if face.index>4:
            face.material_index=1+face.index%2


for i,(x,z,w,d,h) in enumerate(LAYOUT["walls"]):
    box(x,h*.5,z,w,h,d,concrete[i%4],.085)
    long = max(w,d)
    along_x = w>=d
    view_face = -math.copysign(1,z if along_x else x)
    for idx in range(int(long/3.6)):
        walk=(idx+.5)*3.6-long*.5
        px=x+walk if along_x else x+view_face*w*.5
        pz=z+view_face*d*.5 if along_x else z+walk
        for floor in range(1,int(h//2.4)+1):
            y=floor*2.36
            box(px,y,pz,1.85 if along_x else .15,1.39,.15 if along_x else 1.85,void)
            box(px,y-.74,pz,2.11 if along_x else .24,.12,.24 if along_x else 2.11,concrete[1])
            if (idx+floor+i)%3:
                box(px,y,pz,.078,1.36,.08 if along_x else .91,concrete[2],0)
            if (idx+floor+2*i)%4==1:
                shift=(.51 if along_x else .0)
                box(px+shift,y+.17,pz+(.0 if along_x else .50),.22 if along_x else .26,1.04, .26 if along_x else .22,concrete[2])
                beam((px-.61 if along_x else px,y+.55,pz-.53 if not along_x else pz),
                     (px+.71 if along_x else px,y+.41,pz+.62 if not along_x else pz),.072,steel)
        if rng.random()<.86:
            cap_x=x+walk if along_x else x
            cap_z=z if along_x else z+walk
            fracture(cap_x,h-.34,cap_z,2.8 if along_x else w, d if along_x else 2.9,rng.uniform(.54,2.2),rng.choice(brick+concrete))
            if idx%3==0:
                beam((cap_x,h-.16,cap_z),(cap_x+.26,h+1.32,cap_z-.38),.044,steel)
    if long>8:
        zface=z+view_face*(d*.5+.09) if along_x else z
        xface=x+view_face*(w*.5+.09) if not along_x else x
        for idx in range(int(long/1.8)):
            walk=(idx+.5)*1.8-long*.5
            px=xface+walk if along_x else xface
            pz=zface if along_x else zface+walk
            if rng.random()<.48:
                y=rng.uniform(.08,1.2)
                fracture(px,y,pz,1.48 if along_x else .31,.31 if along_x else 1.48,rng.uniform(.34,1.16),rng.choice(brick))


for i,(x,z,w,d,h) in enumerate(LAYOUT["cover"]):
    floor=0.0
    box(x,floor+h*.5,z,w,h,d,concrete[i%4],.1)
    box(x,floor+h-.29,z,w+.032,.115,d+.03,drab if i%3 else gold,.014)
    for sign in (-1,1):
        box(x+sign*(w*.5-.19),floor+h*.50,z,.105,h+.05,d+.03,steel,.018)
    if i%3==0:
        for j in range(3):
            piece=box(x+rng.uniform(-w*.44,w*.44),floor+h+.06,z+rng.uniform(-d*.4,d*.4),.32,.19,.35,rng.choice(brick))
            piece.rotation_euler.z=rng.uniform(-.8,.8)
    for j in range(5 if d>=6 else 3):
        offset=(j+.5)/(5 if d>=6 else 3)-.5
        edge_x=x+w*.45 if d>=6 else x+w*offset
        edge_z=z+d*offset if d>=6 else z-d*.44
        fracture(edge_x,floor+.08,edge_z,rng.uniform(.35,.68),rng.uniform(.33,.63),
                 rng.uniform(.25,.78),rng.choice(concrete+brick))


def deck_point(deck, x, z, lift=0.0):
    _, north, _, south = deck["rect"]
    low, high = deck["y"]
    return (x, low + (high-low)*(z-north)/(south-north) + lift, z)


def deck_slab(deck, rect, material, depth=.54, lift=0.0):
    left, north, right, south = rect
    corners = [(left,north),(left,south),(right,south),(right,north)]
    points = [deck_point(deck,x,z,offset) for offset in (lift,lift-depth) for x,z in corners]
    mesh = bpy.data.meshes.new(deck["id"])
    mesh.from_pydata([(x,-z,y) for x,y,z in points], [],
                     [(0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)])
    mesh.update()
    surface = bpy.data.objects.new(deck["id"],mesh)
    bpy.context.collection.objects.link(surface)
    surface.data.materials.append(material)
    bevel = surface.modifiers.new("Spalled edge bevel", "BEVEL")
    bevel.width = min(.075, depth*.31)
    bevel.segments = 2


def rail_point(deck, edge, coordinate, lift=0.0):
    left, north, right, south = deck["rect"]
    if edge in ("west", "east"):
        return deck_point(deck,left if edge=="west" else right,coordinate,lift)
    return deck_point(deck,coordinate,north if edge=="north" else south,lift)


for index, deck in enumerate(LAYOUT["decks"]):
    left, north, right, south = deck["rect"]
    is_sloped = deck["y"][0] != deck["y"][1]
    deck_slab(deck,deck["rect"],concrete[(index+1)%4])
    for edge, spans in deck["rails"].items():
        for start, finish in spans:
            beam(rail_point(deck,edge,start,-.40), rail_point(deck,edge,finish,-.40), .29, steel)
            count = max(1, math.ceil((finish-start)/2.5))
            for i in range(count+1):
                t = start+(finish-start)*i/count
                beam(rail_point(deck,edge,t,.02),rail_point(deck,edge,t,.92),.095,steel)
                if i%3==0:
                    x,y,z = rail_point(deck,edge,t,.94)
                    box(x,y,z,.14,.074,.14,gold,.012)
            beam(rail_point(deck,edge,start,.88),rail_point(deck,edge,finish,.88),.081,steel)
            beam(rail_point(deck,edge,start,.38),rail_point(deck,edge,finish,.38),.048,steel)
    if is_sloped:
        for x in (left+.42,right-.42):
            a, b = deck_point(deck,x,north,.015), deck_point(deck,x,south,.015)
            beam(a,b,.085,gold)
    else:
        for z in range(math.ceil(north+1.0),int(south-1.0),3):
            deck_slab(deck,[left+.19,z,right-.19,z+.042],concrete[2],.018,.012)
    if deck["id"] in ("north_gallery","south_roof","roof_return"):
        spans=(left+1.1,right-1.1)
        for x in spans:
            for z in (north+.48, south-.48):
                _, y, _ = deck_point(deck,x,z,-.62)
                fracture(x,y,z,1.6,.84,.58,rng.choice(concrete+brick))

jump = next(deck for deck in LAYOUT["decks"] if deck["id"]==LAYOUT["jump"])
left, north, right, south = jump["rect"]
deck_slab(jump,[left+.09,north+.045,right-.09,north+.36],gold,.027,.023)
for x in [left+1.1,(left+right)*.5,right-1.1]:
    for sign in (-1,1):
        beam(deck_point(jump,x,north+.69,.022),deck_point(jump,x+sign*.43,north+1.11,.022),.094,gold)

for i,(x,z,w,d,h) in enumerate(LAYOUT["supports"]):
    box(x,h*.5,z,w,h,d,concrete[2],.065)
    box(x,.17,z,w+.26,.34,d+.26,concrete[0],.07)
    box(x,h-.18,z,w+.16,.36,d+.16,steel,.04)
    for y in (h*.31,h*.61):
        box(x,y,z,w+.035,.11,d+.035,drab,.015)
    direction=-1 if x>0 else 1
    beam((x,h-1.68,z),(x+direction*1.40,h+.02,z),.16,steel)
    if i%3==0:
        fracture(x-.13,h*.75,z-d*.42,.78,.56,.72,brick[0])

left,north,right,south=LAYOUT["pool"]["rect"]
exit_width=LAYOUT["pool"]["ramp_half_width"]
for z in (north,south):
    beam((left,.015,z),(right,.015,z),.24,concrete[2])
    for x in range(int(left)+1,int(right),2):
        box(x,.027,z,.15,.062,.26,drab,.02)
for x in (left,right):
    for a,b in [(north,-exit_width),(exit_width,south)]:
        beam((x,.015,a),(x,.015,b),.24,concrete[2])
        box(x,.10,b if b<0 else a,.34,.22,.43,gold,.035)


for i,(x,z) in enumerate(LAYOUT["gates"]):
    box(x,-.08,z,4.4,.19,3.75,concrete[2])
    for side in (-1,1):
        box(x+side*2.0,1.48,z,.47,2.97,.69,steel)
        box(x+side*1.96,2.24,z+.38,.20,.82,.095,red)
    box(x,3.0,z,4.46,.27,.79,steel)
    box(x,2.98,z+.42,1.20,.104,.10,red)
for x,z,level in LAYOUT["supplies"]:
    y=LAYOUT["step"]*level
    box(x,y+.39,z,1.42,.79,.80,drab)
    box(x,y+.78,z,1.46,.12,.85,steel)
    box(x,y+.58,z+.414,.83,.11,.034,cyan,.006)
    box(x-.49,y+.44,z+.45,.12,.31,.05,gold,.008)

# A distant industrial skyline and edge rubble. All playable collision uses the authored layout.
for i in range(21):
    side=-1 if i%2 else 1
    x=side*rng.uniform(39,62)
    z=rng.uniform(-53,48)
    h=rng.uniform(8.5,25)
    w=rng.uniform(4.0,9.5)
    d=rng.uniform(3.5,9.4)
    box(x,h*.5-.65,z,w,h,d,rng.choice(concrete),.13)
    for j in range(3):
        box(x+rng.uniform(-w*.33,w*.33),h-.4,z+(.30-j*.34)*d,w*.18,1.7,d*.22,rng.choice(brick),.075)
for i in range(62):
    z=rng.uniform(-31,30)
    x=rng.choice([-1,1])*rng.uniform(28.75,30.4)
    piece=box(x,rng.uniform(.10,.20),z,rng.uniform(.18,.52),rng.uniform(.18,.42),rng.uniform(.19,.52),rng.choice(concrete+brick),.07)
    piece.rotation_euler=(rng.uniform(-.18,.18),rng.uniform(-.20,.20),rng.uniform(0,math.tau))
for i in range(38):
    if i<19:
        x=rng.uniform(-23,20)
        z=rng.uniform(-32,-30.2)
    else:
        x=rng.uniform(-26,23)
        z=rng.uniform(29.3,30.7)
    fracture(x,-.06,z,rng.uniform(.35,1.60),rng.uniform(.38,1.42),rng.uniform(.26,1.13),rng.choice(concrete+brick))

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.join()
bpy.context.object.name="Giant Ruins terraces"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",use_selection=True)
