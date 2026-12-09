"""Original forest landmark trees, trail stone and white-hill windmill."""

import math
import random
import sys
from pathlib import Path

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import beam, box, finish, loft, mat, mesh, point
from estate_riverside import OAK, OAK_CUT, IRON, GLASS, GRANITE, SHINGLES, BRASS, ashlar, roof

RNG = random.Random(428532)
OAK_BARK = [mat("Deep oak furrows " + str(i), c, .92) for i,c in enumerate(
    ("5f5040", "756048", "826d51", "937956", "5e4d3f"))]
BIRCH_BARK = [mat("Paper birch bark " + str(i), c, .88) for i,c in enumerate(
    ("d4d6c7", "c4c6b7", "afb5a3", "e9e1cd", "67645b"))]
GREEN = [mat("Oak leaf spring " + str(i), c, .76) for i,c in enumerate(
    ("346743", "447a3e", "5f9148", "74a652", "a1b85f", "598339"))]
GOLD = [mat("Birch leaf " + str(i), c, .76) for i,c in enumerate(
    ("608746", "759442", "9cb354", "aec55e", "bed06a"))]
STONE = [mat("Moss wood guardian " + str(i), c, .89) for i,c in enumerate(
    ("868f8c", "758584", "a0a59a", "999c8b", "9fa9a3", "7a8681"))]
PLASTER = [mat("White mill limewash " + str(i), c, .86) for i,c in enumerate(
    ("dfd6bd", "e9e0c9", "d0c6af", "dfd8c4"))]
LINEN = [mat("Battened sail cloth " + str(i), c, .84) for i,c in enumerate(
    ("e0d8bd", "eee7d0", "d5cdb3", "e6ddc3"))]


def bark_tube(name, centerline, palette, phase, sides=15, paper=False):
    refined = [centerline[0]]
    for i,(left,right) in enumerate(zip(centerline,centerline[1:])):
        a = Vector(centerline[max(0,i-1)])
        b = Vector(left)
        c = Vector(right)
        d = Vector(centerline[min(len(centerline)-1,i+2)])
        middle = (b*2+(c-a)*.5+(a*2-b*5+c*4-d)*.25+(-a+b*3-c*3+d)*.125)*.5
        refined.extend([tuple(middle),right])
    distance = [0.]
    for a,b in zip(refined,refined[1:]): distance.append(distance[-1]+math.dist(a[:3],b[:3]))
    centerline = refined
    verts = []
    for j,(x,y,z,radius) in enumerate(centerline):
        a = Vector(centerline[max(0,j-1)][:3])
        b = Vector(centerline[min(j+1,len(centerline)-1)][:3])
        axis = (b-a).normalized()
        horizontal = Vector((1,0,0)) if abs(axis.x)<.89 else Vector((0,0,1))
        transverse = (horizontal-axis*horizontal.dot(axis)).normalized()
        follow = axis.cross(transverse)
        for i in range(sides):
            t = i*math.tau/sides
            ridge = 1.+(.114*math.cos(t*5+phase+j*.29)+.056*math.sin(t*9+phase))*(.39 if paper else 1.)
            p = Vector((x,y,z))+(transverse*math.cos(t)+follow*math.sin(t))*radius*ridge
            verts.append(point(*p))
    faces = []
    for row in range(len(centerline)-1):
        for i in range(sides):
            j = (i+1)%sides
            faces.append((row*sides+i,row*sides+j,(row+1)*sides+j,(row+1)*sides+i))
    faces.append(tuple(range((len(centerline)-1)*sides,len(centerline)*sides)))
    part = mesh(name,verts,faces,palette[0],True)
    uv = part.data.uv_layers.new(name="Along bark")
    for shade in palette[1:]: part.data.materials.append(shade)
    for polygon in part.data.polygons:
        i = polygon.index%sides
        seam = i==sides-1 and len(polygon.vertices)==4
        for loop in polygon.loop_indices:
            along,around = divmod(part.data.loops[loop].vertex_index,sides)
            u = 1. if seam and around==0 else around/sides
            uv.data[loop].uv = (u,distance[along])
        if paper:
            polygon.material_index = (i+int(1.4*phase))%4 if RNG.random()>.09 else 4
        else:
            polygon.material_index = (i*3+int(phase*.72))%len(palette) if RNG.random()>.21 else RNG.randrange(len(palette))


