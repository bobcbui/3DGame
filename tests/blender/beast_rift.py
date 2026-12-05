"""Build the mountain beast gates' obsidian anchors and double-sided vortex surface."""
import math
import random
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[2] / "games/cultivation/hill_farm/art/beast_rift.glb"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def stone_material(name, color, roughness):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1)
    material.use_nodes = True
    surface = material.node_tree.nodes["Principled BSDF"]
    surface.inputs["Base Color"].default_value = (*color, 1)
    surface.inputs["Roughness"].default_value = roughness
    return material


def mesh_object(name, vertices, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# A flattened, closed lens. Projecting both faces onto the same UV disk keeps
# the spiral intact when the player circles the gate or looks across its edge.
bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=24, location=(0, 0, 2.76))
lens = bpy.context.object
lens.name = "RiftMembrane"
lens.scale = (2.13, .54, 2.62)
uv = lens.data.uv_layers.active.data
for face in lens.data.polygons:
    face.use_smooth = True
    for index in face.loop_indices:
        point = lens.data.vertices[lens.data.loops[index].vertex_index].co
        uv[index].uv = (.5 + .5 * point.x, .5 + .5 * point.z)

rng = random.Random(108)
vertices, faces, surfaces = [], [], []


def splinter(x, y, height, width, lean):
    start = len(vertices)
    sides = 7
    angles = [(i + rng.uniform(-.17, .17)) * math.tau / sides for i in range(sides)]
    radii = [rng.uniform(.80, 1.14) for _ in angles]
    for z, radius in [(0, .65), (.18, 1), (.65, .65), (.91, .23)]:
        for angle, r in zip(angles, radii):
            vertices.append((x + lean*z*z + width*radius*r*math.cos(angle),
                             y + width*.72*radius*r*math.sin(angle),
                             height*z*(1 + .06*math.cos(angle))))
    for layer in range(3):
        for i in range(sides):
            a = start + sides*layer + i
            b = start + sides*layer + (i+1) % sides
            faces.append((a, b, b+sides, a+sides))
            surfaces.append((i + layer//2) % 3)
    tip = len(vertices)
    vertices.append((x+lean, y+.045, height))
    for i in range(sides):
        faces.append((start+3*sides+i, start+3*sides+(i+1)%sides, tip))
        surfaces.append(i % 3)


for side in [-1, 1]:
    splinter(side*1.75, .06, 1.50 if side < 0 else 1.82, .39, side*.38)
    splinter(side*1.47, -.28, .68, .31, side*.24)
    splinter(side*1.95, .37, .54, .33, side*.23)
    splinter(side*1.10, .14, .36, .24, side*.11)
base = mesh_object("SplitObsidian", vertices, faces)
for name, color, rough in [("Obsidian", (.042,.034,.065), .40),
                           ("Fracture", (.085,.069,.119), .34),
                           ("Violet slate", (.132,.105,.16), .51)]:
    base.data.materials.append(stone_material(name, color, rough))
for face, index in zip(base.data.polygons, surfaces):
    face.material_index = index
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_cameras=False,
                          export_lights=False, export_animations=False)
