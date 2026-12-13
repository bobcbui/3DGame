"""Articulated animals for the estate. Run with Blender 4.5 -b --python <this file>.
Y-up, metres, face +Z. One mesh per animated hinge; painted surfaces share materials.
"""
from pathlib import Path
import sys
import math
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


def sweep(rows, main, tip=None, belly=None, surface="Coat", sides=10, cuts=3, pattern=None, axis=0):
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
            obj.vertices.append(blender(pos-obj.origin))
            obj.paint.extend((*color,1))
            if j:
                m = first+(j-1)*sides
                l = (k+1)%sides
                obj.faces.append((m+k,m+l,m+l+sides,m+k+sides))
                obj.surfaces.append(surface)
    for b,reverse in ((first,True),(first+sides*count,False)):
        obj.faces.append(tuple(b+k for k in (reversed(range(sides)) if reverse else range(sides))))
        obj.surfaces.append(surface)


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
    # Inset iris, dark eyelid and small two-tone reflections.
    for dx,dy,dz,w,h,d,col in [
        (0,0,0,1,1.17,.96,INK),(.14,-.06,.25,.91,.99,.84,iris),
        (.28,.04,.56,.66,.87,.61,"1c1e30"),(.51,.46,.94,.23,.23,.21,"ffffff"),
        (.18,-.38,1.02,.102,.096,.085,MILK)]:
        oval((s*(x+dx*r),y+dy*r,z+dz*r),(r*w,r*h,r*d),col,finish="Eye",n=10)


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
    for ofs, factor, paint in [(0,1,fur),(.047,.61,inside)]:
        rows=[]
        for t,r in [(0,.54),(.39,1),(.76,.78),(.94,.42 if round_tip else .20),(1,.005)]:
            t=t if not ofs else t*.78+.08
            rows.append((s*(x+length*t),y+h*t,z-.09*t+ofs,r*w*factor,r*.058*factor))
        sweep(rows,paint,INK if not ofs and not round_tip else None,cuts=2)


def foot(s, front, x,y,z,w,fur,sole, paw=True,back=0):
    joint(("Fore" if front else "Hind")+("L" if s<0 else "R"),(s*x,y,z))
    bend=-.07 if front else .105
    sweep([(s*x,y+.07,z,w*.63),(s*x,y-.05,z,w*1.04),
           (s*(x+.014),y*.53,z-bend*.5,w*.75),
           (s*x,y*.32,z+bend,w*.56),(s*x,.075,z+back,w*.64)],
          fur,sole,cuts=3)
    oval((s*x,w*.52,z+.048+back),(w*.89,w*.55,w*1.21),sole,finish="Coat" if paw else "Horn",n=10)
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
    sweep([(x,y,z,.076),(a*.29,y-.05,z-.29,width*.8),
           (a*.72,y*.63+b*.37,c+.22,width,width*1.12),
           (a*.95,b-.12,c+.045,width*.49),(*tip,.006)],fur,accent,belly=accent,sides=14,cuts=4)