def foliage(tufts, palette, paper=False, leaf_scale=1.0, rng=RNG):
    verts,faces,materials = [],[],[]
    for tx,ty,tz,rx,ry,rz,count in tufts:
        for j in range(count):
            t = j*2.399963+rng.random()*.1
            yy = rng.uniform(-1.,1.)
            rr = math.sqrt(1.-yy*yy)*rng.uniform(.57,1.)
            x,y,z = tx+math.cos(t)*rx*rr,ty+ry*yy,tz+math.sin(t)*rz*rr
            spread = (rng.uniform(.23,.68) if paper else rng.uniform(.36,1.05))*leaf_scale
            angle = rng.uniform(0,math.tau)
            length = Vector((math.cos(angle),rng.uniform(-.52,.49),math.sin(angle))).normalized()*spread
            across = Vector((-math.sin(angle),rng.uniform(-.38,.44),math.cos(angle))).normalized()*spread*(.47 if paper else .68)
            origin = Vector((x,y,z))
            outline = [(-1.,0.,0.),(-.45,.67,-.07),(.12,.83,-.09),(.77,.35,-.10),
                       (1.,0.,-.14),(.56,-.46,-.04),(-.12,-.76,-.06),(-.64,-.46,-.04)]
            base = len(verts)
            verts.append(point(x,y+.135*spread,z))
            for l,w,dy in outline:
                p = origin+length*l+across*w+Vector((0,dy*spread,0))
                verts.append(point(*p))
            for i in range(8):
                face = (base,base+1+i,base+1+((i+1)%8))
                faces.append(face)
                if i==0: shade = min(len(palette)-1,max(0,round((yy+.94)*1.35+rng.uniform(-1.,2.5))))
                materials.append(shade)
    part = mesh("Individual folded leaves",verts,faces,palette[0])
    for shade in palette[1:]: part.data.materials.append(shade)
    for polygon,shade in zip(part.data.polygons,materials): polygon.material_index = shade


def ancient_oak():
    trunk=[(0,-.46,0,1.86),(.02,.36,-.08,1.62),(-.11,1.49,-.04,1.32),(-.33,3.22,.27,1.04),
           (-.47,5.04,.36,.86),(-.20,6.71,.48,.69),(.49,8.22,.64,.49),(1.13,9.42,.49,.25),(1.54,10.62,.54,.061)]
    bark_tube("Furrowed oak trunk",trunk,OAK_BARK,.23,22)
    for i in range(7):
        angle = i*math.tau/7+RNG.uniform(-.18,.18)
        length = RNG.uniform(2.6,4.51)
        x,z = math.cos(angle),math.sin(angle)
        bark_tube("Exposed tapering roots",[(x*.54,1.04,z*.51,.65),(x*1.40,.51,z*1.45,.56),
                  (x*length*.73,.15,z*length*.73,.28),(x*length,-.20,z*length,.027)],OAK_BARK,i,11)
    branches = [(4.4,.18,7.15,7.8),(5.22,.97,5.95,9.25),(5.88,1.83,5.6,10.2),(4.83,2.75,6.85,8.8),
                (6.2,3.56,5.05,10.65),(6.9,4.18,5.78,10.85),(5.9,4.94,5.61,9.65),(4.49,5.58,6.55,8.36)]
    tufts = []
    for i,(birth,angle,reach,top) in enumerate(branches):
        sx,sz = -.28,.46
        axis = Vector((math.cos(angle),0,math.sin(angle)))
        tangent = Vector((-axis.z,0,axis.x))
        bend = Vector((sx,birth,sz))+axis*reach*.55+tangent*.57+Vector((0,(top-birth)*.29,0))
        tip = Vector((sx,top,sz))+axis*reach+tangent*.42
        bark_tube("Heavy oak bough",[(sx,birth,sz,.64),(*bend,.40),(*(bend.lerp(tip,.51)),.19),(*tip,.053)],OAK_BARK,i+3.,14)
        for k in range(6):
            p = bend.lerp(tip,.42+k*.105)
            turn = -1. if k%2 else 1.
            leaf = p+axis*RNG.uniform(.6,1.85)+tangent*turn*RNG.uniform(.8,2.12)+Vector((0,RNG.uniform(.8,2.15),0))
            bark_tube("Oak spur and leaves",[(*p,.118),(*(p.lerp(leaf,.61)),.078),(*leaf,.009)],OAK_BARK,i+k,8)
            tufts.append((*leaf,RNG.uniform(1.23,1.94),RNG.uniform(.66,1.32),RNG.uniform(1.28,2.2),52))
    for i in range(8):
        angle=i*2.399963
        tufts.append((math.cos(angle)*2.54,10.64+RNG.uniform(0,1.34),math.sin(angle)*2.54,2.,1.13,1.84,74))
    foliage(tufts,GREEN)
    finish("atlas_woodland_ancient_oak")


