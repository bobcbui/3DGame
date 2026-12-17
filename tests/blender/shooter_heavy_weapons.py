"""Bake original first-person weapon props and the rooftop emplacement."""
import math
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[2] / "content/models/source/props"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def paint(name, color, roughness, metal=0.0):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    return material


iron = paint("Gunmetal",(.074,.10,.12),.36,.63)
steel = paint("Chamfered dark steel",(.135,.18,.194),.34,.72)
teal = paint("Storm blue enamel",(.065,.20,.24),.49,.27)
khaki = paint("Olive baked finish",(.24,.255,.145),.55,.22)
rubber = paint("Worn rubber",(.043,.055,.058),.81)
brass = paint("Warm milled trim",(.57,.36,.112),.46,.55)
chalk = paint("Workshop markings",(.64,.68,.55),.58)
ring = paint("Bore interior",(.025,.029,.032),.68,.3)


def block(x,y,z,w,h,d,material,bevel=.010):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    obj=bpy.context.object
    obj.dimensions=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        modifier=obj.modifiers.new("Edge radius","BEVEL")
        modifier.width=bevel
        modifier.segments=2
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.data.materials.append(material)
    return obj


def tube(x,y,z,radii,length,material,axis="Z",sides=20):
    a,b=radii
    bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=a,radius2=b,depth=length,location=(x,-z,y))
    obj=bpy.context.object
    if axis=="Z": obj.rotation_euler.x=math.pi/2
    if axis=="X": obj.rotation_euler.y=math.pi/2
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        if face.loop_total==4: face.use_smooth=True
    return obj


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    obj=bpy.context.object
    obj.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",use_selection=True)
    bpy.data.objects.remove(obj,do_unlink=True)


# Light machine gun. Grip and removable box use the common game pose.
block(0,-.047,.011,.067,.136,.072,rubber,.016)
block(0,.043,-.107,.107,.120,.334,khaki,.014)
block(0,.101,-.123,.093,.030,.321,iron)
block(0,.036,.121,.110,.106,.135,iron)
block(0,.021,.197,.082,.121,.052,rubber)
block(0,.038,-.331,.102,.097,.211,teal)
tube(0,.056,-.502,(.017,.015),.246,iron)
tube(0,.056,-.619,(.027,.027),.091,steel)
tube(0,.056,-.671,(.017,.017),.012,ring)
for side in [-1,1]:
    for i in range(7):
        block(side*.050,.055,-.242-i*.025,.012,.014,.014,steel,.0025)
    block(side*.053,.052,-.107,.011,.036,.097,iron,.004)
    for i in range(3):
        block(side*.058,.044,-.071-i*.02,.004,.006,.013,chalk,.0004)
    block(side*.026,.124,-.009,.014,.020,.023,iron,.002)
block(0,.124,-.415,.038,.018,.026,iron,.002)
block(0,.133,-.414,.007,.010,.008,brass,.001)
block(-.030,.002,-.313,.064,.028,.137,rubber,.006)
export("pve_lmg")

block(0,-.054,0,.122,.129,.112,khaki,.020)
block(0,.004,0,.137,.026,.120,iron,.006)
for i in range(4):
    block(-.062,-.029-i*.019,0,.008,.006,.091,steel,.001)
block(0,-.122,-.001,.122,.015,.110,rubber,.003)
export("pve_boxmag")

# Portable rotary. The six fictional barrels are an independent animated prop.
block(0,-.057,.010,.069,.134,.070,rubber,.015)
block(0,.036,-.117,.126,.128,.291,teal,.021)
block(0,.054,.102,.082,.096,.168,steel,.012)
block(0,.047,.181,.098,.108,.043,rubber,.008)
tube(0,.046,-.247,(.077,.077),.131,steel)
tube(0,.046,-.298,(.081,.081),.045,brass)
block(-.042,-.021,-.296,.071,.029,.103,rubber,.009)
block(0,.113,-.070,.082,.027,.096,iron,.008)
block(0,.133,-.099,.018,.019,.009,brass,.002)
for side in [-1,1]:
    block(side*.067,.042,-.155,.012,.056,.148,iron,.005)
    for i in range(4):
        block(side*.074,.044,-.098-i*.029,.004,.013,.010,chalk,.002)
export("pve_rotary")

for z,w,r in [(0,.030,.074),(-.233,.026,.069),(-.359,.034,.073)]:
    tube(0,0,z,(r,r),w,steel)
for i in range(6):
    angle=i*math.tau/6
    x,y=.045*math.cos(angle),.045*math.sin(angle)
    tube(x,y,-.185,(.015,.016),.369,iron,sides=12)
    tube(x,y,-.370,(.018,.018),.039,steel,sides=12)
    tube(x,y,-.391,(.012,.012),.006,ring,sides=12)
tube(0,0,-.194,(.020,.020),.385,khaki)
export("pve_rotor")

tube(0,-.054,0,(.052,.052),.149,teal,axis="X",sides=24)
for side in [-1,1]:
    tube(side*.078,-.054,0,(.043,.043),.018,steel,axis="X")
    tube(side*.092,-.054,0,(.025,.025),.009,brass,axis="X")
block(0,.005,0,.101,.033,.078,iron,.005)
export("pve_drum")

# Fixed mount. This stays in the world while the viewmodel supplies the hands.
tube(0,.092,0,(.46,.38),.183,iron,axis="Y")
tube(0,.27,0,(.28,.22),.27,steel,axis="Y")
tube(0,.681,0,(.148,.13),.67,teal,axis="Y")
tube(0,1.027,0,(.23,.188),.175,steel,axis="Y")
tube(0,1.147,0,(.16,.15),.112,brass,axis="Y")
for i in range(4):
    a=math.tau*i/4+math.pi/4
    block(.38*math.cos(a),.074,-.38*math.sin(a),.154,.15,.154,steel,.009)
    tube(.38*math.cos(a),.149,-.38*math.sin(a),(.035,.035),.026,brass,axis="Y",sides=8)
block(.33,.347,.07,.236,.448,.38,khaki,.020)
block(.33,.47,-.124,.169,.043,.012,brass,.003)
export("pve_emplacement")
