"""Pond turtle, species 20. Blender 4.5 blender-launcher.exe --background
--factory-startup --python tests/blender/estate_pond_turtle.py

The marsh turtle's original shoulders, palette and shell footprint, Y up
and +Z forward. Scutes share borders on a single crown rather than stacking
individual closed domes. Each articulated limb link has only one surface.
"""
from pathlib import Path
from math import sin, cos, pi, exp
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import SPECIES, DEST, parts, joint, pivot, sweep, blender, rgb, smooth

NAME, PALETTE = SPECIES[20-10]
assert NAME == "pond_turtle"
JADE, GOLD, DEEP = PALETTE.split()
GROOVE, TEAL, FOAM = "112d36", "266e69", "a5efd7"
HONEY, SAND, INK = "d8a447", "ffe09b", "122339"
PARENTS = {}


def hinge(key,at,parent="Wildling"):
    PARENTS[key] = parent
    joint(key,at)


def patch(buf,points,paint,triangles,mat="Coat",flip=False):
    base = len(buf.vertices)
    for p,c in zip(points,paint):
        buf.vertices.append(Vector(blender(Vector(p)-buf.origin)))
        buf.paint.extend((*rgb(c),1.))
    for f in triangles:
        buf.faces.append(tuple(base+k for k in (f[::-1] if flip else f)))
        buf.surfaces.append(mat)
        # No repeated scale pattern across a broad, already painted scute.
        buf.uv.extend((0.,0.)*len(f))


def band(i,n,j):
    a = 1+(i-1)*n
    p,q = a+j,a+(j+1)%n
    return (0,p,q) if i==1 else (p-n,p,q,q-n)


def rim(i,r=.86):
    return Vector((r*sin(i*pi/12),r*cos(i*pi/12)))


def carapace(q,rise=0.):
    u,v = q
    r = min(q.length_squared,1.)
    # Lower the rear edge. Shorten the front lip to leave room for the
    # neck to fold into the opening instead of striking the centre plate.
    notch = exp(-19*u*u)*smooth((v-.48)/.49)
    return (.493*u,.447+.410*(1.-r)**.72+.045*notch+.019*v*r+rise,
            -.04+.575*v-.074*notch)


def scute(corners,color,edge=False,crest=False):
    outline = []
    for i,b in enumerate(corners):
        a = corners[i-1]
        if (a-b).length<.001: continue
        if (a-b).length>.27:
            outline.append(a.lerp(b,.5))
        outline.append(b)
    if sum(p.x*q.y-q.x*p.y for p,q in zip(outline,outline[1:]+outline[:1]))>0:
        outline.reverse()
    n = len(outline)
    center = sum(outline,Vector((0.,0.)))/n
    layers = [(.64,.017,color),(.86,.013,"5dba99"),(.94,.004,TEAL),(1.,-.008,GROOVE)]
    if edge:
        layers = [(.69,.013,color),(.92,.003,TEAL),(1.,-.008,GROOVE)]
    if crest:
        layers = [(.50,.030,HONEY),(.69,.023,SAND),(.80,.014,"a2682d"),
                  (.93,.003,TEAL),(1.,-.008,GROOVE)]
    points = [carapace(center,.035 if crest else .022)]
    tones = [GOLD if crest else color]
    faces = []
    for index,(span,h,c) in enumerate(layers):
        for i,b in enumerate(outline):
            q = center.lerp(b,span)
            tone = c
            if edge and index==0:
                tone = HONEY if q.length>.93 else color
            if index==1 and not edge and not crest and (q-center).y<-.015:
                tone = JADE
            points.append(carapace(q,h))
            tones.append(tone)
            faces.append(band(index+1,n,i))
    patch(parts["Body"],points,tones,faces)