def birch():
    path = [(0,-.26,0,.29),(.04,1.09,.01,.243),(-.03,2.83,-.19,.178),(-.18,4.61,-.22,.127),
            (-.12,6.77,-.39,.076),(.02,8.35,-.58,.018)]
    bark_tube("Silver birch pole",path,BIRCH_BARK,.74,12,True)
    for i in range(38):
        y = RNG.uniform(.22,5.4)
        for a,b in zip(path,path[1:]):
            if a[1]<=y<=b[1]:
                t=(y-a[1])/(b[1]-a[1]); break
        x,z,r=(a[k]+(b[k]-a[k])*t for k in (0,2,3))
        t=RNG.uniform(0,math.tau)
        s=RNG.uniform(.18,.41)
        verts=[point(x+math.cos(t+dt)*(r*1.023),y+dy,z+math.sin(t+dt)*(r*1.023))
               for dt,dy in [(-s,-.033),(s,-.017),(s*.8,.017),(-s,.041)]]
        mesh("Dark lenticels",verts,[(0,1,2,3),(3,2,1,0)],BIRCH_BARK[4])
    tufts = []
    for i in range(13):
        y=3.17+i*.36
        t=i*2.399963
        reach=RNG.uniform(1.75,2.4)*(1.-(i/16)**1.27)
        tx=math.cos(t)*reach-.11
        tz=math.sin(t)*reach-.25
        end=(tx,y+RNG.uniform(.92,1.67),tz)
        bark_tube("Rising silver birch branch",[(-.11,y,-.22,.114), (tx*.45,y+.6,tz*.37,.071),(*end,.013)],BIRCH_BARK,.85+i,9,True)
        for j in range(4):
            angle=t+(j-1.5)*.78
            leaf=(tx+.58*math.cos(angle),end[1]+.18*j,tz+.58*math.sin(angle))
            tufts.append((*leaf,.83,.67,.91,19))
    foliage(tufts,GOLD,True)
    finish("atlas_woodland_birch")


def erratic():
    rings = [(-.42,.91),(0.41,1.02),(1.33,.97),(2.56,.83),(3.15,.63),(3.53,.39),(3.76,.09)]
    verts=[]
    sides=13
    outline=[RNG.uniform(.89,1.14) for _ in range(sides)]
    for row,(y,r) in enumerate(rings):
        for j in range(sides):
            t=math.tau*j/sides+row*.06
            walk=outline[j]*(1.+RNG.uniform(-.055,.067))
            x=math.cos(t)*r*2.35*walk+.12*y
            z=math.sin(t)*r*1.86*walk+.15*y
            y0=y+(math.sin(t+1.2)*.39+math.cos(t*3.1)*.14)*r+RNG.uniform(-.081,.081)*r
            verts.append(point(x,y0,z))
    faces=[]
    for i in range(len(rings)-1):
        for j in range(sides):
            n=(j+1)%sides
            a,b,c,d=i*sides+j,i*sides+n,(i+1)*sides+n,(i+1)*sides+j
            faces.extend([(a,b,c),(a,c,d)] if j%3==0 else [(a,b,c,d)])
    faces.append(tuple((len(rings)-1)*sides+j for j in range(sides)))
    part=mesh("Glacial erratic with tilted fracture planes",verts,faces,STONE[0])
    for shade in STONE[1:]:part.data.materials.append(shade)
    for polygon in part.data.polygons:
        polygon.material_index=int((polygon.index*.618+RNG.random()*.74)%len(STONE))
    finish("atlas_woodland_erratic")


