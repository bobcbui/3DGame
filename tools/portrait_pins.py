"""Bake three original enamel hair pins with Blender 4.5. Units are head-local mm."""
import math
from pathlib import Path
import bpy
import bmesh

gold, ivory, jade, indigo, lilac = "edb95c", "fff4db", "3dc780", "28376a", "bc93ef"
out = ['[gd_resource type="Resource" format=3]', '', '[resource]']


def facet(outline, color, z=0, rise=3):
    # Closed bevelled plate with a raised centre line.
    n = len(outline)
    verts = [(x, y, z + h) for h in (-2, 0) for x, y in outline]
    verts.append((sum(x for x, y in outline)/n, sum(y for x, y in outline)/n, z+rise))
    faces = [tuple(reversed(range(n)))]
    for i in range(n):
        j = (i+1) % n
        faces += [(i, j, n+j, n+i), (n+i, n+j, 2*n)]
    mesh = bpy.data.meshes.new("Enamel")
    mesh.from_pydata(verts, [], faces)
    assert not mesh.validate()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    for face in bm.faces:
        # The right temple recedes from the forehead towards the ear.
        for v in reversed(list(face.verts)):
            x, y, depth = v.co
            points.extend((-x, y, -126 + .58*(x-76) - depth))
            colors.extend(int(color[i:i+2], 16)/255 for i in (0, 2, 4))
            colors.append(1)
    bm.free()
    bpy.data.meshes.remove(mesh)


def diamond(x, y, w, h, color, z):
    facet([(x-w,y),(x,y-h),(x+w,y),(x,y+h)],color,z)


def bake(style):
    for key, values, kind in [("points",points,"Vector3"),("colors",colors,"Color")]:
        payload = ",".join(f"{v:.4g}" for v in values)
        out.append(f"metadata/{key}{style} = Packed{kind}Array({payload})")
    points.clear()
    colors.clear()


points, colors = [], []
facet([(53,72),(116,88),(82,55)], gold)
facet([(60,72),(104,83),(79,67)], ivory, 3)
diamond(78,56,9,13,gold,3)
diamond(78,56,6,9,jade,6)
diamond(93,48,1.4,19,gold,1)
diamond(93,38,10,2,gold,2)
diamond(93,38,3,10,gold,3)
bake(20)

for y in (62,72):
    facet([(55,y),(99,y+17),(99,y+20),(55,y+3)], gold)
for i in range(5):
    a = math.tau*i/5
    x, y = 95, 62
    u,v = math.cos(a), math.sin(a)
    facet([(x,y),(x+u*12-v*8,y+v*12+u*8),(x+u*21,y+v*21),
           (x+u*12+v*8,y+v*12-u*8)], ivory if i%2 else lilac, 4)
diamond(95,62,5,7,gold,9)
diamond(104,33,3,8,ivory,3)
bake(21)

for y in (46,63):
    facet([(73,y),(86,y+17),(118,y+29),(102,y+7)],indigo,4)
    facet([(75,y),(92,y+12),(110,y+22),(94,y+10)],ivory,8,1)
    diamond(74,y,5,8,gold,7)
    diamond(74,y,3,5,indigo,10)
bake(23)
dest = Path(__file__).resolve().parents[1]/"engine/character/portrait_pins.tres"
dest.write_text(chr(10).join(out) + chr(10), encoding="utf8")
