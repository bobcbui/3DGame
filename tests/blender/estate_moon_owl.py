"""Moon owl, species 22. Blender 4.5 blender-launcher.exe --background
--factory-startup --python tests/blender/estate_moon_owl.py

Keep estate_fauna.bird's keel, colours, head, shoulder and tail origins.
All dimensions below are in model metres, Y up, +Z forward.
"""
from pathlib import Path
from math import sin, cos, pi, sqrt
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import DEST, SPECIES, parts, joint, pivot, sweep, rgb, smooth, blender

NAME, PALETTE = SPECIES[22-10]
assert NAME == "moon_owl"
UMBER, MILK, INK = PALETTE.split()
RUSSET, OCHRE, BUFF = "9a5e37", "e5ac5b", "eed2a7"
CHOCOLATE, GOLD = "482e31", "ffce68"
PARENTS = {}


def hinge(name, at, parent="Wildling"):
    PARENTS[name] = parent
    joint(name, at)


def plume(a, b, w, hue, tip, bow=(0,0,0), axis=0, depth=.4):
    a, b = Vector(a), Vector(b)
    m = a.lerp(b,.49)+Vector(bow)
    sweep([(*a,w*.42,w*depth*.66), (*m,w,w*depth), (*b,.001,.001)],
          hue,tip,axis=axis,cuts=2,sides=8)


def body():
    hinge("Body",(0,0,0))
    # Keep the existing broad keel. Replace scattered upright spikes with
    # overlapping fans following the throat and streaks on the breast.
    y,w = .89,.286
    sweep([(0,y+.051,-.545,.042,.058),(0,y+.023,-.253,w*.846,w*.94),
           (0,y,.025,w,w*1.18),(0,y-.018,.21,w*.89,w*1.11),
           (0,y+.025,.342,w*.515,w*.636),(0,y+.065,.414,.024,.038)],
          UMBER,belly=MILK,sides=22,cuts=4)
    sweep([(0,.882,.157,.184),(0,.912,.237,.182),(0,1.056,.335,.158),
           (0,1.131,.406,.138)],UMBER,belly=BUFF,sides=16,cuts=3)
    for s in (-1,1):
        for i in range(4):
            u = i/3
            a = (s*(.033+.125*u),.955,.353-.083*u)
            b = (s*(.045+.185*u),.657+.089*u,.303-.094*u)
            plume(a,b,.069,MILK,BUFF,(s*.012,-.008,.071))
            plume((a[0],.861,a[2]+.060),(b[0],.745+.068*u,b[2]+.050),
                  .014,RUSSET,UMBER,bow=(s*.012,0,.024))
        for j in range(3):
            plume((s*.081,.997,.300-.125*j),(s*.228,1.092,.046-.134*j),
                  .064,"67412e","af7548",axis=0,bow=(s*.045,.08,0))
        for i in range(3):
            u = i/2
            plume((s*(.022+.098*u),1.075,.402-.041*u),
                  (s*(.056+.143*u),.808+.061*u,.421-.084*u),
                  .066,CHOCOLATE,RUSSET,(s*.03,0,.048))
    plume((0,1.012,.433),(0,.792,.436),.060,BUFF,MILK,(0,0,.035))


def talons(s,label):
    x = s*.121
    hinge("Foot"+label,(x,.644,-.092))
    sweep([(x,.731,-.125,.069),(x,.646,-.109,.059),(x,.566,-.059,.041),
           (x,.552,-.031,.025)],UMBER,BUFF,sides=10)
    for i in (-1,0,1):
        dx = x+i*.047
        z = .067-.018*abs(i)
        sweep([(x+i*.022,.587,-.062,.021),(dx,.528,-.022,.022),
               (dx,.521,z,.017)],"b6793c",OCHRE,cuts=2,sides=8)
        sweep([(dx,.521,z,.017),(dx,.519,z+.025,.016),
               (dx,.491,z+.042,.009),(dx,.461+.009*abs(i),z+.032,.001)],
              "4c3c40","231c2a",surface="Horn",cuts=2,sides=7)
    sweep([(x,.55,-.061,.022),(x,.515,-.115,.015),(x,.48,-.088,.002)],
          "976330",INK,surface="Horn",sides=7,cuts=3)


def patch(buf, coords, tones, triangles, surface, mirror=False):
    base = len(buf.vertices)
    for at,col in zip(coords,tones):
        buf.vertices.append(Vector(blender(Vector(at)-buf.origin)))
        buf.paint.extend((*col,1.))
    for tri in triangles:
        buf.faces.append(tuple(base+k for k in (tri[::-1] if mirror else tri)))
        buf.surfaces.append(surface)
        buf.uv.extend((0.,0.)*len(tri))


