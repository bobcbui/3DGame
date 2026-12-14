"""Star moth, species 21. Blender 4.5 blender-launcher.exe --background
--factory-startup --python tests/blender/estate_star_moth.py

The estate_fauna arthropod's Y-up, +Z-facing thorax and both wing pivots
are preserved. A forewing carries its hindwing on the companion rig.
"""
from pathlib import Path
from math import cos, sin, pi
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import DEST, SPECIES, parts, joint, pivot, sweep, oval, rgb, blender, smooth

NAME, PALETTE = SPECIES[21-10]
assert NAME == "star_moth"
IRIS, ICE, INK = PALETTE.split()
VIOLET, HAZE, SKY = "7150c5", "cdacfa", "68dff8"
ABYSS, MOON, GOLD = "181735", "dcffff", "ffd990"
PARENTS = {}


def hinge(name, at, parent="Wildling"):
    PARENTS[name] = parent
    joint(name, at)


def taper(a,b,w,base,tip,bow,axis=0,flat=.53,m="Coat",sides=7):
    centre = Vector(a).lerp(Vector(b),.50)+Vector(bow)
    sweep([(*a,w*.48,w*flat*.64),(*centre,w,w*flat),(*b,.0006,.0005)],base,tip,
          surface=m,axis=axis,sides=sides,cuts=2)


def patch(buf,points,paint,face,flip=False,mat="Coat"):
    start = len(buf.vertices)
    buf.vertices.extend(Vector(blender(Vector(p)-buf.origin)) for p in points)
    for tone in paint:
        buf.paint.extend((*rgb(tone),1.))
    for tri in face:
        buf.faces.append(tuple(start+k for k in (tri[::-1] if flip else tri)))
        buf.uv.extend((0.,0.)*len(tri))
        buf.surfaces.append(mat)


def star(buf,point,w,h,flip=False):
    coords = [point(0,0)]
    colors = [MOON]
    faces = []
    for i in range(16):
        a = i*pi/8
        r = (1.,.34,.22,.34)[i%4]
        coords.append(point(w*r*cos(a),h*r*sin(a)))
        colors.append(MOON if i%4==0 else SKY)
        faces.append((0,1+i,1+(i+1)%16))
    patch(buf,coords,colors,faces,flip,"Runes")


def crescent(buf,point,w,flip):
    points,colors,faces = [],[],[]
    for i in range(17):
        t = i/16
        z = w*(2*t-1)
        fall = sin(pi*t)**.68
        for j in range(3):
            x = w*((.38+.26*j)*fall-.50)
            points.append(point(x,z))
            colors.append((SKY,MOON,GOLD)[j])
            k = i*3+j
            if i and j: faces.append((k-4,k-3,k,k-1))
    patch(buf,points,colors,faces,flip,"Runes")


def thorax():
    hinge("Body",(0,0,0))
    oval((0,.944,.013),(.167,.171,.238),VIOLET,ICE,n=16)
    # The pale mantle breaks into a few broad tufts at the wing bases.
    for s in (-1,1):
        for i in range(4):
            u = i/3
            taper((s*.044,1.049,.138-.048*u),
                  (s*(.100+.112*u),1.150-.154*u,.022-.053*u),.060,
                  MOON,ICE,(s*.032,.039,.04),axis=2)
            taper((s*.075,.991,.163-.127*u),
                  (s*(.140+.052*u),.85+.032*u,.177-.261*u),.057,
                  "e9e6fa","84beef",(s*.031,-.016,.021),axis=2)
        taper((s*.081,.903,.116),(s*.061,.785,.234),.058,INK,VIOLET,
              (s*.031,-.022,.037))
    oval((0,.838,.185),(.090,.086,.094),INK,VIOLET,n=12)
    star(parts["Body"],lambda x,y:(x,.833+y,.286-4.2*(x*x+y*y)),.071,.082)
    hinge("Tail",(0,.94,-.116))
    def bands(c,t,n,p):
        wash = smooth((n.y+.54)*1.1)
        dark = rgb(INK).lerp(rgb(IRIS),wash)
        return dark.lerp(rgb(ICE),.70*smooth((cos(t*26)-.16)*1.6))
    sweep([(0,.947,-.069,.133,.131),(0,.925,-.211,.151,.145),
           (0,.901,-.327,.124,.115),(0,.882,-.451,.068,.070),
           (0,.891,-.519,.011,.015)],VIOLET,ICE,pattern=bands,sides=14,cuts=4)
    for s in (-1,1):
        for i in range(3):
            z = -.168-i*.084
            taper((s*.053,.987-i*.024,z),(s*(.154-i*.013),.886,z-.123),
                  .043,IRIS,HAZE,(s*.029,.014,0),axis=1)