def shell():
    # Five vertebral shields, matched pleural plates and a scalloped rim.
    spine = [Vector((0.,v)) for v in (.86,.545,.197,-.197,-.545,-.86)]
    line = [rim(1),Vector((.225,.476)),Vector((.338,.125)),
            Vector((.338,-.125)),Vector((.225,-.476)),rim(11)]
    mirror = Vector((-1,1))
    for i in range(5):
        scute([spine[i],line[i],line[i+1],spine[i+1],line[i+1]*mirror,line[i]*mirror],
              "2f927e" if i%2 else TEAL,crest=i==2)
        for s in (-1,1):
            shape = [line[i],line[i+1],rim(3+2*i),rim(2+2*i),rim(1+2*i)]
            scute([p*Vector((s,1)) for p in shape],JADE if i%2 else "298677")
    for i in range(24):
        scute([rim(i),rim(i+1),rim(i+1,1.),rim(i,1.)],TEAL if i%2 else "327d72",edge=True)
    # Fold the outer course underneath. The low gold lip is visible at
    # combat height, including from the front during a withdrawal.
    points,colors,faces = [],[],[]
    for i,(r,h,c) in enumerate([(1.,-.008,GROOVE),(.991,-.034,SAND),
                                (.981,-.064,HONEY),(.951,-.109,"775432"),(.77,-.300,DEEP),
                                (.42,-.510,DEEP)]):
        for j in range(24):
            x,y,z = carapace(rim(j,r),h)
            points.append((x,y,z))
            colors.append(c)
            if i:
                k,l = i*24+j,i*24+(j+1)%24
                faces.append((k-24,k,l,l-24))
    patch(parts["Body"],points,colors,faces)
    # A shallow, luminous water-drop at the centre of the gilt scute.
    points,colors,faces = [(0,.922,-.04)],["cbfff0"],[]
    for i,(r,y,tone) in enumerate([(.041,.915,FOAM),(.068,.896,"26c8b1"),(.078,.866,DEEP)]):
        for j in range(8):
            a = j*pi/4
            points.append((r*sin(a),y,-.04+r*cos(a)))
            colors.append(tone)
            faces.append(band(i+1,8,j))
    patch(parts["Body"],points,colors,faces,"Runes")
    # Drape a pair of curling streams over each flank. Project onto the
    # finished plate relief so the inlay follows the arch in profile.
    buf = parts["Body"]
    tree = BVHTree.FromPolygons(buf.vertices,buf.faces)
    for s in (-1,1):
        for j in range(2):
            points,colors,faces = [],[],[]
            for i in range(33):
                t = i/32
                z = -.346+.605*t
                x = .281+.054*sin(t*2*pi-.44)+j*.053
                w = (.012 if not j else .007)*sin(t*pi)**.58
                for side in (-1,1):
                    p = tree.ray_cast(Vector((s*(x+side*w),-z,1.2)),Vector((0,0,-1)))[0]
                    points.append((p.x,p.z+.005,-p.y))
                    colors.append(("a7f7d9" if side>0 else "60d8bf") if not j else GOLD)
                if i:
                    k = i*2
                    faces.append((k-2,k,k+1,k-1))
            patch(buf,points,colors,faces,flip=s<0)


def body():
    hinge("Body",(0,0,0))
    shell()
    sweep([(0,.361,-.558,.024,.023),(0,.322,-.376,.227,.137),
           (0,.287,-.09,.349,.178),(0,.293,.203,.322,.145),
           (0,.335,.380,.245,.133),(0,.369,.449,.047,.043)],
          DEEP,belly=HONEY,sides=14,cuts=2)
    sweep([(0,.286,-.435,.027,.044),(0,.282,-.546,.054,.042),
           (.009,.251,-.637,.025,.018),(.029,.243,-.669,.002,.002)],
          JADE,DEEP,sides=7,cuts=2)