def fallen_bough():
    trunk=[(-6.1,-.66,-.32,.82),(-4.62,1.06,-.40,.86),(-2.67,2.98,-.27,.75),(-.86,3.81,.10,.67),
           (1.58,4.09,.39,.58),(3.58,3.73,.80,.46),(5.48,2.64,1.17,.21),(6.49,2.16,1.62,.084)]
    bark_tube("Rough fallen oak spanning the fern walk",trunk,OAK_BARK,4.32,18)
    tufts=[]
    for j in range(5):
        x,y,z,*_=trunk[j+1]
        tip=(x+RNG.uniform(-1.21,-.57),y+RNG.uniform(.65,1.71),z+(-1 if j%2 else 1)*RNG.uniform(1.7,2.6))
        bark_tube("Broken lateral bough",[(x,y,z,.36),(*(Vector((x,y,z)).lerp(Vector(tip),.58)),.17),(*tip,.038)],OAK_BARK,j,12)
        tufts.append((*tip,1.21,.45,1.19,46))
        tufts.append((x,y+.49,z,1.08,.33,.73,36))
    foliage(tufts,GREEN)
    finish("atlas_woodland_fallen_bough")


def windmill():
    radius = 2.4
    for row in range(21):
        center=(row+.5)*.266-.28
        rt=radius-center*.126
        for j in range(18):
            angle=(j+(row%2)*.47)*math.tau/18
            if row<8 and abs(math.remainder(angle-math.pi*.5,math.tau))<.28:continue
            if 11<=row<=15 and abs(math.remainder(angle-math.pi*.5,math.tau))<.19:continue
            piece=box("Tapered dressed lime course",(rt*math.cos(angle),center,rt*math.sin(angle)),
                      (rt*math.tau/18+.068,.261,.35),RNG.choice(PLASTER if row>2 else GRANITE),.041)
            piece.rotation_euler.z=math.pi*.5-angle
    box("Recessed half-hull door",(0,1.00,2.233),(1.31,2.16,.134),OAK,.062)
    for j in range(6): box("Oak door slat",((j-2.5)*.20,1.00,2.335),(.184,1.97,.095),OAK_CUT[j%4],.018)
    for x in (-.71,.71): box("Windmill door jamb",(x,1.02,2.285),(.169,2.2,.24),OAK,.031)
    box("Molded door head",(0,2.15,2.31),(1.58,.245,.34),OAK_CUT[3],.036)
    box("Iron door crosspiece",(0,.69,2.393),(1.19,.089,.034),IRON,.013)
    box("Deep mill window case",(0,3.38,2.02),(.88,1.03,.25),OAK,.034)
    box("Blue glass windmill pane",(0,3.38,2.17),(.67,.83,.041),GLASS,.012)
    for x in (-.20,0,.20): box("Oak window lead",(x,3.38,2.202),(.031,.85,.05),OAK_CUT[0],.007)
    box("Windmill axle hood",(0,5.18,1.87),(1.3,.85,.84),OAK,.072)
    loft("Turned stone roof ring",[(0,5.18,0,1.89,1.89),(0,5.39,0,1.99,1.99)],GRANITE[2],30,False)
    for i in range(12):
        h=i*.207
        r=2.02*(1.-(h/2.57)**.74)
        rr=2.02*(1.-((h+.255)/2.57)**.74)
        for j in range(26):
            a=(j+(i%2)*.5)*math.tau/26
            b=a+math.tau/25.7
            verts=[point(rr*math.cos(t),5.4+h+.259,rr*math.sin(t)) for t in (a,b)]
            verts.extend([point(r*math.cos(t),5.39+h,r*math.sin(t)) for t in (b,a)])
            mesh("Overlap windmill roof slate",verts,[(0,1,2,3),(3,2,1,0)],RNG.choice(SHINGLES))
    loft("Iron weather-vane foot",[(0,7.81,0,.098,.098),(0,8.40,0,.029,.029)],IRON,12)
    box("Weather vane arrow",(0,8.27,0),(.642,.083,.042),IRON,.014)
    roof(3.92,-1.18,5.22,1.65,2.38,1.34)
    for a,b in [((2.0,-2.55),(6.08,-2.55)),((5.98,-2.55),(5.98,.06))]:
        ashlar(a,b,-.26,9,.31,.292,.70)
    for x in (2.37,4.12,5.82):
        beam("Timber granary open porch",(x,.01,.38),(x,2.59,.38),.205,OAK)
        beam("Wooden porch knee",(x,1.91,.38),(x-.46,2.57,.38),.128,OAK_CUT[1])
    finish("atlas_woodland_windmill")