def face():
    hinge("Head",(0,.968,.199))
    oval((0,.963,.232),(.150,.136,.142),INK,"5952a6",n=16)
    for s in (-1,1):
        oval((s*.093,.978,.306),(.058,.070,.044),ABYSS,INK,n=12)
        oval((s*.098,.975,.321),(.048,.057,.039),"292454",ICE,finish="Eye",n=12)
        oval((s*.099,.982,.340),(.030,.036,.023),"121730","21458d",finish="Eye",n=10)
        oval((s*.099-.009,.998,.361),(.011,.010,.006),MOON,finish="Eye",n=7)
        taper((s*.023,1.03,.337),(s*.148,1.055,.236),.019,ICE,HAZE,
              (s*.019,.019,.013),axis=1)
        taper((s*.013,.920,.327),(s*.056,.893,.369),.014,VIOLET,HAZE,(0,-.004,.009))
    star(parts["Head"],lambda x,y:(x,1.025+y,.362-3.7*(x*x+y*y)-.46*y),.032,.044)


def antenna(s,label):
    hinge("Antenna"+label,(s*.063,1.043,.274),"Head")
    def point(t):
        return Vector((s*(.063+.186*t+.047*sin(t*pi)),1.043+.346*t+.026*sin(t*pi),
                       .274+.056*t-.054*sin(t*pi)))
    sweep([(*point(i/5),.013-.007*i/5) for i in range(6)],VIOLET,ICE,
          axis=2,sides=7,cuts=2)
    # Paired branches taper away from the rachis, like a silk moth's comb.
    for i in range(10):
        t = .12+i*.078
        mid = point(t)
        for d in (-1,1):
            span = (.016+.059*sin(t*pi))*(.72 if d<0 else 1.)
            tip = point(t+.10)+Vector((s*d*span,-d*span*.51,-.007))
            taper(mid,tip,.012,IRIS if d<0 else VIOLET,ICE,(s*d*.004,.004,0),axis=2,sides=4)
    oval(tuple(point(1.)),(.013,.019,.013),ICE,finish="Runes",n=7)


def legs(s,label):
    for i,(name,x,y,z) in enumerate([("Fore",.102,.895,.113),
                                     ("Mid",.112,.883,.0),("Hind",.097,.889,-.090)]):
        hinge(name+label,(s*x,y,z))
        dz = (.149,.008,-.141)[i]
        toe = (s*(.171+i*.036),.673+i*.010,z+dz)
        sweep([(s*x,y,z,.023),(s*(x+.078),.862,z+.29*dz,.021),
               (s*(x+.117),.802,z+.62*dz,.016),(*toe,.010),
               (toe[0]+s*.032,toe[1]-.009,toe[2]+.05,.002)],INK,HAZE,
               surface="Horn",sides=7,cuts=2)


# Outlines run counter-clockwise in the unfolded right wing's XZ plane.
# Each half of the thin cambered shell carries the same eye and bands.
FORE = [(.114,.018),(.260,-.081),(.418,-.154),(.563,-.190),
        (.693,-.163),(.794,-.113),(.868,-.030),(.927,.048),
        (.967,.162),(1.004,.334),(.894,.360),(.664,.327),
        (.465,.288),(.278,.209),(.174,.117)]
