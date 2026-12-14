"""Blender 4.5: bake the crystal wolf's face in the original WolfMask pivot space.
Use blender-launcher.exe --background --factory-startup --python tests/blender/estate_wolf_face.py
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import sculpt_beasts as sculpt
from sculpt_beasts import blender, branch, loft, part, rgb, smooth

DEST = Path(__file__).resolve().parents[2] / "games/princess/assets/fauna"


def fit(skull, at, direction):
    """Project details onto the original pelt rather than stacking ellipsoids."""
    hit = skull.ray_cast(blender(at + direction*.25), blender(-direction), .50)[0]
    if hit is None:
        raise ValueError(f"Point outside mask at {at}")
    return Vector((hit.x, hit.z, -hit.y))


def eye(skull, side):
    normal = Vector((side*.67, .39, .68)).normalized()
    right = Vector((side*.64, .17, -.85))
    right = (right - normal*right.dot(normal)).normalized()
    up = (normal.cross(right)*side).normalized()
    center = Vector((side*.091, .451, .431))

    def point(x,y,z):
        skin = fit(skull, center + right*x + up*y, normal)
        dome = max(0, 1-(x/.072)**2-(y/.045)**2)
        return skin + normal*(z+.006*dome)

    # The irises follow the same dome as the lids, preserving the side silhouette.
    def lens(name, w,h,depth, top, lower, offset=0, pinch=0, shear=0):
        rings, count = 4, 24
        vertices = [point(offset,0,depth)]
        colors = [rgb(top).lerp(rgb(lower),.5)]
        for i in range(1,rings+1):
            r = i/rings
            for j in range(count):
                a = j*math.tau/count
                c,s = math.cos(a),math.sin(a)
                y = h*r*s*(1-pinch*abs(c))
                vertices.append(point(offset+w*r*c+shear*y,y,depth))
                colors.append(rgb(top).lerp(rgb(lower),smooth(.5-.66*s*r)))
        faces = [(0,j+1,(j+1)%count+1) for j in range(count)]
        for i in range(rings-1):
            a = 1+i*count
            faces.extend((a+j,a+count+j,a+count+(j+1)%count,a+(j+1)%count) for j in range(count))
        if side < 0:
            faces = [tuple(reversed(face)) for face in faces]
        part(None,name,vertices,faces,colors,"Eye",count,rings)

    lens("Storm lid",.073,.044,.002,"141829","253451",pinch=.43)
    lens("Amber rim",.059,.034,.004,"472536","b6772b",-.003,.47)
    lens("Firelit iris",.035,.030,.006,"b95922","ffe791",-.014,.1,.27)
    lens("Pupil",.017,.025,.008,"16182b","302337",-.014,0,.55)
    for x,y,r,tone in [(-.008-side*.012,.012,.0064,"fffef0"),(-.003,-.014,.0034,"ffe590")]:
        p = point(x,y,.01)
        loft(None,"Catchlight",[(p.x,p.y,p.z+r*t,r*k,r*k) for t,k in
            [(-1,.05),(-.57,.81),(0,1),(.57,.81),(1,.05)]],tone,surface="Eye",sides=10,cuts=1)
    branch(None,"Upper lid",[(*point(x,y,.005),w) for x,y,w in [
        (-.072,-.006,.002),(-.048,.015,.009),(-.008,.034,.011),(.031,.032,.011),
        (.063,.019,.007),(.086,.024,.001)]],"1d1e37",flat=.72,style="Coat")
    branch(None,"Brow blaze",[(*point(x,y,.004),w) for x,y,w in [
        (-.045,.048,.001),(-.017,.064,.01),(.012,.066,.01),(.049,.054,.002)]],
        "b4c8d4","889cb4",flat=.69,style="Coat")


def muzzle(skull):
    def nose_tint(c,t,n,p):
        # Crown broader than base. A cool upper plane reads without a mirror highlight.
        p.x *= .84+.25*n.y
        return rgb("2e3042").lerp(rgb("64738f"),smooth((n.y+.05)/.82))
    loft(None,"Nose",[(0,.345,.622,.048,.03),(0,.342,.651,.071,.045),
         (0,.34,.677,.057,.036),(0,.34,.691,.006,.01)],"252535",
         sides=24,cuts=3,markings=nose_tint)
    for s in (-1,1):
        loft(None,"Nostril",[(s*.03,.35,.679,.01,.006),(s*.031,.35,.683,.014,.008),
             (s*.033,.35,.685,.005,.003)],"111425",sides=10,cuts=2)
        rows = []
        normal = Vector((s,-.47,0)).normalized()
        for z,y,w in [(.636,.309,.002),(.58,.296,.005),(.52,.3,.006),(.465,.316,.003),(.447,.329,.001)]:
            p = fit(skull,Vector((s*.076,y,z)),normal)
            rows.append((*(p+normal*.001),w))
        branch(None,"Mouth seam",rows,"292237",style="Coat")


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    # Retain the exact cranium, ear and ruff sections that support the existing crest.
    sculpt.SPECIES = "wolf"
    root = sculpt.pivot("RoadWolf")
    sculpt.quadruped(root,False)
    mask = bpy.data.objects["WolfMask"]
    skull = bpy.data.objects["Mask"]
    keep = {p for p in mask.children if p.name.split(".")[0] in ("Mask","Ear","Ear velvet","Cheek ruff")}
    for piece in list(bpy.context.scene.objects):
        if piece in keep:
            piece.parent = None
            if piece.name.startswith("Ear velvet"):
                for color in piece.data.color_attributes["Paint"].data:
                    color.color = (*rgb("b98d85"),1.)
        else:
            bpy.data.objects.remove(piece,do_unlink=True)
    tree = BVHTree.FromObject(skull,bpy.context.evaluated_depsgraph_get())
    paint = skull.data.color_attributes["Paint"]
    for v in skull.data.vertices:
        x,z,y = abs(v.co.x),-v.co.y,v.co.z
        # Silver on the sides of the muzzle, navy sweeping from eye to temple.
        pale = smooth((z-.385)/.14)*smooth((x+.76*(.45-y)-.093)/.048)
        brow = smooth((.094-abs(z-.388))/.039)*smooth((x-.057)/.076)*smooth((y-.372)/.068)
        c = Vector(paint.data[v.index].color[:3])
        c = c.lerp(rgb("d9dfdb"),.87*pale).lerp(rgb("314261"),.88*brow)
        paint.data[v.index].color = (*c,1.)
    for s in (-1,1):
        eye(tree,s)
        branch(None,"Ear tuft",[(s*.091,.52,.244,.019),(s*.117,.567,.235,.018),
               (s*.131,.614,.208,.001)],"8497b2","d1d8e0",flat=.5,style="Coat")
        branch(None,"Ear tuft",[(s*.101,.52,.242,.019),(s*.132,.55,.24,.018),
               (s*.161,.585,.213,.001)],"8497b2","d1d8e0",flat=.5,style="Coat")
    muzzle(tree)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = skull
    bpy.ops.object.join()
    skull.name = "CrystalMask"
    assert not skull.data.validate() and len(skull.data.materials) == 2
    bpy.ops.export_scene.gltf(filepath=str(DEST/"wolf_mask.glb"), export_format="GLB",
        export_animations=False, export_yup=True, export_vertex_color="MATERIAL")


if __name__ == "__main__":
    build()