def sails():
    for blade in range(4):
        angle=blade*math.pi*.5
        def plane(x,y,z):
            return (x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle),z)
        beam("Tapered sail sweeps",plane(.0,0,0),plane(.0,4.69,0),.17,OAK,8)
        beam("Baselined sail yarn corner",plane(.64,1.29,.03),plane(1.24,4.38,.03),.097,OAK_CUT[1])
        for j in range(9):
            q=j/9
            left=1.13+j*.36
            right=left+.381
            w=.60+q*.63
            row=[plane(.065,left,.064),plane(w*.57,left+.015,.21),plane(w,left+.045,.035),
                 plane(.065,right,.065),plane(w*.57,right+.03,.223),plane(w+.067,right+.043,.04)]
            mesh("Stitched windmill sail panels",[point(*p) for p in row],[(0,1,4,3),(1,2,5,4),(3,4,1,0),(4,5,2,1)],LINEN[j%4])
            beam("Narrow sail frame batten",plane(.04,left,.048),plane(w+.025,left+.040,.05),.047,OAK_CUT[0])
    loft("Windmill main spindle",[(0,0,-.48,.255,.255),(0,0,.36,.255,.255),(0,0,.48,.204,.204)],IRON,16)
    finish("atlas_woodland_windmill_sails")


def lantern():
    clear=mat("Honey lantern glass", "edbc70", .32, .08, .23)
    ashlar((-.32,0),(.32,0),-.15,2,.6,.21,.66)
    beam("Adzed cedar lantern post",(0,.21,0),(0,2.86,0),.163,OAK,8)
    beam("Oak lantern cross arm",(-.11,2.60,0),(.98,2.60,0),.121,OAK_CUT[1])
    beam("Angled pegged brace",(0,1.98,0),(.53,2.60,0),.089,OAK,8)
    for h in (.31,1.02,2.50): box("Blacksmith's wood staple",(0,h,0),(.206,.071,.205),IRON,.011)
    x=.78
    loft("Bent iron lamp eye",[(x,2.67,0,.035,.035),(x+.09,2.60,0,.032,.032),
                             (x+.11,2.49,0,.028,.028),(x+.045,2.365,0,.024,.024)],IRON,8)
    x+=.055
    loft("Brass rain canopy",[(x,2.36,0,.06,.06),(x,2.235,0,.174,.174),(x,2.182,0,.181,.181)],BRASS,8,False)
    loft("Honey glass lamp",[(x,1.85,0,.108,.108),(x,2.168,0,.14,.14)],clear,8,False)
    loft("Beaded brass lamp foot",[(x,1.789,0,.073,.073),(x,1.803,0,.127,.127),(x,1.859,0,.139,.139)],BRASS,8,False)
    for i in range(8):
        t=i*math.tau/8
        a,b=math.cos(t),math.sin(t)
        beam("Lantern cage bead",(x+a*.112,1.85,b*.112),(x+a*.145,2.178,b*.145),.022,IRON,6)
    finish("atlas_woodland_lantern")


if __name__ == "__main__":
    ancient_oak()
    birch()
    erratic()
    fallen_bough()
    windmill()
    sails()
    lantern()
    print("ESTATE_WOODLAND_ASSETS_OK")
