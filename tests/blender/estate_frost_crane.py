"""Island crane. Run Blender 4.5 blender-launcher.exe --background
--factory-startup --python tests/blender/estate_frost_crane.py

Y up, +Z forward. All control points below are in the original crane's
metre coordinates. Bind with the wings extended and the feet on y=0.
"""
from pathlib import Path
from math import pi, sin, cos
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sculpt_beasts as source
from estate_fauna import DEST, parts, joint, sweep, oval, rgb, blender, smooth

INK, BLUE, ICE, WHITE = "213157", "3267a9", "8cdff7", "fffceb"
PARENTS = {}


def hinge(name, parent, at):
    PARENTS[name] = parent
    joint(name, at)


def frame():
    """Keep the authored body, neck curve, red cap, cranium and golden bill.
    Move only the head and bill to the new atlas joint above the neck."""
    source.crane(source.pivot("Crane"))
    bpy.context.view_layer.update()
    hinge("Body", None, (0,.93,0))
    hinge("Neck", "Body", (0,1,.215))
    hinge("Head", "Neck", (0,1.53,.361))
    for name in ["Breast","Curved neck","Crown","Vermilion cap","Beak"]:
        obj = bpy.data.objects[name]
        buf = parts[{"Breast":"Body","Curved neck":"Neck"}.get(name,"Head")]
        data = obj.data
        offset = len(buf.vertices)
        for vertex in data.vertices:
            p = obj.matrix_world @ vertex.co
            x,y,z = abs(p.x),p.z,-p.y
            c = Vector(data.color_attributes["Paint"].data[vertex.index].color[:3])
            if name=="Breast":
                c = rgb("a2bbd2").lerp(rgb(WHITE),smooth((y-.697)/.315))
                c = c.lerp(rgb(BLUE),.29*smooth((-z-.21)/.25))
            elif name=="Curved neck":
                # Long dark cheek stripe eases into the base of the throat.
                c = rgb("c6d9e5").lerp(rgb(WHITE),smooth((z-.25)*9.))
                stripe = smooth((x-.036)/.022)*smooth((y-1.103)/.255)
                c = c.lerp(rgb(INK),stripe)
            elif name=="Vermilion cap":
                c = rgb("9d2038").lerp(rgb("fa5741"),smooth((y-1.589)/.049))
            elif name=="Beak":
                c = c.lerp(rgb("edab50"),.58*smooth((y-1.529)/.038))
                c = c.lerp(rgb("432f30"),smooth((z-.676)/.084))
            buf.vertices.append(p-Vector(blender(buf.origin)))
            buf.paint.extend((*c,1.))
        for face in data.polygons:
            buf.faces.append(tuple(offset+i for i in face.vertices))
            buf.surfaces.append("Horn" if name=="Beak" else "Coat")
            for loop in face.loop_indices:
                buf.uv.extend(data.uv_layers[0].data[loop].uv if data.uv_layers else (0.,0.))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def taper(a,b,w,root,tip,*,bow=(0,0,0),axis=0,flat=.45,kind="Coat"):
    a,b = Vector(a),Vector(b)
    mid = a.lerp(b,.5)+Vector(bow)
    sweep([(*a,w*.48,w*.3),(*mid,w,w*flat),(*b,.0008,.0007)],root,tip,
          surface=kind,axis=axis,sides=8,cuts=2)


def eye(s):
    # Project the almond and the iris onto the same slanted facial plane.
    # The iris turns slightly forwards so the crane can be read head-on.
    origin = Vector((s*.081,1.563,.469))
    outward = Vector((s*.834,.025,.55)).normalized()
    forward = Vector((-s*.55,0,.834))
    up = Vector((0,1,0))
    buf = parts["Head"]

    def lens(cx,cy,w,h,depth,top,bottom,taper=0):
        offset = len(buf.vertices)
        n = 16
        for i in range(4):
            r = i/3
            for j in range(n if i else 1):
                a = 2*pi*j/n
                dx,dy = r*cos(a),r*sin(a)
                u,v = cx+dx*w,cy+dy*h*(1.-taper*abs(dx))
                v -= u*.12
                p = origin+forward*u+up*v+outward*(depth+.009-5.8*(u*u+v*v))
                buf.vertices.append(Vector(blender(p-buf.origin)))
                buf.paint.extend((*rgb(bottom).lerp(rgb(top),smooth((dy+1)*.5)),1.))
                if not i: continue
                k,l = offset+1+(i-1)*n+j,offset+1+(i-1)*n+(j+1)%n
                poly = (offset,k,l) if i==1 else (k-n,k,l,l-n)
                buf.faces.append(poly[::-1] if s>0 else poly)
                buf.uv.extend((0.,0.)*len(poly))
                buf.surfaces.append("Eye")
    lens(-.011,.001,.060,.032,.003,"14203e","284265",.36)
    lens(.005,.001,.041,.026,.004,"130f2d","42312c",.40)
    lens(.011,-.001,.021,.020,.005,"914125","ffcf52")
    lens(.015,.002,.011,.014,.006,"171627","2b2631")
    lens(.021,.011,.0057,.0055,.007,"ffffff","fff6cc")
    lens(.004,-.014,.0028,.0025,.007,"fffadf","ffc46c")