HIND = [(.107,-.074),(.135,-.243),(.236,-.399),(.385,-.51),
        (.524,-.568),(.642,-.601),(.709,-.576),(.760,-.458),
        (.749,-.302),(.684,-.193),(.549,-.109),(.421,-.066),
        (.265,-.043)]


def wing(s,label,hind):
    name = ("HindWing" if hind else "Wing")+label
    if hind: hinge(name,(s*.121,1.068,-.083),"Wing"+label)
    else: hinge(name,(s*.117,1.101,0))
    buf = parts[name]
    center = Vector((.468,-.302) if hind else (.622,.089))
    outline = [Vector(p) for p in (HIND if hind else FORE)]
    edge = []
    for j,b in enumerate(outline):
        a,c,d = outline[j-1],outline[(j+1)%len(outline)],outline[(j+2)%len(outline)]
        for i in range(2):
            t = i/2
            edge.append(b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*(b-c)+d-a))))
    n = len(edge)

    def height(x,z):
        if hind:
            return 1.068+.35*(x-.121)+.089*(z+.083)-.18*(x-.45)**2
        return 1.101+.56*(x-.117)-.424*z-.19*(x-.55)**2

    layers = [(0,ABYSS),(.33,INK),(.39,SKY),(.45,MOON),(.54,VIOLET),(.66,INK),
              (1.05,"aa80ef"),(1.19,IRIS),(1.44,INK),(1.62,"618ddc"),(1.70,ICE),
              (1.76,INK),(1.91,INK),(1.955,"706fc7"),(2,SKY)]
    for top in (1,-1):
        coords,colors,faces = [],[],[]
        for row,(t,hue) in enumerate(layers):
            for j,corner in enumerate(edge if row else [center]):
                dr = corner-center
                inner = dr.normalized()*(.157 if hind else .165)
                v = inner*t if t<=1 else inner.lerp(dr,t-1)
                x,z = center+v
                # Break the two contour bands into scallops at the veins.
                vein = j%2==0
                if t>1. and t<1.9 and vein:
                    x,z = Vector((x,z)).lerp(corner,-.095)
                depth = .011 if t<1. else .011-.008*(t-1.)
                coords.append((s*x,height(x,z)+top*depth,z))
                pigment = hue
                if t>1 and t<1.83 and vein:
                    pigment = VIOLET if t>1.52 else "49318d"
                if t>1.70 and t<1.955 and j%4==1:
                    pigment = "396ab3" if t<1.90 else MOON
                if t==1.62 and j%6==1:
                    pigment = GOLD
                colors.append(pigment)
                if row:
                    start = 1+(row-1)*n
                    m,l = start+j,start+(j+1)%n
                    faces.append((0,m,l) if row==1 else (m-n,m,l,l-n))
        if top>0: start_top = len(buf.vertices)+len(coords)-n
        else: start_bottom = len(buf.vertices)+len(coords)-n
        flip = top*s>0
        patch(buf,coords,colors,faces,flip)

        def mark(dx,dz):
            x,z = center+Vector((dx,dz))
            return (s*x,height(x,z)+top*.014,z)
        if hind: crescent(buf,mark,.056,flip)
        else: star(buf,mark,.064,.075,flip)
    for j in range(n):
        k=(j+1)%n
        q=(start_top+j,start_top+k,start_bottom+k,start_bottom+j)
        buf.faces.append(q if s>0 else q[::-1])
        buf.surfaces.append("Coat")
        buf.uv.extend((0.,0.)*4)
    if hind:
        # Slim paired tails sweep back with the hindwing, clear of the feet.
        y = height(.489,-.472)
        taper((s*.489,y,-.472),(s*.559,.966,-.817),.061,INK,ICE,
              (s*.053,.061,-.004),axis=0,flat=.29)
        taper((s*.475,y,-.474),(s*.541,.990,-.789),.018,IRIS,SKY,
              (s*.054,.074,-.006),axis=0)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    thorax()
    face()
    for s,label in ((-1,"L"),(1,"R")):
        antenna(s,label)
        legs(s,label)
        wing(s,label,False)
        wing(s,label,True)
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