def mammal(k,fur,belly,dark):
    hare=k==10
    cat=k in (16,33,41)
    fox=k in (11,46)
    stocky=k in (14,23,30,37,40)
    hog=k in (23,37)
    bear=k in (30,40)
    slim=k in (17,32)
    sheep=k==28
    h=.41 if hare or k==14 else .49 if slim else .68 if stocky else .63
    w=.41 if stocky else .214 if slim else .265
    ln=.38 if hare or k==14 else .63 if not slim else .78
    radius=.32 if stocky else .257 if not slim else .201
    face_y=h+(.245 if not hog else .058)
    nose=.64 if not hare and k!=14 else .36
    shape=dapple if k in (14,16,33,32,37) else None
    sweep([(0,h,-ln,.026),(0,h+.032,-ln*.72,w,radius),
           (0,h,0,w*.90,radius*.92),(0,h+.02,ln*.57,w,radius*1.1),
           (0,face_y*.98,nose,w*.67,.16),(0,face_y,nose+.1,.06)],fur,
          belly=belly,pattern=shape,sides=20,cuts=5)
    for s in SIDES:
        for front in (True,False):
            foot(s,front,w*.68,h-.03,ln*(.52 if front else -.62),
                 .151 if stocky or (hare and not front) else .105,fur,dark,not (sheep or hog))
    joint("Head",(0,face_y,nose))
    r=.335 if stocky else .235 if slim else .274
    oval((0,face_y,nose),(r,r*.92,r*.947),fur,belly,n=20)
    for s in SIDES:
        if not sheep:
            plume(s,(r*.48,face_y+r*.49,nose),.135 if not hare else .16,
                  .615 if hare else .235 if bear or k==14 else .34,.115 if not bear else .137,
                  dark if hare else fur,round_tip=hare or bear or slim or k==14)
        eye(s,r*.62,face_y+.035,nose+r*.696,.07 if not slim else .048,"70d9dd" if fox or cat else GOLD)
        if cat or fox or bear:
            for i in range(3):
                quill((s*r*.66,face_y-.065,nose+.04),
                      (s*(r+.129-.03*i),face_y+.069-i*.083,nose-.096),
                      .074,belly,belly if i else fur,axis=1)
        if cat or slim:
            for j in [-1,1]:
                quill((s*.10,face_y-.115,nose+r),(s*.406,face_y-.09+j*.057,nose+r*1.24),.008,MILK,SNOW)
        if k==33:
            quill((s*.249,face_y+.395,nose-.066),(s*.354,face_y+.67,nose-.14),.039,dark,INK)
        if sheep:
            horn=[(s*.166,face_y+.09,nose,.106),(s*.28,face_y+.267,nose-.15,.126),
                  (s*.42,face_y+.111,nose-.212,.115),(s*.435,face_y-.08,nose-.084,.077),
                  (s*.398,face_y+.065,nose+.022,.008)]
            sweep(horn,"593747",GOLD,surface="Horn",sides=14)
        if hog:
            a=nose+.302
            sweep([(s*.14,face_y-.18,a,.046),(s*.26,face_y-.102,a+.068,.055),
                   (s*.32,face_y+.064+(k==37)*.118,a+.089,.001)],MILK,SNOW,surface="Horn")
        if k==46: antler(s,.14,face_y+.124,nose,.58,GOLD)
    if hog:
        oval((0,face_y-.101,nose+.304),(.17,.127,.116),"ca8375",n=16)
        for s in SIDES: oval((s*.063,face_y-.104,nose+.405),(.031,.052,.018),INK,n=8)
    elif k==41:
        sweep([(0,face_y,nose+.131,.127),(0,face_y-.042,nose+.302,.105),
               (0,face_y-.18,nose+.37,.006)],GOLD,INK,surface="Horn")
    else:
        muzzle=.273 if fox or k==14 else .189
        for s in SIDES: oval((s*.052,face_y-.083,nose+muzzle),(.107,.091,.121),belly)
        oval((0,face_y-.041,nose+muzzle+.108),(.068,.045,.043),dark if not hare else "db756c",finish="Eye")
    if k in (33,37,40,41,46): gem((0,face_y+r*.5,nose+r*.825),.08,"41fbf4")
    if k==10:
        for j in range(3): quill((.08,face_y+.22,nose+.057),(.04+.13*j,face_y+.42-.044*j,nose+.111),.063,"53a065","c3ec67")
    joint()
    if k==14:
        for i in range(5):
            for j in range(-3,4):
                t=j*.42
                at=(sin(t)*w*.88,h+cos(t)*radius*.86,-.27+.12*i)
                quill(at,(sin(t)*w*1.33,h+cos(t)*.506,at[2]-.19),.117,dark,MILK,axis=2)
    if k in (23,28,37,40,30):
        for i in range(6):
            for s in SIDES:
                z=-.48+.175*i
                quill((s*.08,h+radius*.7,z),(s*(.28 if k==40 else .18),
                      h+radius+(.31 if k in (37,40) else .13)+.056*sin(i*2),z-.14),
                      .134,fur,belly if bear else GOLD if k==37 else dark)
    if k==41: wings((0,.79,.21),dark,belly,GOLD,1.3)
    joint("Tail",(0,h,-ln*.76))
    if fox:
        count=4 if k==46 else 0
        for i in range(-count,count+1):
            a=i*.39
            tail(1,(0,h,-ln*.78),(1.12*sin(a)+.17,h+.89*cos(a)+.27,-1.34+.085*abs(i)),
                 .148 if count else .217,fur,belly if not count or i%2==0 else "a082ff")
    elif k in (16,17,32,33,41):
        tail(1,(0,h,-ln*.75),(.45,h+.656 if cat else h+.166,-ln-.59),.116,dark,belly)
    else:
        oval((0,h,-ln),(.113,.138,.12),belly if hare else dark)
    joint()

def wings(shoulder,primary,secondary,tip,span=1.0,membrane=False):
    _,h,z=shoulder
    for s in SIDES:
        joint("WingL" if s<0 else "WingR",(s*.118,h,z))
        start=(s*.107,h,z)
        sweep([(*start,.102),(s*.52*span,h+.21,z,.11),(s*span*.98,h+.35,z-.19,.04)],
              primary,secondary,axis=1)
        for j in range(9):
            f=j/8
            angle=f*1.27
            end=(s*span*(1.31*cos(angle)+.01),h+.29+.23*cos(angle*2),z-.23-span*sin(angle))
            base=(s*span*(.76-.61*f),h+.15*(1-f),z-.04)
            quill(base,end,.17*span,primary,tip if j%3==0 else secondary,(0,.052,-.06),.53,2)
            if membrane:
                quill(base,end,.036,tip,INK,(0,.149,-.06),1,2)
            else:
                quill((s*.159,h,z),(end[0]*.78,end[1]+.032,end[2]*.62),
                      .143*span,secondary,primary,(0,.14,0),.47,2)
    joint()


