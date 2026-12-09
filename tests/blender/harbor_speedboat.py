"""Build the original Tidefin runabout with Blender 4.5."""
from pathlib import Path
import math

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "games/harbor/assets/models/tidefin.glb"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def material(name, color, roughness, metallic=0.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return result


ivory = material("Warm pearl marine enamel", (.78, .79, .69), .28, .06)
jade = material("Deep jade painted hull", (.055, .38, .36), .29, .18)
gold = material("Brushed brass accent", (.68, .44, .16), .35, .56)
chrome = material("Brushed nickel", (.60, .64, .64), .29, .64)
wood = material("Oiled honey teak", (.42, .24, .12), .67)
teak_seam = material("Teak seam", (.13, .084, .044), .8)
rubber = material("Graphite rubber", (.041, .061, .066), .71)
seat = material("Warm sand marine vinyl", (.60, .44, .29), .49)
seat_piping = material("Cream seat piping", (.84, .72, .52), .52)
glass = material("Blue tinted windscreen", (.12, .37, .46), .19, .22)
glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .34
glass.surface_render_method = "BLENDED"
instruments = material("Enamel instrument dial", (.09, .24, .26), .22, .20)


def mesh(name, vertices, faces, mat, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    for poly in data.polygons:
        poly.use_smooth = smooth
    return obj


def finish(obj, mat, bevel):
    obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        edge.width = bevel
        edge.segments = 3
        normal = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
    return obj


def block(name, position, size, mat, bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, mat, bevel)


def tube(name, a, b, radius, mat):
    a, b = Vector(a), Vector(b)
    between = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius, depth=between.length, location=(a+b)/2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = between.to_track_quat("Z", "Y")
    return finish(obj, mat, .007)


# y is forward; Blender's glTF exporter maps it to Godot's -Z.
stations = [(-2.35,.80,.31),(-2.03,.96,.28),(-1.42,1.01,.22),(-.75,1.03,.19),
            (0,1.02,.20),(.65,.99,.24),(1.18,.86,.31),(1.67,.69,.42),
            (2.09,.49,.55),(2.42,.25,.67),(2.56,.045,.74)]
loops = []
for y,w,lip in stations:
    keel = -.36 + .46 * max(0,y) / 2.56
    loops.append([(-w,y,lip),(-w*.97,y,lip-.11),(-w*.86,y,keel+.23),(-w*.55,y,keel+.08),
                  (0,y,keel),(w*.55,y,keel+.08),(w*.86,y,keel+.23),(w*.97,y,lip-.11),(w,y,lip)])
verts = [point for ring in loops for point in ring]
faces = []
for i in range(len(loops)-1):
    for j in range(8):
        a = i*9+j
        faces.append((a,a+1,a+10,a+9))
faces.extend((tuple(range(8,-1,-1)), tuple(range(len(verts)-9,len(verts)))))
hull = mesh("Tidefin stepped hull", verts, faces, jade, True)
hull.data.materials.append(ivory)
hull.data.materials.append(gold)
for poly in hull.data.polygons:
    if poly.index < (len(loops)-1)*8:
        poly.material_index = 2 if poly.index % 8 in (0,7) else (1 if poly.index % 8 in (1,6) else 0)

for i in range(len(stations)-1):
    y,w,lip = stations[i]
    ny,nw,nlip = stations[i+1]
    for side in (-1,1):
        mesh("Rounded gunwale", [(side*w,y,lip),(side*w*.85,y,lip+.028),
             (side*nw*.85,ny,nlip+.028),(side*nw,ny,nlip)], [(0,1,2,3)], ivory)
        if i > 4:
            tube("Bow handrail", (side*w*.88,y,lip+.16),(side*nw*.88,ny,nlip+.16),.018,chrome)
    if i >= 6 or i <= 1:
        mesh("Foredeck" if i >= 6 else "Swim deck",
             [(-w*.86,y,lip+.019),(w*.86,y,lip+.019),(nw*.86,ny,nlip+.02),(-nw*.86,ny,nlip+.02)],
             [(0,1,2,3)], ivory if i >= 6 else wood)

block("Cockpit teak decking", (0,-.38,.02), (1.63,2.61,.12), wood,.06)
for i in range(-4,5):
    block("Deck seam", (i*.176,-.38,.084),(.007,2.44,.008),teak_seam,0)
for s in (-1,1):
    x = s*.44
    block("Molded seat plinth", (x,-.60,.22),(.55,.68,.27),ivory)
    block("Upholstered seat base", (x,-.60,.40),(.62,.71,.17),seat,.075)
    rest = block("Upholstered seat back", (x,-.91,.69),(.60,.14,.59),seat,.066)
    rest.rotation_euler.x = -.11
    block("Headrest", (x,-.93,1.00),(.51,.13,.13),seat_piping,.059)
    tube("Passenger grab rail", (s*.76,-.90,.43),(s*.76,-.38,.44),.024,chrome)
    block("Bow deck hatch", (s*.27,1.61,.452),(.36,.38,.058),ivory,.045)
    tube("Cleat", (s*.69,-1.80,.33),(s*.69,-1.58,.33),.032,chrome)
    a,b = Vector((0,.91,.49)),Vector((s*.81,.72,.42))
    c,d = Vector((s*.77,.53,.89)),Vector((0,.68,1.03))
    mesh("Tempered windscreen", [a,b,c,d], [(0,1,2,3)], glass)
    for start,end in ((a,b),(b,c),(c,d)):
        tube("Windscreen surround", start,end,.027,chrome)
block("Helm dashboard",(-.43,.22,.60),(.66,.31,.38),rubber,.047)
block("Helm instruments",(-.43,.057,.68),(.41,.035,.15),instruments,.024)
tube("Wheel column",(-.43,.16,.64),(-.43,-.13,.79),.045,chrome)
bpy.ops.mesh.primitive_torus_add(major_segments=40, minor_segments=9, major_radius=.175, minor_radius=.019,
                                location=(-.43,-.13,.79), rotation=(math.pi/2,0,0))
wheel = bpy.context.object
wheel.name = "Helm wheel"
wheel.data.materials.append(rubber)
for n in range(3):
    theta = n*math.tau/3
    tube("Steering spoke",(-.43,-.13,.79),(-.43+math.cos(theta)*.155,-.13,.79+math.sin(theta)*.155),.010,chrome)
block("Outboard cowl",(0,-2.52,.21),(.64,.57,.70),rubber,.095)
block("Outboard enameled vent",(0,-2.695,.36),(.48,.17,.24),ivory,.055)
tube("Outboard leg",(0,-2.51,.05),(0,-2.59,-.58),.16,rubber)
tube("Propeller hub",(0,-2.68,-.54),(0,-2.78,-.54),.071,chrome)
for n in range(3):
    angle=n*math.tau/3
    tube("Propeller blade",(0,-2.73,-.54),(math.cos(angle)*.21,-2.75,-.54+math.sin(angle)*.21),.035,chrome)

OUT.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_apply=True)
print("HARBOR_SPEEDBOAT_OK", OUT, flush=True)