def face(s):
    # An inset eye on a continuous, sloped facial disc. Its outline turns
    # down at the beak. The two cream cheek fans stop at the bridge.
    def disc(cx, cy, w, h, layers, surface="Coat", almond=0., slope=0., fan=False):
        n = 36 if fan else 24
        vertices,paints,faces = [],[],[]
        for j,(r,depth,top,bottom) in enumerate(layers):
            for k in range(n if j else 1):
                a = k*2*pi/n
                dx,dy = cos(a)*r,sin(a)*r
                x = cx+w*dx
                y = cy+h*dy*(1.-almond*abs(dx))+slope*dx
                if fan:
                    x = max(.003+.007*r,x+.031*dy)
                    if dy<0: y -= .022*dy*dy
                z = .688-.94*x*x-1.22*(y-1.147)**2+depth
                vertices.append((s*x,y,z))
                tone = rgb(bottom).lerp(rgb(top),smooth((dy+1)*.5))
                if fan and r>.61:
                    tone *= .95+.11*cos(14*a+r*2.3)
                paints.append(tone)
                if not j: continue
                m = 1+(j-1)*n
                i,l = m+k,m+(k+1)%n
                faces.append((0,i,l) if j==1 else (i-n,i,l,l-n))
        patch(parts["Head"],vertices,paints,faces,surface,s<0)

    disc(.107,1.15,.151,.160,[(0,-.004,INK,CHOCOLATE),(.46,-.003,INK,CHOCOLATE),
         (.59,.004,"5b3627","ba8248"),(.70,.008,BUFF,MILK),(.865,.004,MILK,BUFF),
         (.94,-.006,RUSSET,UMBER),(1,-.025,CHOCOLATE,INK),(.79,-.145,UMBER,BUFF)],fan=True)
    disc(.110,1.153,.080,.068,[(0,.004,INK,INK),(1,.002,"201528","462721")],
         "Eye",almond=.28,slope=.014)
    disc(.107,1.15,.060,.057,[(0,.013,"99521d",OCHRE),(.54,.012,"8f471d","ffcc43"),
         (.87,.008,"a75c16","ffe57e"),(1,.005,"43231b","cb8222")],"Eye",almond=.1)
    disc(.103,1.154,.030,.037,[(0,.016,"120e20","21172b"),(1,.014,"140f22","25182c")],"Eye")
    for ox,dy,r,tone in [(-s*.015,.018,.009,"fffde0"),(s*.012,-.027,.004,"ffeaaa")]:
        disc(.103+ox,1.153+dy,r,r,[(0,.019,tone,tone),(1,.018,tone,tone)],"Eye")


def moon():
    # A crescent on the crown, curling upward between the brows. Warp the
    # gold band around the sloping brow rather than using a flat decal.
    vs,cs,fs = [],[],[]
    skull = parts["Head"]
    tree = BVHTree.FromPolygons(skull.vertices,skull.faces)
    for i in range(19):
        u = i/18
        x = (u-.5)*.128
        fall = sqrt(1.-(2*u-1)**2)
        for k in range(3):
            y = 1.344-(.071-.017*k)*fall
            origin = Vector(blender(Vector((x,y,.92))-skull.origin))
            p = tree.ray_cast(origin, Vector((0,1,0)))[0]
            z = skull.origin.z-p.y
            vs.append((x,y,z+.004+.002*(1-abs(k-1))))
            cs.append(rgb(("c7792c","ffe5a2","f1bf68")[k]))
            if i and k:
                n=i*3+k
                fs.append((n-4,n-1,n,n-3))
    patch(parts["Head"],vs,cs,fs,"Runes")


def head():
    hinge("Head",(0,1.143,.458))
    sweep([(0,1.128,.208,.043,.029),(0,1.168,.298,.207,.188),
           (0,1.166,.440,.275,.226),(0,1.150,.550,.254,.209),
           (0,1.136,.608,.183,.149),(0,1.115,.631,.054,.080)],
          UMBER,belly=BUFF,sides=24,cuts=4)
    # Dark heart between the brows carries the gold lunar mark.
    sweep([(0,1.113,.631,.026,.034),(0,1.229,.620,.055,.061),
           (0,1.291,.571,.095,.074),(0,1.333,.521,.095,.071),
           (0,1.347,.444,.046,.041)],CHOCOLATE,UMBER,sides=16,cuts=3)
    moon()
    for s in (-1,1):
        face(s)
        for i in range(3):
            plume((s*.170,1.204-i*.054,.547),(s*(.309-i*.016),1.202-i*.081,.385),
                  .061,UMBER,BUFF if i==1 else RUSSET,(s*.016,-.009,.027),axis=1)
        # Swept ear tufts and a continuous brow arch, split into just two
        # large locks to preserve a strong outline at combat distance.
        plume((s*.119,1.300,.401),(s*.292,1.442,.288),.084,CHOCOLATE,INK,
              (s*.025,-.026,.013),axis=1,depth=.66)
        plume((s*.155,1.295,.466),(s*.294,1.403,.369),.052,RUSSET,BUFF,
              (s*.013,-.013,.014),axis=1)
        sweep([(s*.009,1.177,.678,.013,.013),(s*.064,1.219,.675,.031,.021),
               (s*.146,1.254,.646,.039,.021),(s*.227,1.283,.595,.023,.014),
               (s*.289,1.327,.470,.001,.001)],BUFF,MILK,axis=1,sides=10,cuts=3)
        plume((s*.026,1.181,.680),(s*.211,1.236,.624),.016,"331d27",INK,
              (0,.008,.018),axis=1)
    sweep([(0,1.133,.636,.036,.031),(0,1.12,.698,.043,.036),
           (0,1.089,.741,.030,.029),(0,1.036,.746,.010,.013),
           (0,1.019,.732,.001,.001)],"ae7031","251323",surface="Horn",sides=12,cuts=3)
    sweep([(0,1.080,.64,.042,.024),(0,1.068,.707,.022,.013),
           (0,1.046,.730,.003,.002)],CHOCOLATE,INK,surface="Horn",sides=8,cuts=2)