def head():
    joint("Head")
    for s in (-1,1):
        eye(s)
        # The three colours of the old crest, tucked into the nape.
        for i,(base,tip) in enumerate([("8d3448","ed654d"),("c3904f","ffe198"),(INK,ICE)]):
            taper((s*.044,1.596-i*.018,.433),(s*(.084+i*.024),1.626-i*.036,.147-i*.042),
                  .036,base,tip,bow=(s*.023,.009-i*.011,0),axis=0)
        taper((s*.054,1.584,.509),(s*.086,1.585,.327),.009,WHITE,"e9ce94",
              bow=(s*.018,.013,0),axis=1)
        taper((s*.065,1.536,.468),(s*.086,1.486,.286),.014,WHITE,ICE,
              bow=(s*.016,-.011,0),axis=1)
        # Mandible seam and a nostril just ahead of the cere.
        sweep([(s*.046,1.544,.508,.003),(s*.041,1.539,.579,.0038),
               (s*.023,1.536,.665,.002),(s*.004,1.533,.745,.0005)],
              "653d2a",surface="Horn",cuts=2,sides=6)
        oval((s*.040,1.557,.559),(.003,.004,.016),"673a26",finish="Horn",n=8)


def breast():
    joint("Body")
    for s in (-1,1):
        # Recut the blue and gold collar of the island mantle around the
        # breast, below the moving neck. Two white tufts frame the pendant.
        for j in range(3):
            taper((s*(.087+j*.036),1.07,.194-j*.044),
                  (s*(.110+j*.047),.790+j*.016,.190-j*.104),
                  .050,WHITE,"b8daed",bow=(s*.023,.015,.053),axis=0)
        for w,offset,tone in [(.027,.0,INK),(.012,.017,"dcaa58")]:
            sweep([(s*.108,1.093,.242+offset,w),(s*.147,1.026,.256+offset,w),
                   (s*.104,.950,.289+offset,w),(0,.904,.326+offset,w*.64)],
                  tone,surface="Horn",axis=2,sides=8,cuts=3)
    for w,h,z,tone,finish in [(.066,.097,.344,"e7ac56","Horn"),(.049,.078,.365,"139ddc","Runes")]:
        sweep([(0,.906-h,z,.001,.001),(0,.896,z,w,w*.58),
               (0,.923,z,w*.87,w*.51),(0,.906+h*.69,z,.001,.001)],
              tone,"b3faff" if finish=="Runes" else "ffe6a6",surface=finish,sides=6,cuts=1)


def legs(s,label):
    x = s*.101
    hinge("Thigh"+label,"Body",(x,.82,-.02))
    sweep([(x,.875,.015,.070),(x,.769,-.018,.057),(x,.683,-.043,.034),(x,.634,-.060,.005)],
          "e4eced","758fb0",sides=10)
    sweep([(x,.758,-.019,.032),(x,.636,-.054,.025),(x,.488,-.110,.020),
           (x,.457,-.114,.031),(x,.431,-.109,.01)],"283858","445578",sides=10)
    hinge("Shin"+label,"Thigh"+label,(x,.454,-.114))
    sweep([(x,.482,-.114,.015),(x,.457,-.114,.032),(x,.414,-.103,.022),
           (x,.131,.012,.016),(x,.044,.044,.023)],"3e4e71","856244",sides=10)
    sweep([(x,.427,-.108,.026),(x,.416,-.103,.025),(x,.404,-.099,.023)],
          "a26c39","ecbb6d",sides=8,cuts=1)
    hinge("Foot"+label,"Shin"+label,(x,.038,.044))
    oval((x,.032,.047),(.026,.026,.038),"9f764d",n=10)
    for k in (-1,0,1,2):
        tx = x+(.069*k if k!=2 else 0.)
        tz = [.205,.163,-.033][abs(k)]
        sweep([(x,.032,.044,.015,.016),((x+tx)*.5,.012,.022+tz*.5,.011,.012),
               (tx,.008,tz,.007,.008),(tx+.005*(k%2),.002,tz+(.016 if k!=2 else -.008),.0006,.0007)],
              "bb8f56","473541",sides=8,cuts=2)
    buf = parts["Foot"+label]
    for p in buf.vertices:
        p.z = max(-buf.origin.y,p.z)