def portrait():
    hinge("Neck",(0,.386,.304))
    sweep([(0,.326,.242,.116,.089),(0,.367,.356,.137,.124),
           (0,.425,.461,.109,.113),(0,.501,.562,.116,.106),
           (0,.534,.590,.084,.065)],TEAL,belly="c8b966",sides=12,cuts=2)
    hinge("Head",(0,.522,.529),"Neck")
    sweep([(0,.485,.435,.045,.062),(0,.523,.530,.137,.128),
           (0,.541,.622,.164,.136),(0,.548,.717,.137,.109),
           (0,.539,.802,.081,.072),(0,.524,.845,.036,.022)],
          JADE,belly="e7ce76",sides=16,cuts=3)
    buf = parts["Head"]
    tree = BVHTree.FromPolygons(buf.vertices,buf.faces)
    for s in (-1,1):
        def cheek(y,z,h):
            p = tree.ray_cast(Vector((s,-z+.529,y-.522)),Vector((-s,0,0)))[0]
            return Vector((p.x+s*h,y,z))
        for y0,y1,z0,z1,w,c in [(.497,.509,.618,.831,.003,INK),
                                (.531,.526,.528,.709,.011,SAND),(.593,.552,.518,.653,.012,GOLD)]:
            ps,colors,fs = [],[],[]
            for i in range(11):
                t = i/10
                y = y0+(y1-y0)*t+(.004 if c==INK else .013)*sin(pi*t)
                for d in (-1,1):
                    ps.append(cheek(y+d*w*sin(pi*t)**.55,z0+(z1-z0)*t,.004))
                    colors.append(c)
                if i:
                    k = i*2
                    fs.append((k-2,k-1,k+1,k))
            patch(buf,ps,colors,fs,flip=s<0)
        # Amber eye and pupil sit flush on the oblique cheek. A tapered
        # upper lid and a small painted catchlight retain a calm expression.
        def lens(cy,cz,h,w,layers):
            pts,colors,fs = [],[],[]
            n = 18 if w>.015 else 8
            for index,(r,depth,c) in enumerate(layers):
                for j in range(n if index else 1):
                    a = 2*pi*j/n
                    y,z = cy+h*r*sin(a),cz+w*r*cos(a)
                    if w>.015:
                        z+=.009*(1.-r)
                        y-=.004*r*cos(a)
                        if r>.72: y-=h*r*sin(a)*.35*abs(cos(a))
                    pts.append(cheek(y,z,depth))
                    colors.append(c)
                    if index: fs.append(band(index,n,j))
            patch(buf,pts,colors,fs,"Eye",s>0)
        lens(.579,.710,.036,.047,[(0,.005,INK),(.4,.005,"181727"),(.45,.005,"a55f22"),
            (.61,.004,"ffb52d"),(.72,.003,"874124"),(.78,.002,INK),(1,.0015,INK),(1.08,-.003,DEEP)])
        lens(.589,.722,.006,.007,[(0,.008,"ffffee"),(1,.007,"fff4bd")])
        lens(.554,.813,.005,.010,[(0,.002,INK),(1,.0015,DEEP)])


def leg(s,suffix,front):
    key = ("Fore" if front else "Hind")+suffix
    upper = Vector((s*.260,.346,.316 if front else -.322))
    lower = Vector((s*.401,.215,.232) if front else (s*.414,.219,-.222))
    foot = Vector((s*.370,.076,.395) if front else (s*.389,.076,-.384))
    hinge(key,upper)
    def link(a,b,w):
        v = (b-a).normalized()
        sweep([(*(a-v*.061),w*.25),(*a,w),(*a.lerp(b,.6),w*.93),
               (*b,w*.71),(*(b+v*.045),w*.13)],JADE,TEAL,belly=DEEP,
              sides=9,cuts=2,axis=0)
    link(upper,lower,.098 if front else .113)
    hinge(key+"Lower",lower,key)
    link(lower,foot,.076)
    hinge(key+"Foot",foot,key+"Lower")
    direction = Vector((s*.19,0,1) if front else (s*.89,0,.45)).normalized()
    across = Vector((direction.z,0,-direction.x))
    sweep([(*(foot-direction*.064),.026,.026),(*(foot-Vector((0,.009,0))),.067,.081),
           (*(foot+direction*.067-Vector((0,.031,0))),.049,.082),
           (*(foot+direction*.11-Vector((0,.045,0))),.013,.021)],
          TEAL,JADE,belly=DEEP,sides=10,cuts=2,axis=1)
    for k in (-1.5,-.5,.5,1.5):
        toe = foot+across*(.041*k)+direction*(.145-.019*abs(k))
        toe.y = .018
        sweep([(*(foot+across*(.028*k)+direction*.045),.015),
               (*(toe-direction*.046+Vector((0,.011,0))),.025),
               (*toe,.018),(*(toe+direction*.032+Vector((0,-.015,0))),.002)],
              JADE,SAND,belly=DEEP,sides=6,cuts=1,axis=1)
    for p in parts[key+"Foot"].vertices:
        p.z = max(p.z,-foot.y)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    body()
    portrait()
    for s,label in ((-1,"L"),(1,"R")):
        leg(s,label,True)
        leg(s,label,False)
    root = pivot("Wildling")
    nodes = {root.name:root}
    for key,parent in PARENTS.items():
        piece = parts[key]
        # Keep the common shader's UV pigment variation broad on small joints.
        piece.uv = [u*.24 for u in piece.uv]
        piece.emit(nodes[parent],key)
        node = bpy.data.objects[key]
        nodes[key] = node
        if parent!=root.name:
            node.location = blender(piece.origin-parts[parent].origin)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(NAME+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_texcoords=True)


if __name__=="__main__":
    build()