def feather(a,b,w,base,tip,bow,axis=0,barred=False):
    a,b = Vector(a),Vector(b)
    rows = []
    for t,f in [(0,.37),(.20,.82),(.42,1),(.60,.98),(.76,.92),(.88,.70),(.96,.43),(1,.014)]:
        p = a.lerp(b,t)+Vector(bow)*sin(pi*t)
        rows.append((*p,w*f,w*.209*f))

    def paint(c,t,n,p):
        # The two pale arcs follow the vane, leaving the primary tips dark.
        if barred:
            v = t-.070*abs(n.y)
            line = 1.-smooth((abs(v-.663)-.008)/.056)
            c = c.lerp(rgb("b17a4c"),line*.76)
            c = c.lerp(rgb(BUFF),smooth((v-.793)/.052)*.90)
            c = c.lerp(rgb(INK),smooth((v-.901)/.043))
        return c
    sweep(rows,base,tip,belly=base,sides=8,cuts=1,axis=axis,band=2,pattern=paint)


def wing(s,label):
    hinge("Wing"+label,(s*.118,.961,.10))
    for j in range(2):
        if j:
            hinge("Elbow"+label,(s*.493,1.015,.033),"Wing"+label)
        x0,x1,z0,z1,y = [(.115,.498,.10,.033,.966),(.444,.851,.033,.104,1.014)][j]
        sweep([(s*x0,y,z0,.070,.056),(s*(x0+.129),y+.018,z0-.018,.127,.084),
               (s*(x1-.065),y+.038,z1-.031,.126,.070),(s*x1,y+.034,z1,.066,.046)],
              UMBER,RUSSET,belly=BUFF,axis=2,sides=12,cuts=2)
        for i in range(5):
            u = i/5
            x = x0+.053+.319*u
            z = z0*(1-u)+z1*u
            q = y+.038*u
            length = .538+.098*j+.052*u
            feather((s*x,q,z),(s*(x+.104+.061*j),q-.064,z-length),.088,
                    UMBER,INK,(s*.035,.046,-.048),barred=True)
            for d in (-1.,1.):
                feather((s*x,q+d*.022,z+.048),(s*(x+.135),q+d*.032,z-.33),.074,
                        CHOCOLATE,"9e7957" if d>0 else BUFF,(s*.005,d*.074,0))
                feather((s*x,q+d*.04,z+.050),(s*(x+.133),q+d*.060,z-.201),.076,
                        RUSSET if d>0 else BUFF,UMBER if d>0 else MILK,(0,d*.076,0))
    hinge("Wrist"+label,(s*.827,1.027,.104),"Elbow"+label)
    sweep([(s*.745,1.047,.059,.087,.061),(s*.855,1.064,.088,.115,.081),
           (s*1.031,1.097,.096,.103,.060),(s*1.172,1.116,.106,.049,.021),
           (s*1.266,1.112,.129,.007,.003)],UMBER,INK,belly=BUFF,axis=2,sides=10,cuts=2)
    for i in range(8):
        u = i/7
        x = .766+.107*u
        tip = .876+.425*sin(u*1.69)
        z = -.591+.728*u**1.4
        feather((s*x,1.028+.035*u,.042+.096*u),(s*tip,.99+.117*u,z),.093-.035*u,
                CHOCOLATE,INK,(s*.051,.041,0),axis=0 if i<3 else 2,barred=True)
    for i in range(5):
        u = i/4
        for d in (-1.,1.):
            feather((s*.732,1.037+d*.018,.086),
                    (s*(.88+.256*u),1.034+d*.021+.060*u,-.280+.401*u),.081,
                    UMBER,CHOCOLATE if d>0 else BUFF,(s*.023,d*.053,.025),axis=0 if i<2 else 2)


def tail():
    hinge("Tail",(0,.89,-.21))
    for i in range(-4,5):
        feather((.025*i,.913,-.229),(.071*i,.845-.018*abs(i),-.756+.035*abs(i)),
                .095,UMBER,INK,(0,.061,0),barred=True)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    body()
    head()
    tail()
    for s,label in ((-1,"L"),(1,"R")):
        talons(s,label)
        wing(s,label)
    root = pivot("Wildling")
    for name,parent in PARENTS.items():
        p = parts[name]
        p.emit(bpy.data.objects[parent],name)
        if parent!=root.name:
            bpy.data.objects[name].location = blender(p.origin-parts[parent].origin)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(NAME+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_texcoords=True)


if __name__=="__main__":
    build()
