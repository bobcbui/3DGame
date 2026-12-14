"""11 · 花尾狐. Blender 4.5 blender-launcher.exe -b --factory-startup
--python tests/blender/estate_amber_fox.py

The original estate mammal supplies the torso and portrait. All measurements
below are Y-up metres, +Z forward, before the in-game species scale.
"""
from math import atan2, cos, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import (DEST, SPECIES, SIDES, blender, joint, mammal, oval,
                          parts, pivot, rgb, smooth, sweep)

NAME, PALETTE = SPECIES[11-10]
assert NAME == "amber_fox"
COPPER, BIB, STOCKING = PALETTE.split()
HONEY, IVORY, CHESTNUT = "f6ae53", "fff0d0", "873d2d"
PARENTS = {"TailTip":"Tail"}
for tag in ("L","R"):
    PARENTS["Ear"+tag]="Head"
    for pair in ("Fore","Hind"):
        PARENTS[pair+"Shin"+tag]=pair+tag
        PARENTS[pair+"Paw"+tag]=pair+"Shin"+tag


def ear(s):
    h = parts["Head"].origin
    at = h+Vector((s*.087,.087,-.036))
    joint("EarL" if s<0 else "EarR",at)

    def shell(rows, main, tip, n=12):
        sweep([(at.x+s*x, at.y+y, at.z+z, w, d) for x,y,z,w,d in rows],
              main,tip,sides=n,cuts=2)

    # The broad root runs under the temple. A warm inner fold and two
    # pale locks are attached to the ear so they can turn with the pinna.
    shell([(-.005,-.040,.008,.037,.032),(.011,.027,-.004,.080,.064),
           (.036,.105,-.027,.093,.059),(.079,.176,-.059,.059,.042),
           (.111,.233,-.080,.025,.018),(.118,.253,-.081,.002,.003)],
          COPPER,STOCKING,16)
    shell([(.014,.048,.016,.014,.014),(.031,.090,.005,.061,.036),
           (.066,.148,-.014,.043,.024),(.100,.211,-.055,.003,.004)],
          "632b35","ee9a69")
    for i in (0,1):
        shell([(.014,.043,.041,.024,.015),(.032+.024*i,.083,.045,.022,.013),
               (.033+.045*i,.142-.026*i,.019,.002,.002)],BIB,IVORY,8)


def leg(s,front):
    tag = "L" if s<0 else "R"
    pair = "Fore" if front else "Hind"
    x = s*.12144
    z = .356156 if front else -.444864
    knee_y = .390 if front else .412
    knee_z = z+(-.088 if front else .122)
    paw_z = z+(.024 if front else .004)

    def contour(rows, main, tip=None, n=12):
        sweep([(x+s*shift,y,z+offset,w,d) for y,offset,w,d,shift in rows],
              main,tip,sides=n,cuts=2)

    joint(pair+tag,(x,.689,z))
    # The hind stifle points forward, with a much narrower raised hock.
    # Round, overlapping ends conceal the moving joints without caps or cuffs.
    if front:
        contour([(.836,-.024,.039,.055,-.034),(.714,.000,.078,.100,-.004),
                 (.609,.011,.074,.094,.004),(.526,-.022,.066,.077,.006),
                 (.443,-.069,.052,.063,0),(.389,-.086,.049,.052,0),
                 (.346,-.086,.022,.021,0)],COPPER,CHESTNUT,14)
    else:
        contour([(.860,-.012,.047,.063,-.043),(.743,-.005,.094,.151,-.008),
                 (.639,.033,.103,.139,.004),(.532,.084,.085,.102,.006),
                 (.459,.112,.071,.082,0),(.408,.119,.057,.064,0),
                 (.362,.120,.022,.025,0)],COPPER,CHESTNUT,14)

    joint(pair+"Shin"+tag,(x,knee_y,knee_z))
    if front:
        contour([(.431,-.090,.026,.025,0),(.383,-.087,.045,.048,0),
                 (.302,-.051,.039,.041,0),(.192,-.013,.033,.037,0),
                 (.126,.008,.036,.042,0),(.074,.021,.032,.035,0),
                 (.036,.028,.023,.031,0)],CHESTNUT,STOCKING)
    else:
        contour([(.452,.116,.029,.035,0),(.410,.118,.052,.058,0),
                 (.354,.070,.050,.064,0),(.282,-.024,.043,.055,.003),
                 (.230,-.075,.039,.041,.002),(.193,-.071,.033,.033,0),
                 (.088,-.010,.031,.036,0),(.037,.013,.024,.028,0)],
                CHESTNUT,STOCKING)

    key = pair+"Paw"+tag
    joint(key,(x,.063,paw_z))
    # Flat sole through the pad, with a longer middle toe. The skin solver
    # measures the sole at local (0,-.063,.018) for all four paws.
    sweep([(x,.040,paw_z+offset,rx,ry) for offset,rx,ry in
           [(-.058,.010,.009),(-.046,.037,.032),(-.030,.050,.042),
            (.018,.057,.043),(.048,.058,.041),(.079,.047,.030),(.088,.025,.014)]],
          STOCKING,"493139",sides=12,cuts=1)
    for i in (-1,0,1):
        oval((x+i*.035,.023,paw_z+.095-.015*abs(i)),(.022,.023,.036),
             "4f3437",belly=STOCKING,n=8)
    for point in parts[key].vertices:
        point.z=max(point.z,-.063)
    joint()