def bird(k,fur,belly,dark):
    owl=k==22
    bat=k==31
    phoenix=k==44
    y=1.12 if bat or phoenix else .89
    w=.34 if owl else .238
    oval((0,y,0),(w,.385 if owl else .25,.434),fur,belly,n=20,pattern=dapple)
    for s in SIDES:
        # Folded talons beneath the flight line.
        oval((s*.135,y-.278,-.06),(.079,.073,.158),GOLD)
        for i in range(3):
            quill((s*(.088+.046*i),y-.281,.012),(s*(.09+.046*i),y-.382,.13),.026,dark,INK,(0,.032,.018))
    neck=y+(.57 if phoenix else .22 if owl else .111)
    sweep([(0,y,.18,.215),(0,neck-.15,.321,.148),(0,neck,.4,.148)],belly,fur)
    joint("Head",(0,neck,.409))
    r=.327 if owl else .223
    oval((0,neck,.413),(r,r*.9,r*.848),fur,belly,n=18)
    for s in SIDES:
        if owl: oval((s*.126,neck,.616),(.154,.177,.078),belly)
        eye(s,r*.48,neck+.015,.413+r*.731,.105 if owl else .071, GOLD if not bat else "ed5381")
        if bat:
            plume(s,(r*.53,neck+.067,.385),.185,.44,.138,fur,"d392be")
        else:
            quill((s*.008,neck+.091,.411+r*.86),(s*.294,neck+.247,.38),.073,belly,fur)
    if phoenix:
        gem((0,neck+.087,.595),.076,"fff8aa")
        for i in range(-2,3):
            quill((0,neck+.158,.37),(i*.13,neck+.66-abs(i)*.099,.02),.066,fur,GOLD,(0,.104,0))
    sweep([(0,neck-.031,.561,.09),(0,neck-.069,.716,.074),(0,neck-.16,.755,.004)],
          GOLD if not bat else dark,INK,surface="Horn")
    joint()
    wings((0,y+.073,.10),fur,dark,belly,1.38 if phoenix else .89,bat)
    joint("Tail",(0,y,-.21))
    for i in range(-3,4):
        z=-1.86 if phoenix else -.712
        a=(i*(.205 if phoenix else .077),y-.117+(.54 if phoenix else .073)*cos(i*1.7),z+.087*abs(i))
        quill((0,y,-.234),a,.121,fur,belly,(0,-.284 if phoenix else .09,0))
        if phoenix: quill(a,(a[0]*1.41,a[1]+.33,a[2]-.23),.119,dark,GOLD)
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
        sweep(spine,fur,belly=belly,sides=20,cuts=6,pattern=dapple)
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
    oval((0,1.294,.886),(.209,.139,.26),fur,belly)
    gem((0,1.522,.833),.068,GOLD)
    for s in SIDES:
        eye(s,.189,1.409,.771,.068,"ffd953")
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
    ("bud_hare", "e6c287 fff6de 905137"),
    ("amber_fox", "d95b22 fff4ce 4c2931"),
    ("leaf_beetle", "387c65 99fb79 183357"),
    ("honeybee", "ffb426 b4f1ff 563041"),
    ("pine_hedgehog", "d78a46 ffe7c5 633a2c"),
    ("parasol", "ef5545 fff0cb c75930"),
    ("tabby", "b07e52 f5e3b7 452b26"),
    ("river_otter", "754239 f5ce9b 45282b"),
    ("lotus_frog", "3faf72 dbf998 385545"),
    ("azure_crab", "2684ac 8eeded 294468"),
    ("pond_turtle", "379985 ddc549 184349"),
    ("star_moth", "ac64eb 86e0ff 413779"),
    ("moon_owl", "826046 fff5de 34273e"),
    ("reed_boar", "804838 e4bb89 302539"),
    ("red_scorpion", "bf4130 ff9939 512336"),
    ("thorn_lizard", "af5537 ffd965 653636"),
    ("sand_pangolin", "74584f daaa6e 4a3526"),
    ("cinder_snail", "ff843d ffdf6a 772637"),
    ("ember_ram", "bd5323 f7c884 55263b"),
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
    ("glacier_bear", "4589bd bcf9ff 263751"),
    ("thunder_griffin", "475ba3 fff3dc 242945"),
    ("elder", "517a2f e0ae66 56352b"),
    ("black_tortoise", "208586 caec9d 19304e"),
    ("vermillion", "df3426 ffc843 7e2248"),
    ("azure_dragon", "189f92 a2fff2 205789"),
    ("nine_tails", "d9d4ff ffffff 714baf"),
    ("caldera", "853433 ff9933 302336"),
]


def build(k):
    name, palette = SPECIES[k-10]
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    joint()
    family = mammal
    if k in (22,29,31,44): family=bird
    if k in (18,20,25,26,27,43): family=marsh
    if k in (12,13,19,21,24,35,36,38,39): family=arthropod
    if k in (15,42): family=grove
    if k in (34,45,47): family=sky
    family(k,*palette.split())
    root=pivot("Wildling")
    for part, buf in parts.items():
        buf.emit(root,part)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(name+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_cameras=False,
        export_lights=False,export_texcoords=False)
    print("FAUNA",k,name,sum(len(b.vertices) for b in parts.values()),flush=True)


if __name__=="__main__":
    selected = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    for number in (map(int,selected) if selected else range(10,10+len(SPECIES))):
        build(number)
    print("FAUNA_DONE",flush=True)
