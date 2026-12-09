"""Create airy, drooping willow variants for the shared landscape mesh library."""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "games/cultivation/assets/models"
OUT = ASSETS / "lakeside_willow"
OUT.mkdir(parents=True, exist_ok=True)


def srgb_to_linear(value):
    value /= 255.0
    return ((value + 0.055) / 1.055) ** 2.4 if value > 0.04045 else value / 12.92


def rgba(hex_color):
    return tuple(srgb_to_linear(int(hex_color[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def tube(vertices, faces, colors, uv_values, points, radii, paint, sides=8):
    points = [Vector(point) for point in points]
    first = len(vertices)
    for i, center in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        reference = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(reference)) > 0.94:
            reference = Vector((0.0, 1.0, 0.0))
        side = tangent.cross(reference).normalized()
        other = tangent.cross(side).normalized()
        for j in range(sides):
            angle = math.tau * j / sides
            point = center + side * math.cos(angle) * radii[i] + other * math.sin(angle) * radii[i]
            vertices.append(tuple(point))
            colors.append(paint)
            uv_values.append((0.02, i / max(1, len(points) - 1)))
    faces.append(tuple(reversed(range(first, first + sides))))
    for i in range(len(points) - 1):
        for j in range(sides):
            a = first + i * sides + j
            b = first + i * sides + (j + 1) % sides
            c = first + (i + 1) * sides + (j + 1) % sides
            d = first + (i + 1) * sides + j
            faces.append((a, b, c, d))
    last = first + (len(points) - 1) * sides
    faces.append(tuple(last + j for j in range(sides)))


def leaf(vertices, faces, colors, uv_values, origin, direction, length, width, paint):
    origin = Vector(origin)
    axis = Vector(direction).normalized()
    up = Vector((0.0, 0.0, 1.0))
    side = axis.cross(up)
    if side.length < 0.05:
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
    side.normalize()
    first = len(vertices)
    points = [
        origin,
        origin + axis * (length * 0.28) + side * width * 0.72 + up * 0.04,
        origin + axis * (length * 0.58) + side * width * 0.57 + up * 0.09,
        origin + axis * (length * 0.58) - side * width * 0.57 + up * 0.09,
        origin + axis * (length * 0.28) - side * width * 0.72 + up * 0.04,
        origin + axis * length + up * 0.025,
        origin + axis * (length * 0.49) + up * 0.13,
    ]
    vertices.extend(tuple(point) for point in points)
    colors.extend([paint] * len(points))
    uv_values.extend([(0.96, 0.0), (0.96, 0.35), (0.96, 0.62), (0.96, 0.62),
                      (0.96, 0.35), (0.96, 1.0), (0.96, 0.5)])
    ridge = first + 6
    faces.extend([
        (first, first + 1, ridge), (first + 1, first + 2, ridge),
        (ridge, first + 2, first + 5), (ridge, first + 5, first + 3),
        (first + 4, ridge, first + 3), (first, ridge, first + 4),
    ])


def bezier_path(start, control_a, control_b, end, segments=8):
    start, control_a, control_b, end = map(Vector, (start, control_a, control_b, end))
    points = []
    for step in range(segments):
        t = step / (segments - 1)
        u = 1.0 - t
        point = start * (u ** 3) + control_a * (3.0 * u * u * t) \
            + control_b * (3.0 * u * t * t) + end * (t ** 3)
        points.append(tuple(point))
    return points


def sample_path(points, t):
    scaled = max(0.0, min(1.0, t)) * (len(points) - 1)
    index = min(int(scaled), len(points) - 2)
    return Vector(points[index]).lerp(Vector(points[index + 1]), scaled - index)


def build_variant(variant):
    rng = random.Random(8127 + variant * 1931)
    vertices, faces, colors, uv_values = [], [], [], []
    bark = rgba(["645143", "705440", "59483d"][variant])
    leaf_colors = [rgba(color) for color in [
        ["3d6848", "4f7d50", "65935d", "83a86b"],
        ["3b6548", "4c7952", "648e60", "87a975"],
        ["416a49", "527d54", "6b935f", "8aa971"],
    ][variant]]

    lean_x = rng.uniform(-0.18, 0.18)
    lean_y = rng.uniform(-0.15, 0.15)
    trunk = [
        (0.0, 0.0, 0.0), (lean_x * 0.25, lean_y * 0.25, 0.72),
        (lean_x * 0.45, lean_y * 0.45, 1.55), (lean_x * 0.75, lean_y * 0.65, 2.48),
        (lean_x, lean_y, 3.42), (lean_x * 0.72, lean_y * 1.25, 4.34),
        (lean_x * 0.35, lean_y * 1.6, 5.20), (lean_x * 0.1, lean_y * 1.8, 5.78),
    ]
    tube(vertices, faces, colors, uv_values, trunk, [0.34, 0.29, 0.23, 0.18, 0.13, 0.09, 0.055, 0.018], bark, 10)

    for i in range(5):
        angle = math.tau * (i + 0.18 * variant) / 5 + rng.uniform(-0.18, 0.18)
        axis = Vector((math.cos(angle), math.sin(angle), 0.0))
        tip = axis * rng.uniform(0.68, 0.94)
        tube(vertices, faces, colors, uv_values,
             [(0.0, 0.0, 0.18), tuple(axis * 0.38 + Vector((0.0, 0.0, 0.13))),
              tuple(tip + Vector((0.0, 0.0, -0.05)))], [0.14, 0.095, 0.018], bark, 7)

    arm_total = 16 + variant
    for arm in range(arm_total):
        angle = math.tau * arm / arm_total + rng.uniform(-0.16, 0.16)
        radial = Vector((math.cos(angle), math.sin(angle), 0.0))
        height = 2.35 + 2.55 * ((arm * 7 + variant * 3) % arm_total) / max(1, arm_total - 1)
        reach = rng.uniform(1.65, 2.35)
        start = Vector((lean_x * height / 5.8, lean_y * height / 5.8, height))
        p1 = start + radial * (reach * 0.30) + Vector((0.0, 0.0, 0.48))
        p2 = start + radial * (reach * 0.90) + Vector((0.0, 0.0, 0.32))
        p4 = start + radial * (reach * 1.10) + Vector((0.0, 0.0, -0.42))
        branch = bezier_path(start, p1, p2, p4, 8)
        tube(vertices, faces, colors, uv_values,
             branch, [0.12, 0.106, 0.089, 0.070, 0.053, 0.037, 0.023, 0.010], bark, 8)

        tangent = (p4 - p1).normalized()
        across = radial.cross(Vector((0.0, 0.0, 1.0))).normalized()
        for twig in range(4):
            t = 0.24 + twig * 0.18 + rng.uniform(-0.035, 0.035)
            base = sample_path(branch, t)
            turn = -1.0 if twig % 2 == 0 else 1.0
            twig_axis = (tangent * 0.42 + radial * 0.30 + across * turn * 0.22 + Vector((0.0, 0.0, -0.72))).normalized()
            twig_length = rng.uniform(0.82, 1.14)
            mid = base + twig_axis * (twig_length * 0.48) + Vector((0.0, 0.0, -0.10))
            end = base + twig_axis * twig_length + Vector((0.0, 0.0, -0.18))
            tube(vertices, faces, colors, uv_values,
                 [tuple(base), tuple(mid), tuple(end)], [0.044, 0.027, 0.007], bark, 6)
            for spray in range(4):
                leaf_t = 0.16 + spray * 0.20 + rng.uniform(-0.045, 0.045)
                joint = base.lerp(end, leaf_t)
                for fan in (-1.0, 0.0, 1.0):
                    radial_spread = rng.uniform(0.14, 0.32)
                    direction = (twig_axis * rng.uniform(0.26, 0.40)
                                 + radial * radial_spread
                                 + across * (fan * rng.uniform(0.34, 0.50) + rng.uniform(-0.12, 0.12))
                                 + Vector((0.0, 0.0, -rng.uniform(0.24, 0.40))))
                    leaf_length = rng.uniform(0.25, 0.37)
                    color = leaf_colors[(arm + twig + spray + int(fan > 0)) % len(leaf_colors)]
                    leaf(vertices, faces, colors, uv_values, joint + across * fan * 0.035,
                         direction, leaf_length, leaf_length * rng.uniform(0.35, 0.48), color)

    mesh = bpy.data.meshes.new("Lakeside Willow %d Geometry" % (variant + 1))
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    color_layer = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    for index, color in enumerate(colors):
        color_layer.data[index].color = color
    mesh.color_attributes.active_color = color_layer
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        uv_layer.data[loop.index].uv = uv_values[loop.vertex_index]
    for polygon in mesh.polygons:
        polygon.use_smooth = True

    material = bpy.data.materials.new("Willow foliage shader slot")
    material.diffuse_color = (0.6, 0.72, 0.53, 1.0)
    material.use_nodes = True
    mesh.materials.append(material)
    for polygon in mesh.polygons:
        polygon.material_index = 0
    obj = bpy.data.objects.new("LakesideWillow_%d" % (variant + 1), mesh)
    bpy.context.collection.objects.link(obj)
    obj["art_direction"] = "Airy layered boughs; separated leaf sprays, no solid canopy shell."
    return obj


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
variants = [build_variant(i) for i in range(3)]
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "lakeside_willow.blend"))

for index, obj in enumerate(variants):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(OUT / ("lakeside_willow_%d.glb" % index)),
                              export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=True, export_texcoords=True)
    print("WILLOW_EXPORTED", index, len(obj.data.vertices), len(obj.data.polygons), flush=True)
