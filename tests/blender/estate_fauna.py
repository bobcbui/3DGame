"""Articulated animals for the estate. Run with Blender 4.5 -b --python <this file>.
Y-up, metres, face +Z. One mesh per animated hinge; painted surfaces share materials.
"""
from pathlib import Path
import sys
import math
from random import Random
import bpy
from mathutils import Vector
from math import sin, cos, pi
sys.path.insert(0, str(Path(__file__).resolve().parent))
from sculpt_beasts import rgb, material, pivot, blender, smooth

DEST = Path(__file__).resolve().parents[2] / "games/princess/assets/fauna"
DEST.mkdir(parents=True, exist_ok=True)
SNOW, INK, GOLD, MILK = "fff7df", "252238", "ffb643", "ffdfac"
AXES = [Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1))]
SIDES = (-1, 1)
parts = {}
hinge = "Body"


class Piece:
    def __init__(self, at):
        self.origin = Vector(at)
        self.uv = []
        self.vertices, self.faces, self.paint, self.surfaces = [], [], [], []

    def emit(self, parent, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        surfaces = sorted(set(self.surfaces))
        for key in surfaces:
            mesh.materials.append(material(key))
        mesh.polygons.foreach_set("material_index", [surfaces.index(k) for k in self.surfaces])
        for face in mesh.polygons:
            face.use_smooth = True
        attr = mesh.color_attributes.new(name="Paint", type="FLOAT_COLOR", domain="POINT")
        attr.data.foreach_set("color", self.paint)
        layout = mesh.uv_layers.new(name="Growth")
        assert len(self.uv) == len(mesh.loops) * 2
        layout.data.foreach_set("uv", self.uv)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = parent
        obj.location = blender(self.origin)


def joint(name="Body", at=(0,0,0)):
    global hinge
    hinge = name
    if name not in parts:
        parts[name] = Piece(at)


def section(rows, t):
    n = len(rows)-1
    i = min(n-1, int(t*n))
    f = t*n-i
    a, b, c, d = rows[max(0,i-1)], rows[i], rows[i+1], rows[min(n,i+2)]
    return [(2*j+(k-h)*f+(2*h-5*j+4*k-l)*f*f+(3*(j-k)+l-h)*f*f*f)*.5
            for h,j,k,l in zip(a,b,c,d)]


def sweep(rows, main, tip=None, belly=None, surface="Coat", sides=10, cuts=3, pattern=None, axis=0, band=0, nap=0):
    """Carry an elliptical section along a spline without flipping at vertical tangents."""
    obj = parts[hinge]
    first = len(obj.vertices)
    count = (len(rows)-1)*cuts
    samples = [section(rows, j/count) for j in range(count+1)]
    lateral = AXES[axis]
    top, bottom, end = rgb(main), rgb(belly or main)*.65, rgb(tip or main)
    for j, row in enumerate(samples):
        u = j/count
        center = Vector(row[:3])
        direction = (Vector(samples[min(count,j+1)][:3])-Vector(samples[max(0,j-1)][:3])).normalized()
        if abs(lateral.dot(direction))>.995:
            lateral = min(AXES, key=lambda a:abs(a.dot(direction)))
        lateral = (lateral-direction*lateral.dot(direction)).normalized()
        upward = direction.cross(lateral)
        for k in range(sides):
            a = 2*pi*k/sides
            v = cos(a)*lateral+sin(a)*upward
            pos = center+lateral*(max(row[3],.0001)*cos(a))+upward*(max(row[-1],.0001)*sin(a))
            color = bottom.lerp(top, smooth((v.y+.85)*.85))
            if tip: color = color.lerp(end, smooth((u-.44)*1.9))
            if pattern: color = pattern(color,u,v,pos)
            obj.vertices.append(Vector(blender(pos-obj.origin)))
            obj.paint.extend((*color,1))
            if j:
                m = first+(j-1)*sides
                l = (k+1)%sides
                # Unwrap around each part without splitting normals at the seam.
                # U runs root to tip. The second band marks flight feathers.
                start, end_u = band + (j-1)/count, band + u
                lo, hi = 1-k/sides, 1-(k+1)/sides
                obj.uv.extend((start,lo,start,hi,end_u,hi,end_u,lo))
                obj.faces.append((m+k,m+l,m+l+sides,m+k+sides))
                obj.surfaces.append(surface)
    for b,reverse in ((first,True),(first+sides*count,False)):
        obj.uv.extend([band if reverse else band+1, .5]*sides)
        obj.faces.append(tuple(b+k for k in (reversed(range(sides)) if reverse else range(sides))))
        obj.surfaces.append(surface)

    if nap:
        guard_hairs(obj,first,sides,count,nap)


def guard_hairs(obj,first,sides,count,amount):
    """Soft breaks in the coat silhouette. Use the existing painted mesh
    and joint, so this adds neither alpha sorting nor extra draw calls."""
    rng=Random(first + sides*count)
    for j in range(2,count-1):
        for k in range(sides):
            if rng.random()>.175: continue
            i=first+j*sides+k
            l=first+j*sides+(k+1)%sides
            across=obj.vertices[l]-obj.vertices[i]
            along=obj.vertices[i+sides]-obj.vertices[i-sides]
            if across.length < .022 or along.length < .022: continue
            n=across.cross(along).normalized()
            base = obj.vertices[i]+across*rng.uniform(.25,.75)-n*.012
            width=across.normalized()*min(.045,across.length*.8)*rng.uniform(.82,1.0)
            end=base+along.normalized()*amount*rng.uniform(.85,1.23)+width*rng.uniform(-.57,.57)
            end+=n*rng.uniform(.013,.024)
            ridge=base.lerp(end,.56)+n*.009
            v=len(obj.vertices)
            tint=Vector(obj.paint[i*4:i*4+3])
            shade=rng.uniform(.94,1.04)
            for p,light in [(base-width,.93),(base+width,.93),(ridge,1.02),(end,1.18)]:
                obj.vertices.append(p)
                obj.paint.extend((*(tint*light*shade),1))
            order = [(0,1,2),(0,2,3),(2,1,3)]
            for tri in order:
                if amount<0: tri=tri[::-1]
                obj.faces.append(tuple(v+a for a in tri))
                for m in tri:
                    obj.uv.extend(((j+[0,0,-.65,-1][m])/count,1-(k+[0,1,.5,.5][m])/sides))
                obj.surfaces.append("Coat")


def oval(at, size, color, belly=None, finish="Coat", n=12, pattern=None):
    x,y,z=at
    a,b,c=size
    rings=max(6,n*2//3)
    sweep([(x,y,z-c*cos(i*pi/rings),a*sin(i*pi/rings),b*sin(i*pi/rings))
           for i in range(rings+1)],color,belly=belly,sides=n,cuts=1,surface=finish,pattern=pattern)


def quill(start, end, radius, color, tip=GOLD, bow=(0,0,0), flat=.62, axis=0):
    a,b=Vector(start),Vector(end)
    mid=a.lerp(b,.48)+Vector(bow)
    sweep([(*a,radius*.58,radius*.5),(*mid,radius,radius*flat),(*b,.002,.002)],
          color,tip,surface="Horn",axis=axis,sides=8)


def eye(s,x,y,z,r,iris="f39331"):
    # Recessed almond, iris, tapered pupil and one restrained catchlight.
    r *= .894
    for dx,dy,dz,w,h,d,col in [
        (0,.04,-.12,1.16,1.04,.72,"24182e"),(.10,-.045,.102,.98,.89,.602,iris),
        (.19,.106,.322,.48,.65,.445,"18162a"),(.43,.371,.63,.173,.15,.135,"fffdf2"),
        (.06,-.408,.629,.092,.07,.076,"ffe6bf")]:
        oval((s*(x+dx*r),y+dy*r,z+dz*r),(r*w,r*h,r*d),col,finish="Eye",n=10 if w>.23 else 7)


def gem(point, width, color):
    x,y,z=point
    for dy,size,tint in [(0,1.35,GOLD),(.018,1,color)]:
        sweep([(x,y-width*size,z+dy,0),(x,y,z+dy,.69*size*width,.40*size*width),
               (x,y+width*size,z+dy,0)],tint,SNOW if dy else MILK,surface="Runes",cuts=1,sides=6)


def dapple(color,u,v,p):
    wave = sin(p.z*32+v.y*5+sin(p.y*12))
    if .15<u<.84 and -.12<v.y<.76 and wave>.64:
        return color.lerp(rgb(MILK),.72)
    return color


def plume(s,at,length,h,w,fur,inside="ffa692",round_tip=False):
    x,y,z=at
    for ofs, factor, paint in [(0,1,fur),(.039,.64,inside)]:
        rows=[]
        for t,r in [(0,.54),(.39,1),(.76,.78),(.94,.42 if round_tip else .20),(1,.005)]:
            t=t if not ofs else t*.78+.08
            rows.append((s*(x+length*t),y+h*t,z-.09*t+ofs,r*w*factor,r*.058*factor))
        sweep(rows,paint,INK if not ofs and not round_tip else None,cuts=3,sides=14)


def foot(s, front, x,y,z,w,fur,sole, paw=True,back=0):
    joint(("Fore" if front else "Hind")+("L" if s<0 else "R"),(s*x,y,z))
    # Broad haunch / compact shoulder, raised hock and a narrow pastern.
    bend=-.52*w if front else .83*w
    sweep([(s*x,y+.081,z,w*.56,w*.79),(s*x,y-.02,z,w*1.06,w*(1.24 if front else 1.43)),
           (s*(x+.013),y*.64,z-bend*.46,w*.73,w*.86),
           (s*x,y*.42,z+bend,w*.46,w*.57),
           (s*x,y*.28,z+bend*.75,w*.50,w*.53),
           (s*x,.074,z+back,w*.55,w*.62)],fur,sole,cuts=3,sides=12)
    oval((s*x,w*.47,z+.04+back),(w*.79,w*.53,w*1.12),sole,finish="Coat" if paw else "Horn",n=12)
    if paw:
        for d in [-1,0,1]:
            oval((s*x+d*w*.39,.048,z+back+w*1.27+(.017 if d==0 else 0)),
                 (w*.26,.041,w*.33),sole,n=8)
    joint()


def antler(s,x,y,z,h,shade):
    sweep([(s*x,y,z,.056),(s*(x+.12),y+.31*h,z-.04,.052),
           (s*(x+.24),y+.56*h,z-.13,.036),(s*(x+.21),y+h,z-.18,.002)],shade,GOLD,surface="Horn")
    for j in range(3):
        quill((s*(x+.09+j*.057),y+h*(.23+j*.19),z-.04-j*.04),
              (s*(x+.34+.075*j),y+h*(.41+.22*j),z+.03-j*.05),.038,shade,MILK,(0,.071,0))


def tail(s,root,tip,width,fur,accent):
    x,y,z=root
    a,b,c=tip
    sweep([(x,y,z,.076),(a*.27,y-.05,z-.29,width*.77),
           (a*.72,y*.63+b*.37,c+.22,width,width*1.12),
           (a*.94,b-.154,c+.061,width*.57),(*tip,.006)],fur,accent,belly=accent,sides=18,cuts=5)


def mammal_leg(s,front,h,z,x,fur,dark,bulk,hoof,low=False):
    joint(("Fore" if front else "Hind")+("L" if s<0 else "R"),(s*x,h,z))
    # Shoulder to wrist, or hip to stifle to raised hock. Keep the
    # underlying hinge at the shoulder / hip even on crouched animals.
    up = .92 if front else 1.08
    a = bulk*up
    def row(y,d,rx,rz,offset=0):
        return (s*(x+offset*a),y*h,z+d*a,rx*a,rz*a)
    if front:
        sections = [row(1.23,-.22,.33,.43,-.32),row(1.02,.04,.83,1.09),
                    row(.79,.06,.78,.93,.04),row(.59,-.33,.54,.63),
                    row(.35,.01,.356,.416),row(.207,.09,.341,.414),row(.115,.19,.35,.34)]
    else:
        sections = [row(1.26,-.04,.32,.47,-.32),row(1.03,0,.85,1.15),
                    row(.82,.21,.92,1.08,.03),row(.63,.58,.64,.67),
                    row(.43,-.26,.44,.52),row(.34,-.63,.39,.36),
                    row(.21,-.32,.278,.32),row(.11,.033,.32,.35)]
    # Bury the pastern inside the paw at every height. A fixed fraction
    # of shoulder height leaves a gap on long-legged animals.
    toe_z = z+(.047 if front else .021)
    sections[-1]=(s*x,bulk*.385,toe_z-.012,a*.392,a*.426)
    sweep(sections,fur,dark,sides=14,cuts=3)
    w=bulk*(.76 if hoof else 1.)
    t=toe_z
    if hoof:
        for j in (-1,1):
            oval((s*x+j*w*.257,w*.40,t+.009),(w*.258,w*.423,w*.68),dark,finish="Horn")
    else:
        pad=w*.98 if low and not front else w*.74
        oval((s*x,w*.352,t),(w*.625,w*.369,pad),dark,n=12)
        for j in (-1,0,1):
            toe=t+pad*(.77 if j else .91)
            oval((s*x+j*w*.322,w*.24,toe),(w*.215,w*.249,w*.343),dark,n=9)
            if not low and bulk>.16:
                quill((s*x+j*w*.322,w*.29,toe+.16*w),
                      (s*x+j*w*.328,.009,toe+w*.614),.015,"6b5447","b09e80",(0,.012,0))
    joint()


def mammal(k,fur,belly,dark,*,leg=None,ear=None,brush=None):
    hare=k==10
    hedgehog=k==14
    cat=k in (16,33,41)
    fox=k in (11,46)
    hog=k in (23,37)
    bear=k in (30,40)
    slim=k in (17,32)
    sheep=k==28
    pointed=cat or fox
    # Withers height, half breadth, depth, half length, head radius, neck
    # rise and limb mass are independent; the world still sets each scale.
    if hare:         h,w,radius,ln,r,rise,bulk=.424,.226,.228,.438,.195,.187,.107
    elif hedgehog:   h,w,radius,ln,r,rise,bulk=.335,.307,.263,.466,.185,.054,.101
    elif slim:       h,w,radius,ln,r,rise,bulk=.377,.176,.168,.742,.158,.124,.096
    elif hog:        h,w,radius,ln,r,rise,bulk=.644,.329,.364,.786,.249,.021,.145
    elif bear:       h,w,radius,ln,r,rise,bulk=.752,.387,.392,.839,.263,.169,.204
    elif sheep:      h,w,radius,ln,r,rise,bulk=.796,.262,.282,.651,.197,.351,.122
    elif fox:        h,w,radius,ln,r,rise,bulk=.689,.184,.207,.662,.185,.215,.102
    else:            h,w,radius,ln,r,rise,bulk=.664,.231,.246,.678,.214,.228,.124
    face_y=h+rise
    nose=ln*(.94 if sheep or hare else 1.105)
    # Markings are baked into Paint and remain legible on low LODs.
    def shape(color,u,v,p):
        if k in (14,16,33,32,37):
            color = dapple(color,u,v,p)
        mantle = smooth(max(0, v.y-.18)) * (.41+.13*sin(12*u))
        if cat:
            stripe = smooth(max(0.,cos(33*p.z+1.65*sin(v.y*5))*.97))
            mantle += .47*stripe*smooth(min(1.,max(0.,v.y+.43)))
        if fox or bear or slim:
            # Strong separation between the saddle and the pale belly.
            line = v.y + .26 - .063*sin(18*u)
            bib = smooth(min(1.,max(0.,.42-line*5.)))
            color=color.lerp(rgb(belly),.68*bib)
        if fox and .2<u<.75:
            dash = smooth(max(0.,cos(31*u+v.y*1.7))) * smooth(max(0.,1-abs(v.y-.34)*4))
            color=color.lerp(rgb(belly),.57*dash)
        return color.lerp(rgb(dark), min(.82,mantle))
    def mask(color,u,v,p):
        color = color.lerp(rgb(belly), .90*smooth(min(1.,max(0.,(-.035-v.y)*4.7))))
        if v.y>.45: color = color.lerp(rgb(dark), .32*smooth((v.y-.45)*1.7))
        if pointed:
            bridge = smooth(max(0.,1-abs(v.x)*6))
            color=color.lerp(rgb(belly),.7*bridge*smooth(max(0.,v.y)))
        if u>.60: color = color.lerp(rgb(dark), .46*smooth((u-.60)*2.5))
        return color

    # Tucked waist and deep rib cage. Withers flow up behind the nape.
    tuck=.92 if bear or hog or hedgehog else .74
    sweep([(0,h,-ln,.047,.055),(0,h+.043,-ln*.79,w*.94,radius),
           (0,h+.063,-ln*.49,w*.92,radius*.94),(0,h+.049,-ln*.13,w*tuck,radius*tuck),
           (0,h+.015,.28*ln,w,radius*1.077),(0,h+.023,ln*.544,w*.97,radius*1.14),
           (0,h+.055,ln*.775,w*.79,radius*.94),
           (0,h+.038,ln*.87,w*.38,radius*.57),(0,h,ln*.93,.042,.066)],fur,
          belly=belly,pattern=shape,sides=24,cuts=4,nap=-.102 if bear else -.064)
    sweep([(0,h+.025,ln*.435,w*.83,radius*.95),
           (0,h+rise*.43,ln*.736,w*.794,radius*.86),
           (0,face_y-.012,nose-.091,r*.862,r*.862),
           (0,face_y,nose+.03,r*.42,r*.42)],fur,belly=belly,sides=19,cuts=4,nap=-.052)
    for s in SIDES:
        for front in (True,False):
            if leg:
                leg(s,front)
                continue
            mammal_leg(s,front,h,ln*(.538 if front else -.672),w*.66,fur,dark,
                       bulk*(1.43 if hare and not front else 1.),sheep or hog,hare or hedgehog or slim)

    joint("Head",(0,face_y,nose))
    # One continuous silhouette through muzzle and forehead, with species-
    # specific muzzle projection and underjaw, rather than separate globes.
    length=1.79 if fox or hog or sheep else 1.64 if bear or hedgehog else 1.36
    width=.301 if fox or hedgehog else .49 if hog or bear else .37
    drop=.649 if sheep or hog else .316 if bear or fox else .277
    def skull(x,y,z,w,d):
        return (x*r,face_y+y*r,nose+z*r,w*r,d*r)
    sweep([skull(0,.02,-.92,.09,.15),skull(0,0,-.59,.797,.783),
           skull(0,0,-.081,1,.94),skull(0,-.035,.291,.92,.79),
           skull(0,-.088,.56,.733,.637),skull(0,-.173,.81,.562,.482),
           skull(0,-drop*.844,length*.766,width*1.15,.355),
           skull(0,-drop,length*.963,width,.266),skull(0,-drop,length,.192,.176)],
          fur,belly=belly,sides=24,cuts=4,pattern=mask)
    sweep([skull(0,-.504,.012,.616,.261),skull(0,-.538,.62,.5,.234),
           skull(0,-drop-.237,length*.866,width*.92,.12),
           skull(0,-drop-.174,length*.969,width*.83,.069)],belly,belly,sides=12,cuts=3)
    for s in SIDES:
        ear_h=.458 if hare else .122 if slim or hedgehog else .163 if bear else .243 if pointed else .201
        if ear:
            ear(s)
            joint("Head")
        elif not sheep:
            plume(s,(r*.469,face_y+r*.477,nose-.036),.11 if pointed or hog else .084,
                  ear_h,.098 if bear else .084, fur,
                  inside="a06556",round_tip=hare or bear or slim or hedgehog)
        eye(s,r*.679,face_y+r*.046,nose+r*.587,r*(.259 if hare or pointed else .202),
            "5ddfe5" if k in (33,46) else "f5ac44")
        # Lids tuck into the temple. Use the surrounding pelt instead of
        # painting high-contrast eyebrows across the forehead.
        sweep([skull(s*.418,.078,.771,.024,.025),skull(s*.641,.162,.595,.103,.091),
               skull(s*.834,.193,.297,.084,.058),skull(s*.942,.208,.116,.003,.007)],
              fur,dark,sides=9,cuts=3,axis=1)
        if pointed:
            for i in range(3):
                sweep([skull(s*.686,-.127-i*.095,.154,.161,.18),
                       skull(s*.922,-.197-i*.113,-.089,.127,.151),
                       skull(s*(1.23-.071*i),-.218-i*.212,-.523+.15*sin(3*i),.004,.005)],
                      fur,belly if i>1 else fur,sides=8,cuts=3,axis=1)
        if pointed or bear or hare:
            # Eye corner, cheek markings and inset ear plume.
            sweep([skull(s*.452,.134,.756,.016,.019),skull(s*.683,.244,.602,.038,.044),
                   skull(s*.931,.251,.304,.008,.009)], dark,fur,sides=8,cuts=3,axis=1)
            for i in range(2):
                mark=skull(s*(.497+i*.11),.389+.079*i,.655-.088*i,.056,.087)
                oval(mark[:3], (mark[3],mark[4],mark[3]*.86),belly,n=8)
        if k==33:
            quill((s*.205,face_y+.372,nose-.112),(s*.257,face_y+.546,nose-.154),.024,dark,INK)
        if sheep:
            horn=[(s*.166,face_y+.09,nose,.106),(s*.28,face_y+.267,nose-.15,.126),
                  (s*.42,face_y+.111,nose-.212,.115),(s*.435,face_y-.08,nose-.084,.077),
                  (s*.398,face_y+.065,nose+.022,.008)]
            sweep(horn,"593747",GOLD,surface="Horn",sides=14)
        if hog:
            a=nose+r*length*.684
            sweep([(s*.076,face_y-.203,a,.038),(s*.171,face_y-.177,a+.084,.049),
                   (s*.235,face_y-.01+(k==37)*.128,a+.137,.001)],"b8936b",SNOW,surface="Horn")
        if k==46: antler(s,.112,face_y+.079,nose-.044,.51,"967550")
    if k==41:
        sweep([(0,face_y,nose+.171,.105),(0,face_y-.061,nose+.324,.084),
               (0,face_y-.198,nose+.36,.006)],GOLD,INK,surface="Horn")
    else:
        end=nose+r*length
        low=face_y-r*drop
        if hog:
            oval((0,low,end),(r*.50,r*.345,r*.161),"9c6a61",n=16)
            for s in SIDES: oval((s*r*.201,low,end+r*.147),(.022,.029,.01),INK,n=9)
        else:
            oval((0,low+r*.054,end),(.259*r,.162*r,.142*r),"32252a" if not hare else "975c50",finish="Eye")
            for s in SIDES:
                oval((s*r*.102,low+.004,end+r*.112),(.066*r,.04*r,.042*r),"170f18",finish="Eye",n=9)
                if cat or fox or slim or hare:
                    # The narrow fox muzzle tapers before the whisker roots.
                    # Start them beneath its surface, keeping the tips intact.
                    root = r*width - (.011 if k==11 else 0.)
                    for j in range(3):
                        sweep([(s*root,low-.018,end-.034,.0024),
                               (s*r*.866,low-.031+j*.017,end-.042,.0012),
                               (s*r*1.41,low-.064+j*.041,end-.095,.0004)],
                              MILK,SNOW,axis=1,sides=5,cuts=2)
    if k in (33,37,40,41,46): gem((0,face_y+r*.565,nose+r*.559),.057,"41fbf4")
    if k==10:
        for j in range(3): quill((.032,face_y+.128,nose+.057),(.005+.085*j,face_y+.302-.036*j,nose+.111),.041,"53a065","c3ec67")
    joint()
    if k==14:
        for i in range(5):
            for j in range(-3,4):
                t=j*.42
                at=(sin(t)*w*.88,h+cos(t)*radius*.86,-.27+.12*i)
                quill(at,(sin(t)*w*1.33,h+cos(t)*.506,at[2]-.19),.117,dark,MILK,axis=2)
    if k in (23,37,40):
        for i in range(6):
            for s in SIDES:
                z=-.48+.175*i
                quill((s*.08,h+radius*.7,z),(s*(.28 if k==40 else .18),
                      h+radius+(.31 if k in (37,40) else .13)+.056*sin(i*2),z-.14),
                      .105 if k==40 else .065,fur,belly if bear else GOLD if k==37 else dark)
    if k==41: wings((0,.79,.21),dark,belly,GOLD,1.3)
    joint("Tail",(0,h,-ln*.76))
    if brush:
        brush()
    elif fox:
        count=4 if k==46 else 0
        for i in range(-count,count+1):
            a=i*.39
            if count:
                tail(1,(0,h,-ln*.78),(1.19*sin(a),h+.83*cos(a)+.25,-1.53+.076*abs(i)),
                     .142,fur,belly if i%2==0 else "a082ff")
            else:
                sweep([(0,h,-ln*.78,.075),(.069,h-.15,-.829,.124),
                       (.164,h-.29,-1.02,.187),(.325,h-.25,-1.284,.165),
                       (.50,h-.169,-1.418,.117),(.573,h-.048,-1.509,.007)],
                      fur,belly,sides=18,cuts=5,nap=.09)
    elif k in (16,17,32,33,41):
        tail(1,(0,h,-ln*.75),(.45,h+.656 if cat else h+.166,-ln-.59),.116,dark,belly)
    else:
        oval((0,h,-ln),(.113,.138,.12),belly if hare else dark)
    joint()

def vane(start,end,width,root,tip,bow):
    a,b=Vector(start),Vector(end)
    curve=Vector(bow)
    rows=[]
    for t,w in [(0,.34),(.29,.94),(.59,1),(.87,.55),(1,.015)]:
        pt=a.lerp(b,t)+curve*(4*t*(1-t))
        rows.append((*pt,width*w,width*w*.226))
    sweep(rows,root,tip,surface="Coat",axis=2,sides=10,cuts=3,band=2)


def wings(shoulder,primary,secondary,tip,span=1.0,membrane=False):
    _,h,z=shoulder
    for s in SIDES:
        joint("WingL" if s<0 else "WingR",(s*.118,h,z))
        start=(s*.107,h,z)
        sweep([(*start,.102),(s*.52*span,h+.21,z,.11),(s*span*.98,h+.35,z-.19,.04)],
              primary,secondary,axis=1)
        for j in range(11):
            f=j/10
            angle=f*1.27
            end=(s*span*(1.31*cos(angle)+.01),h+.29+.23*cos(angle*2),z-.23-span*sin(angle))
            base=(s*span*(.76-.61*f),h+.15*(1-f),z-.04)
            if membrane:
                quill(base,end,.17*span,primary,tip if j%3==0 else secondary,(0,.052,-.06),.53,2)
                quill(base,end,.036,tip,INK,(0,.149,-.06),1,2)
            else:
                vane(base,end,.124*span,primary,tip if j%3==0 else secondary,(0,.084,-.06))
                vane((s*.159,h,z),(end[0]*.78,end[1]+.032,end[2]*.62),
                     .104*span,secondary,primary,(0,.16,0))
    joint()


def bird(k,fur,belly,dark):
    owl=k==22
    bat=k==31
    phoenix=k==44
    y=1.12 if bat or phoenix else .89
    w=.286 if owl else .197
    # Keel, mantle and narrow tail root use a common centreline.
    sweep([(0,y+.051,-.545,.042,.058),(0,y+.023,-.253,w*.846,w*.94),
           (0,y,.025,w,w*1.18),(0,y-.018,.21,w*.89,w*1.11),
           (0,y+.025,.342,w*.515,w*.636),(0,y+.065,.414,.024,.038)],
          fur,belly=belly,sides=22,cuts=4,nap=-.085)
    for s in SIDES:
        for j in range(3):
            ankle=(s*(.104+j*.028),y-w*.969,-.116)
            toe=(s*(.083+j*.044),y-w*1.32,.037)
            sweep([(*ankle,.029),(toe[0],toe[1],-.018,.023),(*toe,.016)],"ab7842",GOLD,cuts=2,sides=7)
            quill(toe,(toe[0],toe[1]-.044,.086),.018,dark,INK,(0,.016,.023))
    neck=y+(.616 if phoenix else .253 if owl else .146)
    sweep([(0,y-.008,.183,.165),(0,y+.081,.257,.161),
           (0,neck-.099,.386,.116),(0,neck,.476,.118)],fur,belly=belly,sides=16,cuts=4)
    if not bat:
        for i in range(8):
            a=i*pi*.25
            vane((sin(a)*.079,neck-.025,.414+cos(a)*.041),
                 (sin(a)*.205,neck-.364 if phoenix else y-.092,.273+cos(a)*.164),
                 .069,fur,belly,(0,.021,.028))
    joint("Head",(0,neck,.458))
    r=.261 if owl else .166
    sweep([(0,neck-.018,.226,.048,.034),(0,neck+.018,.39,r*.9,r*.92),
           (0,neck,.483,r,r),(0,neck-.011,.48+r*.648,r*.677,r*.723),
           (0,neck-.053,.49+r*.868,r*.34,r*.226)],fur,belly=belly,sides=22,cuts=4)
    for s in SIDES:
        if owl: oval((s*.109,neck,.613),(.134,.154,.053),belly)
        eye(s,r*.558,neck+.017,.48+r*.697,.096 if owl else .045, "cb8f3f" if not bat else "bd5358")
        if bat:
            plume(s,(r*.53,neck+.067,.385),.185,.308,.104,fur,"9d6862")
        else:
            vane((s*.017,neck+.036,.475+r*.78),(s*r*1.03,neck+.135,.242),
                 .058,belly,fur,(s*.032,.03,.003))
    if phoenix:
        gem((0,neck+.077,.586),.051,"ffd994")
        for i in range(-3,4):
            vane((0,neck+.079,.407),(i*.089,neck+.438-.066*abs(i),-.026-.071*sin(i)),
                 .057,fur,GOLD,(0,.121,.063))
    sweep([(0,neck-.022,.534,.079,.058),(0,neck-.028,.66,.069,.062),
           (0,neck-.063,.747,.037,.046),(0,neck-.128,.758,.008,.006)],
          "d39849" if not bat else dark,INK,surface="Horn",sides=14)
    sweep([(0,neck-.066,.552,.061,.029),(0,neck-.081,.697,.026,.011),
           (0,neck-.094,.73,.002,.003)],dark,"9a643a",surface="Horn")
    joint()
    wings((0,y+.071,.10),fur,dark,belly,1.42 if phoenix else .987,bat)
    joint("Tail",(0,y,-.21))
    for i in range(-3,4):
        z=-1.86 if phoenix else -.712
        a=(i*(.205 if phoenix else .077),y-.117+(.54 if phoenix else .073)*cos(i*1.7),z+.087*abs(i))
        vane((0,y,-.234),a,.134,fur,belly,(0,-.295 if phoenix else .09,0))
        if phoenix:
            end=(a[0]*1.21,a[1]+.269,a[2]-.25)
            vane((a[0]*.84,a[1]-.166,a[2]+.18),end,.088,dark,GOLD,(0,.044,-.046))
            vane((a[0]*.91,a[1]-.087,a[2]+.074),(end[0]*.97,end[1]-.046,end[2]+.032),
                 .043,GOLD,belly,(0,.051,-.004))
    joint()


def arthropod(k,fur,belly,dark):
    flying=k in (13,21,36)
    crab=k in (19,38)
    scorpion=k in (24,39)
    spider=k==35
    y=.944 if flying else .326
    w=.401 if crab else .232
    def bands(c,t,v,p):
        return c.lerp(rgb(dark),.91) if cos(t*24)>.15 and not crab else c
    oval((0,y,-.136),(w,.247,.361),fur,belly,n=22,pattern=bands)
    oval((0,y,.134),(w*.81,.218,.216),dark,belly,n=16)
    for s in SIDES:
        eye(s,w*.53,y+.064,.271,.087,belly if not flying else "85daf1")
        if not crab:
            quill((s*.066,y+.145,.176),(s*.202,y+.444,.286),.029,dark,belly,(0,.05,0))
            oval((s*.202,y+.444,.286),(.036,.045,.035),belly,n=8)
        if spider:
            eye(s,.066,y+.181,.293,.035,"f33894")
            quill((s*.077,y-.046,.247),(s*.074,y-.207,.34),.069,belly,INK,(s*.023,0,.047))
        for j in range(4 if spider or scorpion else 3):
            f=j/3
            z=.174-f*.419
            x=w*(.82 if j else .62)
            joint(("Fore" if j%2 else "Hind")+("L" if s<0 else "R"),(s*x,y,z))
            sweep([(s*x,y,z,.041),(s*(x+.154),y+.094,z+.092-f*.19,.061),
                   (s*(x+.278),y+.139,z+.182-f*.344,.041),
                   (s*(x+.379),y-.22 if flying else .105,z+.214-f*.384,.021),
                   (s*(x+.422),y-.264 if flying else .012,z+.23-f*.42,.005)],
                  dark,fur,surface="Horn",sides=8,cuts=2)
            joint()
        if crab or scorpion:
            a=s*(.61 if crab else .415)
            sweep([(s*.18,y,.188,.104),(a,y-.078,.29,.084),(a,y+.068,.469,.112)],dark,fur)
            oval((a,y+.088,.521),(.168,.138,.204),fur,belly)
            for d in SIDES:
                quill((a,y+.083,.591),(a+s*d*.103,y+.111+d*.066,.91),
                      .099,fur,MILK,(0,d*.032,0))
        if flying:
            joint("WingL" if s<0 else "WingR",(s*.117,y+.157,0))
            for j in range(2):
                end=(s*(.99 if k==21 else .76)*(1-j*.18),y+(.646 if k==21 else .402)-.374*j,-.02-j*.565)
                base=(s*.108,y+.119,-.042)
                mid=Vector(base).lerp(Vector(end),.58)
                sweep([(*base,.044,.033),(*mid,.23,.036),(*end,.029,.016)],"68d7d1" if k!=21 else dark,belly,
                      surface="Horn",axis=2,cuts=5,sides=14)
                quill((base[0],base[1]+.03,base[2]),(end[0],end[1]+.04,end[2]),.013,GOLD,SNOW)
                if k==21: oval((mid.x,mid.y+.068,mid.z),(.104,.068,.103),fur)
            joint()
        if k in (12,38,39,35):
            for j in range(3):
                quill((s*.065,y+.152,.031-j*.127),(s*(.165+j*.046),y+.41+.069*j,-.057-j*.16),
                      .078,fur,belly)
    if scorpion:
        joint("Tail",(0,y,-.36))
        sweep([(0,y,-.28,.115),(0,y+.09,-.524,.119),(0,y+.36,-.565,.089),
               (0,y+.59,-.381,.084),(0,y+.55,-.145,.105),(0,y+.396,-.065,.002)],
              dark,belly,surface="Horn",pattern=bands,cuts=5)
        joint()
    if k==12:
        sweep([(0,y,.27,.071),(0,y+.23,.366,.049),(0,y+.443,.404,.004)],dark,GOLD)
    if k==36:
        for j in range(-2,3):
            quill((j*.04,y+.18,.182),(j*.115,y+.54-.048*abs(j),.07),.074,fur,GOLD)
    if k>=36: gem((0,y+.121,.335),.081,belly)


def marsh(k,fur,belly,dark):
    frog=k==18
    snail=k==27
    turtle=k in (20,43)
    y=.346
    oval((0,y,0),(.318,.233,.541),belly,dark,n=16)
    if not snail:
        for s in SIDES:
            for front in [False,True]:
                foot(s,front,.26,y,.316 if front else -.322,.137 if turtle else .102,fur,dark)
    if turtle or snail:
        if snail:
            oval((0,.56,-.088),(.367,.441,.443),dark,fur,n=20)
            for s in SIDES:
                spiral=[]
                for j in range(36):
                    a=j*.355
                    r=.013+.011*j
                    spiral.append((s*(.35-.176*(r/.4)**2),.575+r*sin(a),-.09+r*cos(a),.019+.00095*j))
                sweep(spiral,GOLD,belly,surface="Runes",cuts=2,sides=8)
        else:
            oval((0,.511,-.04),(.471,.331,.559),dark,n=20)
            for i in range(10):
                a=i*.2*pi
                oval((.349*sin(a),.55,.413*cos(a)-.04),(.156,.183,.159),fur,GOLD,finish="Horn")
            for i in range(6):
                a=i*pi/3
                oval((.201*sin(a),.733,.214*cos(a)-.042),(.167,.137,.168),fur,dark,finish="Horn")
            oval((0,.842,-.04),(.153,.11,.168),belly)
    if k in (25,26):
        for i in range(7):
            for s in SIDES:
                z=-.47+.136*i
                quill((s*.068,y+.104,z),(s*.216,y+.42-.022*abs(i-3),z-.203),.112,fur,belly)
        joint("Tail",(0,y,-.39))
        sweep([(0,y,-.355,.225),(0,.18,-.709,.121),(.263,.137,-.99,.064),(.533,.236,-1.09,.006)],fur,belly,pattern=dapple)
        joint()
    if k==43:
        for s in SIDES:
            for i in range(4):
                quill((s*.168,.64,-.411+.172*i),(s*(.572-.074*i),1.37-.12*i,-.68+.21*i),
                      .141,dark,"80f8ec")
        sweep([(-.062,.463,-.434,.129),(-.294,.82,-.689,.118),(-.146,1.367,-.486,.11),(.184,1.61,-.368,.09),
               (.365,1.54,-.205,.08),(.416,1.47,.015,.084)],fur,dark,pattern=dapple,sides=14,cuts=5)
        oval((.416,1.46,.06),(.141,.12,.233),fur,belly)
        for s in SIDES: oval((.416+s*.111,1.501,.155),(.035,.041,.047),GOLD)
    head_y=.602 if not frog else .5
    joint("Head",(0,head_y,.394))
    sweep([(0,y,.292,.127),(0,head_y,.446,.167),(0,head_y,.535,.091)],fur,belly)
    oval((0,head_y,.548),(.302 if frog else .213,.17,.263),fur,belly,n=17)
    for s in SIDES:
        if snail:
            sweep([(s*.07,.632,.537,.041),(s*.126,.78,.643,.028),(s*.143,.916,.685,.048)],fur,belly)
        eye(s,.147 if not frog else .204,.938 if snail else head_y+(.121 if frog else .039),.706,.077 if frog else .052)
        if frog:
            oval((s*.22,.44,.72),(.052,.036,.022),"fb9986",n=9)
            for i in range(3):
                quill((0,.563,-.095),(s*.437,.75-i*.06,-.033-i*.182),.146,fur,"b6ee84",axis=2)
        if k==43: antler(s,.113,.701,.489,.412,belly)
    if k==43: gem((0,.73,.72),.068,"30eeff")
    joint()

def grove(k,fur,belly,dark):
    elder=k==42
    joint()
    sweep([(0,.114,0,.292),(0,.38,0,.31),(0,.67,0,.225),(0,.879,0,.078)],belly,fur,sides=18)
    for s in SIDES:
        foot(s,True,.16,.33,0,.152,dark,fur,False)
        if elder:
            joint("ArmL" if s<0 else "ArmR",(s*.229,.71,0))
            sweep([(s*.214,.719,0,.159),(s*.548,.63,.017,.148),
                   (s*.691,.345,.263,.166),(s*.711,.258,.435,.121)],dark,belly)
            for i in range(4):
                quill((s*.667,.325,.313),(s*(.566+i*.11),.076,.603),.061,dark,belly)
                quill((s*.355,.646,.02),(s*(.62+i*.117),1.01-.094*i,-.115),.137,dark,fur)
            joint()
        else:
            quill((s*.21,.363,0),(s*.416,.57,.18),.095,fur,MILK)
    joint("Head",(0,.68,0))
    if elder:
        oval((0,.877,0),(.37,.364,.32),dark,fur,n=18)
        for s in SIDES:
            antler(s,.215,1.048,0,.71,dark)
            for j in range(3):
                for i in range(4):
                    quill((s*.14,1.14-j*.182,0),(s*(.366+.124*i),1.422-j*.237-i*.057,-.345+i*.147),
                          .139,fur,"b9ec56" if i%2 else GOLD,(0,.15,0))
                quill((s*(.04+.086*j),.821,.229),(s*.084,.29+.092*j,.398),.082,dark,belly)
        gem((0,1.106,.248),.118,"53ffc4")
    else:
        sweep([(0,.66,0,.039),(0,.73,0,.443),(0,.82,0,.54),(0,1.101,0,.289),
               (0,1.15,0,.011)],fur,belly=belly,sides=26,cuts=5)
        for i in range(9):
            oval((.378*sin(i*.698),.987,.377*cos(i*.698)),(.076,.052,.076),MILK)
    for s in SIDES: eye(s,.159 if elder else .121,.931 if elder else .519,.258 if elder else .229,.066,"9bffc8")
    joint()


def sky(k,fur,belly,dark):
    ray=k==34
    eastern=k==45
    h=1.14 if eastern else .867
    if ray:
        oval((0,h,0),(.358,.175,.576),fur,belly,n=18,pattern=dapple)
        for s in SIDES:
            joint("WingL" if s<0 else "WingR",(s*.14,h,0))
            sweep([(s*.084,h,0,.471,.145),(s*.444,h,.01,.367,.086),
                   (s*.866,h+.24,.01,.221,.053),(s*1.207,h+.372,-.168,.003,.004)],
                  fur,belly,sides=18,cuts=5,axis=2,pattern=dapple)
            joint()
            eye(s,.167,h+.049,.429,.055,"48fbe9")
            quill((s*.209,h,.377),(s*.281,h+.073,.732),.063,fur,belly)
        joint("Tail",(0,h,-.442))
        sweep([(0,h,-.304,.131),(0,h-.185,-.886,.059),(.107,h+.035,-1.291,.018),(.21,h+.166,-1.49,.001)],fur,belly)
        return
    if eastern:
        spine=[(.26,1.56,-1.41,.016),(.476,1.164,-1.12,.112),(.154,.692,-.878,.147),
               (-.558,.551,-.523,.172),(-.562,.752,-.133,.214),(-.207,1.27,.042,.221),
               (0,1.351,.409,.143)]
        sweep(spine,fur,belly=belly,sides=24,cuts=7,band=4)
        for j in range(14):
            a,b,c,r=section(spine,(j+1)/16)
            quill((a,b+r*.54,c),(a,b+r+.217,c-.144),.082,dark,GOLD)
        for s in SIDES:
            sweep([(s*.131,1.185,.091,.086),(s*.463,.936,.115,.072),
                   (s*.515,.952,.336,.042)],fur,GOLD)
            for j in [-1,0,1]:
                quill((s*.515,.94,.327),(s*(.515+j*.072),.908,.547),.032,GOLD,SNOW)
    else:
        sweep([(0,.697,-.791,.123),(0,.651,-.344,.381),(0,.777,.209,.396),
               (0,1.21,.404,.215),(0,1.353,.587,.202)],fur,belly=belly,sides=18,cuts=4)
        for s in SIDES:
            for front in (False,True):
                foot(s,front,.27,.694,.312 if front else -.408,.157,fur,dark)
        joint("Tail",(0,.697,-.707))
        sweep([(0,.695,-.594,.186),(.251,.267,-1.196,.103),(.54,.38,-1.528,.035),
               (.537,.774,-1.467,.002)],dark,GOLD)
        joint()
        wings((0,.967,.016),dark,fur,belly,1.371,True)
    joint("Head",(0,1.323,.448))
    oval((0,1.366,.569),(.286,.253,.357),fur,belly,n=20)
    # Layered brow, muzzle and lower jaw under the swept-back mane.
    sweep([(0,1.36,.656,.257,.17),(0,1.305,.898,.193,.107),
           (0,1.313,1.06,.178,.098),(0,1.288,1.158,.125,.062),
           (0,1.272,1.194,.058,.031)],fur,belly=belly,sides=18,cuts=4)
    sweep([(0,1.197,.642,.177,.091),(0,1.186,.956,.134,.043),
           (0,1.211,1.127,.106,.034),(0,1.226,1.155,.035,.016)],belly,fur,sides=14)
    for s in SIDES:
        oval((s*.098,1.35,1.112),(.039,.014,.054),dark,finish="Horn")
        sweep([(s*.076,1.454,.876,.014),(s*.166,1.478,.789,.052),
               (s*.299,1.57,.63,.047),(s*.372,1.644,.529,.002)],fur,GOLD,sides=10)
        for i in range(3):
            quill((s*(.018+i*.039),1.172,.984),(s*(.033+i*.04),1.012+i*.027,.854-i*.03),
                  .039,belly,GOLD,(s*.026,0,0))
    gem((0,1.522,.833),.068,GOLD)
    for s in SIDES:
        eye(s,.192,1.416,.782,.064,"ffd953")
        if eastern:
            antler(s,.163,1.489,.466,.491,GOLD)
            sweep([(s*.137,1.28,.985,.022),(s*.375,1.235,1.035,.012),
                   (s*.68,1.392,.876,.011),(s*.768,1.445,.376,.002)],GOLD,SNOW,sides=7,cuts=5)
        else:
            quill((s*.101,1.452,.583),(s*.434,1.953,.157),.11,dark,GOLD)
        for j in range(5):
            quill((s*.124,1.517-j*.072,.54),(s*(.384+.062*sin(j)),1.69-j*.132,.05),
                  .081,dark,belly if j%2 else GOLD)
            quill((s*.161,1.252,.75+.055*j),(s*.166,1.147,.805+.052*j),.024,MILK,SNOW)
    joint()


# Asset names are permanent. IDs 0 to 9 refer to earlier models and save games.
SPECIES = [
    ("bud_hare", "b3926a eae0cd 564237"),
    ("amber_fox", "bc6030 e8d6b5 362c2d"),
    ("leaf_beetle", "387c65 99fb79 183357"),
    ("honeybee", "ffb426 b4f1ff 563041"),
    ("pine_hedgehog", "ac7347 e2c6a6 553f31"),
    ("parasol", "ef5545 fff0cb c75930"),
    ("tabby", "b07e52 f5e3b7 452b26"),
    ("river_otter", "754239 f5ce9b 45282b"),
    ("lotus_frog", "3faf72 dbf998 385545"),
    ("azure_crab", "2684ac 8eeded 294468"),
    ("pond_turtle", "379985 ddc549 184349"),
    ("star_moth", "ac64eb 86e0ff 413779"),
    ("moon_owl", "826046 fff5de 34273e"),
    ("reed_boar", "714d39 b19478 322828"),
    ("red_scorpion", "bf4130 ff9939 512336"),
    ("thorn_lizard", "af5537 ffd965 653636"),
    ("sand_pangolin", "74584f daaa6e 4a3526"),
    ("cinder_snail", "ff843d ffdf6a 772637"),
    ("ember_ram", "a35835 dcb686 4a2c2d"),
    ("sun_hawk", "cf542c f9d992 4b2d41"),
    ("snow_bear", "dae8fe ffffea 486589"),
    ("cave_bat", "524075 c487cb 292544"),
    ("ermine", "edf5ff b4dff8 374668"),
    ("star_lynx", "8d84ae f2efd7 433774"),
    ("cloud_ray", "4891cc abf6f6 304782"),
    ("quartz_spider", "593975 77e5ff 301a56"),
    ("crown_queen", "ff8248 82ffff 4e283e"),
    ("moss_tusk", "477664 ffe1ad 1e4632"),
    ("coral_lord", "e15652 ffd39a 802f5b"),
    ("obsidian_warden", "4b3657 ff875a 25213e"),
    ("glacier_bear", "537c9e b2d8ec 29374c"),
    ("thunder_griffin", "475ba3 fff3dc 242945"),
    ("elder", "517a2f e0ae66 56352b"),
    ("black_tortoise", "208586 caec9d 19304e"),
    ("vermillion", "bb4632 e8ad50 64263c"),
    ("azure_dragon", "2e827a 94cebe 284968"),
    ("nine_tails", "d9d4ff ffffff 714baf"),
    ("caldera", "853433 ff9933 302336"),
]


def build(k):
    name, palette = SPECIES[k-10]
    if name == "amber_fox":
        if (DEST / "amber_fox.glb").is_file():
            print("FAUNA_SKIP 11 amber_fox - rebuild with tests/blender/estate_amber_fox.py", flush=True)
        else:
            from estate_amber_fox import build as build_fox
            build_fox()
        return
    if name == "parasol":
        if (DEST / "parasol.glb").is_file():
            print("FAUNA_SKIP 15 parasol - rebuild with tests/blender/estate_parasol.py", flush=True)
        else:
            from estate_parasol import build as build_parasol
            build_parasol()
        return
    if name == "pond_turtle":
        if (DEST / "pond_turtle.glb").is_file():
            print("FAUNA_SKIP 20 pond_turtle - rebuild with tests/blender/estate_pond_turtle.py", flush=True)
        else:
            from estate_pond_turtle import build as build_turtle
            build_turtle()
        return
    if name == "star_moth":
        if (DEST / "star_moth.glb").is_file():
            print("FAUNA_SKIP 21 star_moth - rebuild with tests/blender/estate_star_moth.py", flush=True)
        else:
            from estate_star_moth import build as build_moth
            build_moth()
        return
    if name == "moon_owl":
        if (DEST / "moon_owl.glb").is_file():
            print("FAUNA_SKIP 22 moon_owl - rebuild with tests/blender/estate_moon_owl.py", flush=True)
        else:
            from estate_moon_owl import build as build_owl
            build_owl()
        return
    family = mammal
    if k in (29,31,44): family=bird
    if k in (18,25,26,27,43): family=marsh
    if k in (12,13,19,24,35,36,38,39): family=arthropod
    if k in (15,42): family=grove
    if k in (34,45,47): family=sky
    export_beast(k, name, lambda: family(k,*palette.split()))


def export_beast(k, name, sculpt):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    joint()
    sculpt()
    root=pivot("Wildling")
    for part, buf in parts.items():
        buf.emit(root,part)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(name+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_cameras=False,
        export_lights=False,export_texcoords=True)
    print("FAUNA",k,name,sum(len(b.vertices) for b in parts.values()),flush=True)


if __name__=="__main__":
    selected = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    for number in (map(int,selected) if selected else range(10,10+len(SPECIES))):
        build(number)
    print("FAUNA_DONE",flush=True)
