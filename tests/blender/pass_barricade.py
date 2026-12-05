"""Build the repairable mountain pass barricade in Blender 4.5."""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "games/cultivation/hill_farm/art/pass_barricade.glb"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def material(name, color, metal=0.0):
    paint = bpy.data.materials.new(name)
    paint.diffuse_color = (*color, 1.0)
    paint.use_nodes = True
    shader = paint.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = 0.75 if not metal else 0.46
    shader.inputs["Metallic"].default_value = metal
    return paint


cedar = [material("Cedar stave %d" % index, tint) for index, tint in enumerate(
    [(0.24,.119,.054),(.33,.17,.073),(.39,.209,.092),(.26,.134,.069)])]
endgrain = material("Cut cedar",(.49,.29,.128))
rail = material("Weathered cross rails",(.19,.096,.051))
iron = material("Worn blue iron",(.12,.155,.17),.62)
rope = material("Hemp lashings",(.56,.377,.168))


def log(a, b, base_radius, tip_radius, bark, sides=11):
    a, b = Vector(a), Vector(b)
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=base_radius, radius2=tip_radius,
                                   depth=(b-a).length, location=(a+b)/2)
    obj = bpy.context.object
    obj.rotation_euler = (b-a).to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(bark)
    if bark in cedar:
        obj.data.materials.append(endgrain)
        for polygon in obj.data.polygons:
            if polygon.normal.z > .28:
                polygon.material_index = 1


rng = random.Random(108)
for index in range(15):
    x = -2.9 + index * .413
    height = rng.uniform(1.42,1.81)
    depth = rng.uniform(-.085,.085)
    tilt = rng.uniform(-.07,.07)
    log((x,depth,0),(x+tilt,depth-.14,height-.28),.218,.192,rng.choice(cedar))
    log((x+tilt,depth-.14,height-.31),(x+tilt+.04,depth-.21,height),.196,.008,endgrain)
for z in (.44,1.08):
    for side in (-1,1):
        log((-3.12,side*.254,z),(3.12,side*.254,z+.027),.116,.109,rail,12)
for x in (-2.42,-.80,.80,2.42):
    log((x,.80,0),(x,.09,1.27),.122,.134,cedar[0])
    for z in (.44,1.08):
        for side in (-1,1):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=6,location=(x,side*.372,z))
            stud=bpy.context.object
            stud.scale=(.058,.029,.058)
            stud.data.materials.append(iron)
        for loop in range(3):
            bpy.ops.mesh.primitive_torus_add(major_segments=16,minor_segments=6,
                                            major_radius=.265,minor_radius=.023,
                                            location=(x,.03,z+loop*.036-.036))
            lash=bpy.context.object
            lash.scale=(.84,1.35,1)
            lash.rotation_euler.x=math.radians(13)
            lash.data.materials.append(rope)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.join()
bpy.context.object.name = "Mountain pass barricade"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",use_selection=True)
