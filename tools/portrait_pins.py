"""Bake original enamel hair pins, earrings and braid clasps with Blender 4.5. Units are head-local mm."""
import math
from pathlib import Path
import bpy
import bmesh

gold, ivory, jade, indigo, lilac = "edb95c", "fff4db", "3dc780", "28376a", "bc93ef"
out = ['[gd_resource type="Resource" format=3]', '', '[resource]']


def facet(outline, color, z=0, rise=3, temple=True):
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
            offset = -126 + .58*(x-76) if temple else 0
            points.extend((-x, y, offset - depth))
            colors.extend(int(color[i:i+2], 16)/255 for i in (0, 2, 4))
            colors.append(1)
    bm.free()
    bpy.data.meshes.remove(mesh)


def diamond(x, y, w, h, color, z):
    facet([(x-w,y),(x,y-h),(x+w,y),(x,y+h)],color,z)


def gem(x, y, w, h, color, z):
    facet([(x-w,y),(x,y-h),(x+w,y),(x,y+h)], color, z, 2, False)


def hoop(x, y, radius, width, depth):
    def at(i, r):
        a = math.tau*i/20
        return (x+r*math.cos(a), y+r*math.sin(a))
    for i in range(20):
        facet([at(i,radius), at(i+1,radius), at(i+1,radius-width),
               at(i,radius-width)], ivory if 4 <= i <= 8 else gold, depth, .45, False)


def clasp(x, y, color, z):
    # A folded ribbon wraps the plait below the last crossing.
    for i in range(12):
        a = math.tau*i/12
        b = math.tau*(i+1)/12
        for u, h in [(a,-5),(b,-5),(b,5),(b,5),(a,5),(a,-5)]:
            points.extend((-x-16*math.cos(u), y+h, -z-15*math.sin(u)))
            colors.extend(int(color[j:j+2],16)/255 for j in (0,2,4))
            colors.append(1)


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
out.append(f"metadata/clasp20 = {len(points)//3}")
clasp(103, -137, "246653", 72)
gem(103,-137,4,5,gold,88)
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
for x in (-83,83):
    gem(x,-34,4,6,gold,53)
    gem(x,-48,1.4,14,gold,53)
    gem(x,-55,3.5,5,gold,54)
    gem(x,-68,4.5,10,lilac,54)
    gem(x-1,-66,1,5,ivory,56)
bake(21)

# A double-banded braid on one side balances the openwork compass.
gem(88,-33,5,7,gold,46)
gem(88,-47,1.7,12,gold,46)
gem(88,-54,4,5,gold,47)
hoop(88,-72,16,2.8,46)
gem(88,-72,19,3,gold,49)
gem(88,-72,4,18,gold,50)
gem(88,-72,7,7,ivory,51)
gem(88,-72,4,5,"e18b2e",53)
gem(88,-95,3,9,gold,47)
out.append(f"metadata/clasp22 = {len(points)//3}")
for y in (-104,-121):
    clasp(-102,y,gold,69)
bake(22)

for y in (46,63):
    facet([(73,y),(86,y+17),(118,y+29),(102,y+7)],indigo,4)
    facet([(75,y),(92,y+12),(110,y+22),(94,y+10)],ivory,8,1)
    diamond(74,y,5,8,gold,7)
    diamond(74,y,3,5,indigo,10)
gem(86,-36,5,5,indigo,50)
gem(86,-36,3,3,"57a3ea",52)
gem(85,-35,1.4,1.4,ivory,54)
bake(23)
dest = Path(__file__).resolve().parents[1]/"engine/character/portrait_pins.tres"
dest.write_text(chr(10).join(out) + chr(10), encoding="utf8")
