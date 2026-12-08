"""Build an original amphibious sightseeing plane for Tide Harbor with Blender 4.5."""
from pathlib import Path
import math

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "games/harbor/assets/models/tidewing.glb"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def material(name, color, roughness, metallic=0.0, alpha=1.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, alpha)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, alpha)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if alpha < 1.0:
        shader.inputs["Alpha"].default_value = alpha
        result.surface_render_method = "BLENDED"
    return result


pearl = material("Tidewing warm pearl enamel", (.82, .80, .69), .29, .12)
teal = material("Tidewing deep harbor teal", (.035, .32, .31), .28, .19)
blue = material("Tidewing sea glass", (.08, .38, .48), .21, .16, .52)
brass = material("Tidewing brushed brass", (.72, .48, .20), .34, .62)
chrome = material("Tidewing satin nickel", (.59, .67, .66), .28, .65)
dark = material("Tidewing charcoal trim", (.055, .075, .078), .58, .12)
leather = material("Tidewing saddle leather", (.34, .20, .12), .61)
cream = material("Tidewing canvas seat", (.75, .62, .43), .53)
red = material("Tidewing port navigation light", (.80, .11, .08), .25, .15, 1.0)
green = material("Tidewing starboard navigation light", (.12, .66, .34), .25, .15, 1.0)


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


def finish(obj, mat, bevel=0.0):
    obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        edge.width = bevel
        edge.segments = 3
        normal = obj.modifiers.new("Weighted panel normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
    return obj


def block(name, position, size, mat, bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, mat, bevel)


def tube(name, a, b, radius, mat, vertices=14):
    a, b = Vector(a), Vector(b)
    axis = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=axis.length, location=(a+b)*.5)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = axis.to_track_quat("Z", "Y")
    return finish(obj, mat, .008)


