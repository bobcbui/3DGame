"""Make the hill farm's bow, portal, planting ridges and grain in Blender 4.5."""
import math
from pathlib import Path
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "games/cultivation/hill_farm/art"
def paint(name, rgb, metal=0, glow=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    node=m.node_tree.nodes.get("Principled BSDF")
    node.inputs['Base Color'].default_value=(*rgb,1)
    node.inputs['Roughness'].default_value=.46 if metal else .72
    node.inputs['Metallic'].default_value=metal
    if glow:
        node.inputs['Emission Color'].default_value=(*rgb,1)
        node.inputs['Emission Strength'].default_value=glow
    return m

wood=paint("Warm cedar",(.27,.105,.04))
teal=paint("Lacquered teal",(.035,.20,.18))
jade=paint("Gate jade",(.14,.77,.58),.18,.7)
gold=paint("Hammered brass",(.78,.43,.11),.55)
soil=paint("Tilled earth",(.23,.106,.048))
clay=paint("Sunlit clay",(.37,.196,.086))
leaf=paint("Grain leaf",(.18,.43,.105))
green=paint("Green rice",(.36,.62,.13))
seed=paint("Golden grain",(.96,.55,.085))
cord=paint("Linen",(.73,.62,.40))
def finish(obj, mat):
    obj.data.materials.append(mat)
    return obj
def rod(a,b,r1,r2,mat,n=12):
    a,b=Vector(a),Vector(b)
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r1,radius2=r2,depth=(b-a).length,location=(a+b)/2)
    ob=bpy.context.object
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return finish(ob,mat)
def oval(p,size,mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,location=p)
    ob=bpy.context.object
    ob.scale=size
    for poly in ob.data.polygons: poly.use_smooth=True
    return finish(ob,mat)
def block(p,size,mat,bevel):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p)
    ob=bpy.context.object
    ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=ob.modifiers.new("Rounded edges",'BEVEL')
    mod.width=bevel
    mod.segments=2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(ob,mat)
def export(name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
    bpy.ops.object.join()
    obj=bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    obj.name=name
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format='GLB',use_selection=True)
    bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
for side in (-1,1):
    path=[(0,0,0),(.038,0,side*.12),(.11,0,side*.27),(.19,0,side*.48),(.165,0,side*.56)]
    for i,(a,b) in enumerate(zip(path,path[1:])):
        rod(a,b,.034-i*.005,.03-i*.005,wood if i%2==0 else teal)
        oval(b,(.027,.025,.023),gold)
    rod(path[-1],(.169,0,0),.0025,.0025,cord,8)
for i in range(7):rod((0,0,-.083+i*.024),(0,0,-.069+i*.024),.031,.031,cord)
export("reed_bow")
# Rounded ridges taper into the soil at both ends. Their profiles vary along each row.
for i in range(5):
    verts=[]; faces=[]
    for j in range(19):
        u=j/18
        y=3.6*(u-.5)
        taper=.27+.73*min(1,5*min(u,1-u))
        for k in range(9):
            v=k/8
            x=(i-2)*.69+(v-.5)*.67*taper+.026*math.sin(j*.63+i)
            h=.066+(.17+.02*math.sin(j*.87+i))*math.sin(v*math.pi)*taper
            verts.append((x,y,h))
            if j and k:
                a=j*9+k
                faces.append((a-10,a-9,a,a-1))
    mesh=bpy.data.meshes.new("Earth furrow")
    mesh.from_pydata(verts,[],faces)
    furrow=bpy.data.objects.new("Earth furrow",mesh)
    bpy.context.collection.objects.link(furrow)
    finish(furrow,clay if i%2 else soil)
    for face in mesh.polygons:face.use_smooth=True
block((0,0,.015),(3.75,3.85,.12),soil,.13)
for sign in [-1,1]:
    block((sign*1.9,0,.14),(.105,4.02,.25),wood,.03)
    block((0,sign*1.97,.14),(3.82,.1,.25),wood,.03)
export("seedbed")
for ripe in (False,True):
    for k in range(7):
        t=k*2.4
        x,y=math.cos(t)*.16,math.sin(t)*.16
        height=(.65 if ripe else .29)*(1+.1*math.sin(k*3))
        tip=(x*1.6,y*1.6,height)
        rod((x*.5,y*.5,0),tip,.015,.007,green)
        for j in (-1,1):
            blade=oval((x+j*.078,y,height*.42),(.028,.019,height*.28),leaf)
            blade.rotation_euler.y=j*.64
        if ripe:
            end=(tip[0]+.105,tip[1]+.015,height-.085)
            rod(tip,end,.008,.006,seed)
            for j in range(5):
                u=j/4
                oval((tip[0]+.105*u,tip[1]+.017*(-1)**j,height-.085*u-.027),(.025,.018,.051),seed)
    export("golden_rice" if ripe else "rice_shoots")
slate=paint("Celadon roof tile",(.095,.245,.275),.12)
stone=paint("River granite",(.27,.32,.295))
silk=paint("Saffron lantern silk",(.84,.48,.13),0,.15)
for side in (-1,1):
    x=side*1.85
    for low,high,a,b,mat in [(0,.18,.6,.57,stone),(.18,.48,.45,.33,stone),(.48,.60,.33,.35,gold),(.60,3.55,.25,.185,wood)]:
        rod((x,0,low),(x,0,high),a,b,mat,16)
    for h in (.67,2.88,3.45):
        rod((x,0,h),(x,0,h+.08),.27,.26,gold)
    rod((x,0,2.86),(x-side*.61,0,3.61),.13,.095,teal)
    rod((x,-.33,3.52),(x,-.33,3.13),.015,.015,gold)
    oval((x,-.33,2.99),(.135,.135,.21),silk)
    rod((x,-.33,2.83),(x,-.33,2.62),.025,.009,gold)
for side in (-1,1):
    for j in range(32):
        a=-2.48+j*.155
        b=a+.155
        def roof_point(x,y):
            e=(abs(x)/2.48)**3
            return (x,y,4.14-.38*abs(y)+.33*e)
        for y in (-.63,0,.63):
            rod(roof_point(a,y),roof_point(b,y),.045,.045,gold if y==0 else slate,9)
        rod(roof_point(a,0),roof_point(a,side*.65),.107,.09,slate,10)
block((0,0,3.65),(4.64,.42,.23),wood,.045)
for i in range(32):
    a,b=i*math.tau/32,(i+1)*math.tau/32
    rod((1.45*math.cos(a),0,1.87+1.64*math.sin(a)),(1.45*math.cos(b),0,1.87+1.64*math.sin(b)),.069,.069,jade)
export("spirit_gate")
