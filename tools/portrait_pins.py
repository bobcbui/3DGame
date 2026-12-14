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
# Folded wing with a bezel and a swinging, openwork star below the point.
facet([(49,73),(111,90),(79,53)], "945324")
facet([(52,73),(108,88),(78,56)], gold, 2)
facet([(56,73),(105,87),(75,67)], ivory, 5)
facet([(76,67),(105,87),(84,61)], "ca8530", 5)
diamond(75,55,8,12,"955029",4)
diamond(75,55,7,10,gold,6)
diamond(75,55,5,8,jade,9)
diamond(76,58,1.5,4,"cffa80",12)
diamond(91,54,1.3,13,gold,4)
for i in range(14):
    a, b = math.tau*i/14, math.tau*(i+1)/14
    facet([(91+r*math.cos(u),37+r*math.sin(u)) for u,r in
           [(a,10),(b,10),(b,8.4),(a,8.4)]], gold, 6, .4)
diamond(91,37,14,2.3,gold,7)
diamond(91,37,2.5,14,gold,8)
diamond(91,37,3.5,4,ivory,11)
out.append(f"metadata/clasp20 = {len(points)//3}")
clasp(103, -137, "246653", 72)
gem(103,-137,4,5,gold,88)
bake(20)

# A pair of gilded stems supports overlapping porcelain petals and a bud.
for y in (62,72):
    facet([(55,y),(93,y+14),(94,y+17),(55,y+3)], gold, 2)
    facet([(55,y+2),(88,y+14),(80,y+12)], ivory, 5, .7)
facet([(91,72),(85,78),(84,91),(92,83)],gold,4)
facet([(91,72),(101,86),(108,86),(104,78)],gold,4)
facet([(92,75),(98,69),(96,45),(94,65)],gold,5)
facet([(96,66),(106,75),(117,59),(108,64)],gold,2)
for x,y,k in [(114,60,.5),(95,60,1.)]:
    for petal,z,paint in [
            ([(-10,-7),(0,3),(10,-7),(0,-23)],4,"9566c5"),
            ([(-17,-17),(-8,1),(4,3),(-5,-14)],6,lilac),
            ([(15,-17),(7,1),(-5,3),(3,-14)],7,"e5c3ff"),
            ([(-18,-11),(-11,-9),(-7,2),(0,5),(-3,-9),(-11,-13)],9,ivory),
            ([(17,-10),(8,-14),(1,-7),(0,5),(8,1)],10,"ffecc8"),
            ([(-7,-8),(-4,4),(2,6),(7,-8),(0,-16)],12,"fffcf1")]:
        facet([(x+u*k,y+v*k) for u,v in petal], paint, z, 2)
    diamond(x,y+4*k,3*k,5*k,gold,15)
diamond(103,36,1.25,11,gold,8)
diamond(103,26,3,8,ivory,10)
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
    for along in (0,9):
        facet([(84+along,y+6+along*.54),(89+along,y+15+along*.54),
               (87+along,y+8+along*.54)],ivory,8,.75)
    diamond(74,y,5,8,gold,7)
    diamond(74,y,3,5,indigo,10)
gem(94,-32,5,5,indigo,51)
gem(94,-32,3,3,"57a3ea",53)
gem(93,-31,1.4,1.4,ivory,55)
bake(23)
dest = Path(__file__).resolve().parents[1]/"engine/character/portrait_pins.tres"
dest.write_text(chr(10).join(out) + chr(10), encoding="utf8")