def ellipsoid(name, position, scale, mat, segments=32, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


# In Blender local Y points forward; glTF maps it to Godot's -Z.
stations = [
    (-4.35, .08, .10, .12), (-4.05, .36, .35, .13), (-3.55, .54, .48, .12),
    (-2.85, .64, .56, .10), (-1.85, .66, .58, .08), (-.45, .61, .54, .04),
    (.85, .50, .47, .02), (1.85, .39, .40, .03), (2.85, .29, .32, .08),
    (3.65, .20, .25, .13), (4.05, .035, .09, .16),
]
segments = 16
rings = []
for y, width, height, center_z in stations:
    ring = []
    for i in range(segments):
        angle = math.tau * i / segments
        ring.append((math.cos(angle) * width, y, center_z + math.sin(angle) * height))
    rings.append(ring)
vertices = [p for ring in rings for p in ring]
faces = []
for station in range(len(rings) - 1):
    for i in range(segments):
        a = station * segments + i
        b = station * segments + (i + 1) % segments
        faces.append((a, b, b + segments, a + segments))
faces.extend([tuple(range(segments - 1, -1, -1)), tuple(range(len(vertices) - segments, len(vertices)))])
fuselage = mesh("Tidewing continuous monocoque fuselage", vertices, faces, pearl, True)

# Enamel side bands follow the fuselage profile instead of using a flat sticker.
for side in (-1.0, 1.0):
    stripe_vertices = []
    for y, width, height, center_z in stations[1:-2]:
        stripe_vertices.extend([
            (side * (width * .955), y, center_z - height * .30),
            (side * (width * .955), y, center_z - height * .07),
        ])
    stripe_faces = []
    for i in range(len(stations[1:-2]) - 1):
        a = i * 2
        stripe_faces.append((a, a + 1, a + 3, a + 2))
    mesh("Teal fuselage pinstripe", stripe_vertices, stripe_faces, teal, True)

# High shoulder wing and tapered ends give the small floatplane a clear silhouette.
block("One piece high wing", (0, -.28, 1.12), (10.8, 1.42, .19), pearl, .12)
block("Wing leading edge teal inset", (0, -.89, 1.13), (9.82, .12, .19), teal, .045)
block("Wing leading edge brass pinline", (0, -.963, 1.14), (9.30, .027, .115), brass, .012)
block("Wing trailing edge brass line", (0, .44, 1.13), (9.76, .043, .16), brass, .017)
block("Aileron division", (0, .31, 1.132), (8.10, .027, .145), teal, .012)
for side in (-1.0, 1.0):
    block("Teal enamel wingtip panel", (side*4.48, -.25, 1.105), (1.36, 1.17, .105), teal, .13)
    block("Wingtip brass return", (side*3.89, -.24, 1.164), (.045, .98, .026), brass, .012)
    ellipsoid("Rounded wingtip", (side * 5.25, -.24, 1.12), (.33, .59, .12), teal, 20, 10)
    ellipsoid("Navigation lamp", (side * 5.42, -.20, 1.13), (.085, .14, .09), red if side < 0 else green, 16, 8)
    # Cabane struts, cross bracing and float pylons are thin but readable in silhouette.
    for y in (-.93, .36):
        tube("Cabane strut", (side * .42, y, .57), (side * .64, y, 1.04), .045, chrome)
    tube("Float forward pylon", (side * .48, -1.43, -.18), (side * .88, -1.38, -.62), .052, brass)
    tube("Float rear pylon", (side * .46, 1.13, -.05), (side * .88, 1.02, -.62), .052, brass)
    tube("Float cross brace", (side * .62, -.58, -.40), (side * .96, -.58, -.40), .032, chrome)
    # Long, tapered floats are individually closed lofts with a raised bow.
    float_stations = [(-3.18,.02,-.36),(-2.90,.19,-.42),(-2.30,.24,-.55),(-1.2,.24,-.60),
                      (.65,.23,-.62),(1.95,.19,-.58),(2.58,.12,-.49),(2.86,.02,-.40)]
    loops = []
    for y, half_width, center_z in float_stations:
        loops.append([(side*.88-half_width, y, center_z-.14),
                      (side*.88+half_width, y, center_z-.14),
                      (side*.88+half_width*.86, y, center_z+.14),
                      (side*.88-half_width*.86, y, center_z+.14)])
    fv = [p for row in loops for p in row]
    ff = []
    for row in range(len(loops)-1):
        for corner in range(4):
            a = row*4+corner
            b = row*4+(corner+1)%4
            ff.append((a,b,b+4,a+4))
    ff.extend([tuple(range(3,-1,-1)), tuple(range(len(fv)-4,len(fv)))])
    pontoon = mesh("Sealed stepped float", fv, ff, teal, True)
    bevel = pontoon.modifiers.new("Float chine softening", "BEVEL")
    bevel.width = .05
    bevel.segments = 3
    pontoon.modifiers.new("Float weighted normals", "WEIGHTED_NORMAL")
    # Brass chine and top boarding rails.
    tube("Float brass chine", (side*.88,-2.70,-.45), (side*.88,2.53,-.45), .018, brass)
    block("Float step pad", (side*.88,.77,-.438), (.29,.58,.027), dark, .04)

# Cockpit bubble, interior dash, seat and harness are visible through the tinted glazing.
canopy = ellipsoid("Blue glazed cockpit canopy", (0, -.85, .69), (.57, 1.22, .54), blue, 40, 24)
block("Cockpit dashboard", (0, -1.53, .65), (.85, .28, .19), dark, .055)
block("Cockpit instrument fascia", (0, -1.55, .76), (.69, .08, .11), teal, .03)
for i in range(5):
    x = (i - 2) * .12
    ellipsoid("Enamel flight dial", (x, -1.594, .76), (.035, .018, .035), brass if i == 2 else cream, 12, 8)
block("Saddle seat base", (0, -.10, .54), (.68, .61, .17), leather, .08)
back = block("Saddle seat back", (0, .20, .83), (.63, .17, .63), leather, .08)
back.rotation_euler.x = -.12
block("Cream seat piping", (0, .20, 1.15), (.43, .09, .06), cream, .025)
for side in (-1.0,1.0):
    tube("Pilot shoulder harness", (side*.22,.17,.89), (side*.11,-.07,.53), .017, brass)

# Tailplane, fin and a small dorsal fairing carry the teal/brass livery to the tail.
block("Tailplane", (0, 3.06, .53), (4.25, .78, .14), pearl, .075)
block("Tailplane teal inset", (0, 3.36, .55), (3.82, .095, .13), teal, .035)
fin = block("Vertical tail fin", (0, 3.20, .90), (.17, .92, 1.03), teal, .08)
block("Fin pearl flash", (0, 3.18, 1.18), (.19, .56, .16), pearl, .045)
for side in (-1.0,1.0):
    tube("Tail support", (side*.13,2.18,.32), (side*.13,3.05,.52), .028, chrome)

# The animated propeller is a named glTF child whose origin is the engine shaft.
prop_root = bpy.data.objects.new("Propeller", None)
bpy.context.collection.objects.link(prop_root)
prop_root.location = (0, -4.23, .14)
prop_root.empty_display_type = "CIRCLE"
prop_root.empty_display_size = .18
hub = ellipsoid("Propeller nickel spinner", (0,0,0), (.18,.18,.18), chrome, 24, 12)
hub.parent = prop_root
blade_shape = [(-.075,.08),(-.15,.30),(-.12,.72),(-.06,1.18),(.045,1.31),(.12,1.12),(.13,.62),(.08,.20)]
blade_vertices = []
for y_offset in (-.055,.055):
    blade_vertices.extend([(x, y_offset, z) for x,z in blade_shape])
blade_faces = [tuple(range(8)), tuple(range(15,7,-1))]
for i in range(8):
    blade_faces.append((i,(i+1)%8,(i+1)%8+8,i+8))
blade = mesh("Pearl tipped propeller blade", blade_vertices, blade_faces, dark, False)
blade.parent = prop_root
# A second opposed blade is part of the rotating propeller group.
blade2 = blade.copy()
blade2.data = blade.data.copy()
blade2.name = "Opposed pearl tipped propeller blade"
bpy.context.collection.objects.link(blade2)
blade2.parent = prop_root
blade2.rotation_euler.y = math.pi

# Decorative enamel register, flush lanterns and metal seam ribs.
for side in (-1.0,1.0):
    block("Float bow cap", (side*.88,-2.99,-.40), (.18,.09,.08), brass, .025)
    block("Wing root fairing", (side*.48,-.22,1.10), (.24,.74,.22), teal, .09)
for y in (-2.95, -1.85, -.55, .75, 2.2):
    tube("Fuselage panel seam", (-.48,y,.12), (.48,y,.12), .012, brass)

OUT.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
for obj in bpy.context.scene.objects:
    if obj.type == "MESH" or obj.name == "Propeller":
        obj.select_set(True)
bpy.context.view_layer.objects.active = bpy.data.objects.get("Tidewing continuous monocoque fuselage")
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_apply=True,
                          export_yup=True, export_animations=False)
print("HARBOR_TIDEWING_OK", OUT, flush=True)