def vane(a,b,w,root,tip,bow,*,frost=False,crystal=False):
    """Cambered, overlapping closed vanes. Paint mirrored chevrons on both
    sides of the outer primaries so unfolding reveals the same ice pattern."""
    a,b = Vector(a),Vector(b)
    rows = []
    for t,k in [(0,.32),(.20,.89),(.46,1),(.71,.81),(.88,.52),(1,.018)]:
        p = a.lerp(b,t)+Vector(bow)*sin(pi*t)
        rows.append((*p,w*k,w*k*.23))

    def tint(c,t,n,p):
        span = abs(n.y)
        if frost:
            chevron = smooth((t+.16*span-.762)*24)
            rim = smooth((t+.14*span-.885)*24)
            c = c.lerp(rgb(ICE),chevron*.95).lerp(rgb(BLUE),rim*.78)
        if crystal:
            c = rgb("1a519c").lerp(rgb("87eeff"),t)
            c = c.lerp(rgb("ebfff8"),smooth((span-.81)*5)*.74)
        return c
    sweep(rows,root,tip,belly=INK if frost else root,axis=2 if abs(b.x-a.x)>.20 else 0,
          surface="Runes" if crystal else "Coat",sides=8,cuts=2 if frost else 1,pattern=tint,band=2)


def wing(s,label):
    hinge("Wing"+label,"Body",(s*.157,1.035,.118))
    for j in range(2):
        if j:
            hinge("Elbow"+label,"Wing"+label,(s*.458,1.035,-.007))
        # Scapulars and forewing cover the hinge even in an upstroke.
        start,stop = ((.118,.487) if j==0 else (.418,.802))
        z0,z1 = ((.108,-.008) if j==0 else (-.008,.046))
        sweep([(s*start,1.04,z0,.073,.050),
               (s*(start+.088),1.041,z0-.061,.143,.065),
               (s*(stop-.095),1.043,z1-.058,.129,.056),
               (s*stop,1.042,z1,.071,.031)],WHITE,"d6ebed",axis=2,sides=12)
        for i in range(5):
            u = i/4
            x = start+.035+u*(stop-start-.113)
            z = z0*(1-u)+z1*u
            y = 1.026+.002*i
            vane((s*x,y,z),(s*(x+.115+.048*j),y-.054,z-.354-.033*j),
                 .061,BLUE,INK,(0,.008,-.028),frost=True)
            vane((s*x,y+.029,z+.008),(s*(x+.108),y-.012,z-.268),
                 .065,WHITE,"afdae9",(0,.045,-.013))
            vane((s*x,y+.058,z+.031),(s*(x+.119),y+.041,z-.166),
                 .061,"e9f7ee",WHITE,(0,.026,0))
            # The undersides face the viewer when the wings fold.
            vane((s*x,y-.006,z+.036),(s*(x+.124),y-.065,z-.247),
                 .069,"e1ecf6","94cbe0",(0,-.049,-.010))
            vane((s*x,y+.018,z+.060),(s*(x+.116),y-.046,z-.147),
                 .066,WHITE,"f2fafc",(0,-.069,-.018))
    hinge("Wrist"+label,"Elbow"+label,(s*.77,1.045,.045))
    for i in range(8):
        u = i/7
        x = .726+.135*u
        tip = .898+.405*sin(u*1.65)
        end_z = -.405+.375*u**1.48
        vane((s*x,1.023+i*.004,-.037+u*.11),(s*tip,1.+u*.135,end_z),
             .075-.018*u,INK,"214985",(s*.036,-.022,.018),frost=True)
    for i in range(6):
        u = i/5
        vane((s*(.71+u*.113),1.055+u*.021,.032),(s*(.853+.295*u),1.02+u*.105,-.239+.267*u),
             .061,"eefbff","75bbd9",(s*.005,.038,.03))
        vane((s*(.70+u*.113),1.03+u*.021,.032),(s*(.853+.295*u),.962+u*.114,-.239+.267*u),
             .063,"d3eaf9","75bbd9",(s*.005,-.058,.03))
    vane((s*.735,1.052,.056),(s*1.126,1.144,.064),.056,WHITE,ICE,(0,.026,.028),crystal=True)


def tail():
    hinge("Tail","Body",(0,.965,-.335))
    for s in (-1,1):
        for i in range(4):
            u = i/3
            vane((s*.058,1.-.018*u,-.238),(s*(.064+.192*u),1.137-.238*u,-.972+.254*u),
                 .079,BLUE,INK,(s*.024,.081,0),frost=True)
        # Separate the six long island plumes from the short black tail fan.
        for i in range(3):
            vane((s*.061,1.01,-.22),(s*(.29-i*.067),1.285+i*.058,-.773-i*.132),
                 .062,BLUE,ICE,(s*.046,-.070,0),crystal=i==1)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    frame()
    head()
    breast()
    tail()
    for s,label in ((-1,"L"),(1,"R")):
        wing(s,label)
        legs(s,label)
    for name,parent in PARENTS.items():
        part = parts[name]
        part.emit(None,name)
        node = bpy.data.objects[name]
        if parent:
            node.parent = bpy.data.objects[parent]
            node.location = blender(part.origin-parts[parent].origin)
    assert len(bpy.context.scene.objects)==16
    bpy.ops.export_scene.gltf(filepath=str(DEST/"frost_crane.glb"),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_texcoords=True)


if __name__=="__main__":
    build()