def brush():
    # Both sides of the hinge share the same russet pigment. Long guard
    # tufts break the contour where the plume changes direction.
    sweep([(0,.689,-.516,.074),(.032,.615,-.706,.100),
           (.069,.539,-.829,.132),(.109,.443,-.933,.167),
           (.164,.399,-1.020,.188),(.226,.390,-1.115,.135),
           (.253,.399,-1.144,.059)],COPPER,belly=CHESTNUT,sides=18,cuts=3,nap=.084)
    joint("TailTip",(.164,.399,-1.020))

    def flower(color,u,v,p):
        # Five cream petals run up the white tip. The copper margin is
        # painted into the underlying surface and cannot lift off in motion.
        angle = atan2(v.y,.81*v.x+.58*v.z)
        edge = u-.610+.116*cos(5*angle+u*1.7)
        color = color.lerp(rgb(HONEY),smooth((edge+.173)*9.))
        return color.lerp(rgb(IVORY if v.y>0 else BIB),smooth((edge+.030)*16.))

    sweep([(.090,.427,-.921,.056),(.137,.413,-.988,.157),
           (.198,.399,-1.077,.195),(.268,.411,-1.191,.194),
           (.353,.442,-1.315,.177),(.468,.510,-1.409,.138),
           (.552,.590,-1.483,.077),(.579,.652,-1.518,.004)],
          COPPER,belly=CHESTNUT,sides=24,cuts=3,nap=.086,pattern=flower)
    # A few curved tufts carry the light pattern past the main silhouette.
    for i in range(5):
        a = i*tau/5-.2
        d = Vector((.75*cos(a)-.36*sin(a),.84*sin(a),.66*cos(a)+.41*sin(a)))
        sweep([(*(Vector(p)+d*r),w,w*.63) for p,r,w in [
            ((.340,.433,-1.30),.126,.018),((.419,.483,-1.37),.157,.040),
            ((.500,.535,-1.433),.139,.030),((.555,.606,-1.490),.113,.002)]],
              HONEY,IVORY,sides=8,cuts=2)


def ruff():
    joint()
    # A cream throat tapering to three overlapping locks against the chest.
    sweep([(0,.901,.662,.108,.073),(0,.793,.659,.148,.087),
           (0,.678,.607,.141,.077),(0,.586,.562,.104,.064),
           (0,.503,.556,.027,.028)],BIB,IVORY,sides=15,cuts=3)
    for s in SIDES:
        for j in range(2):
            sweep([(s*.086,.822-j*.068,.614,.057,.054),
                   (s*.127,.731-j*.063,.608-j*.053,.067,.041),
                   (s*(.204-j*.032),.614-j*.059,.533-j*.068,.002,.002)],
                  BIB,IVORY,sides=9,cuts=2)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    joint()
    mammal(11,COPPER,BIB,STOCKING,leg=leg,ear=ear,brush=brush)
    ruff()
    root = pivot("Wildling")
    nodes = {root.name:root}
    triangles = 0
    for key,piece in parts.items():
        parent = PARENTS.get(key,"Wildling")
        piece.emit(nodes[parent],key)
        node = bpy.data.objects[key]
        nodes[key] = node
        if parent!=root.name:
            node.location = blender(piece.origin-parts[parent].origin)
        triangles += sum(len(face)-2 for face in piece.faces)
    assert len(parts)==18 and triangles<20000
    bpy.ops.export_scene.gltf(filepath=str(DEST/(NAME+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_texcoords=True)
    print("AMBER_FOX_DONE",len(parts),triangles,flush=True)


if __name__=="__main__":
    build()
