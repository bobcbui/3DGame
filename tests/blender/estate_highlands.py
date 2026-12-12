"""Original pasture architecture and trail furniture for the estate highlands."""

import math
import random
import sys
from pathlib import Path

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import box, beam, finish, loft, mat, mesh, point

RNG = random.Random(79321)
SLATE = [mat("Highland slate " + str(i), p, .91) for i, p in enumerate(
    ("87969b", "9fa9a3", "77858b", "b5afa0", "657881"))]
GRASS = [mat("Sod " + str(i), p, .91) for i, p in enumerate(("728752", "768e54", "687e4a", "7b8f53"))]
LARCH = mat("Weathered larch", "704b36", .82)
TRIM = mat("Adzed larch end grain", "91694a", .81)
IRON = mat("Blackened straps", "4c5759", .54, .4)
GLASS = mat("Honeyed cased glass", "dfb674", .35, .09, .19)
SHADE = mat("Shaded doorway", "473c32", .96)


def stone_course(name, start, end, y, length=1.12, thickness=.37, height=.27):
    run = Vector((end[0]-start[0], end[1]-start[1]))
    span = run.length
    run.normalize()
    blocks = max(1, round(span/length))
    for i in range(blocks):
        t = ((i + .5)/blocks) * span
        x,z = start[0]+run.x*t, start[1]+run.y*t
        width = span/blocks - RNG.uniform(.016,.054)
        brick = box(name,(x,y+RNG.uniform(-.016,.016),z),
                    (width,height,thickness+RNG.uniform(-.044,.050)),RNG.choice(SLATE),.042)
        brick.rotation_euler.z = -math.atan2(run.y,run.x)


def hut():
    for level in range(12):
        y = .12 + level*.255
        stone_course("Rough dressed back wall",(-4.55,-3.0),(4.55,-3.0),y)
        for x in (-4.55,4.55):
            stone_course("Rough dressed return",(x,-3.03),(x,2.99),y)
        for x1,x2 in [(-4.57,-1.04),(1.03,4.57)] if level < 10 else [(-4.57,4.57)]:
            stone_course("Staggered front ashlar",(x1,3.0),(x2,3.0),y,.95)
    box("Recessed plank door",(0,1.16,2.83),(1.95,2.27,.14),SHADE,.06)
    for i in range(7):
        x=(i-3)*.259
        box("Tongue and groove door board",(x,1.19,2.948),(.239,2.22,.081),TRIM if i%3==0 else LARCH,.012)
    for y in (.59,1.78):
        box("Forged door strap",(0,y,3.014),(1.71,.084,.033),IRON,.008)
    for x in (-1.04,1.04):
        box("Door jamb",(x,1.32,3.06),(.19,2.60,.25),TRIM,.031)
    box("Door lintel",(0,2.70,3.08),(2.32,.24,.38),TRIM,.04)
    for x in (-2.92,2.81):
        box("Deep repaired window case",(x,1.89,3.196),(1.46,1.08,.19),LARCH,.034)
        box("Small glowing window",(x,1.91,3.303),(1.15,.83,.045),GLASS,.025)
        for k in (-1,0,1): box("Window muntin",(x+k*.395,1.91,3.346),(.045,.86,.044),TRIM,.008)
        box("Window crosspiece",(x,1.94,3.356),(1.19,.065,.045),TRIM,.009)
        box("Limestone window sill",(x,1.36,3.293),(1.51,.19,.46),SLATE[1],.04)
    for side in (-1,1):
        for i in range(14):
            x=(i-6.5)*.715
            for band in range(6):
                z=side*(.03+.60*band)
                depth=side*.64
                y=4.47-band*.227+RNG.uniform(-.033,.033)
                edge_y=y-.256
                verts=[point(x+dx,h,p) for h,p in [(y,z),(edge_y,z+depth)] for dx in (-.367,.367)]
                mesh("Curled sod roofing",verts,[(0,1,3,2) if side>0 else (2,3,1,0)],RNG.choice(GRASS))
                for _ in range(7):
                    across=RNG.uniform(-.345,.345)
                    run=RNG.random()
                    xx,yy,zz=x+across,y-.256*run,z+depth*run
                    h=RNG.uniform(.072,.213)
                    lean=RNG.uniform(-.09,.1)
                    blade=[point(xx-.032,yy-.012,zz),point(xx+.034,yy-.013,zz+.014),
                           point(xx+.027,yy+h*.67,zz+lean*.58),point(xx+.009,yy+h,zz+lean)]
                    mesh("Rooted coarse grass strand",blade,[(0,1,2),(0,2,3)],RNG.choice(GRASS))
        for x in (-5.04,-2.54,0,2.54,5.04):
            beam("Notched roof rafter",(x,4.48,0),(x,3.00,side*3.73),.19,LARCH)
        beam("Larch barge board",(-5.10,3.01,side*3.72),(5.10,3.01,side*3.72),.21,TRIM)
    for side in (-1,1):
        x=side*4.62
        for i in range(5):
            yy=3.04+.285*i
            wid=5.9-i*.98
            box("Sawn loft end",(x,yy,0),(.20,.266,wid),LARCH if i%2 else TRIM,.016)
    for i in range(9):
        y=.22+i*.305
        stone_course("Tapered hearth chimney",(2.77,-1.84),(3.69,-1.84),y+1.94,.49,.89,.271)
    box("Chimney cap",(3.23,4.89,-1.84),(1.21,.21,1.12),SLATE[2],.052)
    finish("atlas_highland_pasture_hut")


def rail():
    rope = mat("Braided hemp", "b1986a", .92)
    rust = mat("Iron wedge", "6b6756", .59, .34)
    box("Tall hewn post",(-1.47,.51,0),(.173,1.12,.175),TRIM,.025)
    for y in (.465,.925):
        rows=[]
        for i in range(15):
            t=i/14
            sag=.15*math.sin(t*math.pi)
            rows.append((-1.49+t*2.98,y-sag,.018,.034,.034))
        loft("Sagging round linen rope",rows,rope,8)
        for n in range(4):
            yy=y-.059+n*.040
            loft("Wrapped lashings",[(-1.47,yy,0,.116,.11),(-1.47,yy+.027,0,.116,.11)],rope,10)
    box("Driven iron shoe",(-1.47,.093,0),(.205,.22,.207),rust,.022)
    finish("atlas_highland_rope_rail")


def trailworks():
    for i in range(4):
        stone_course("Drystone parapet",(-1.49,-.02),(1.49,.02),.105+i*.198,.71,.39,.188)
    for i in range(3):
        box("Crowned coping",(i-1,.811,0),(.96,.133,.51),SLATE[(i+1)%len(SLATE)],.041)
    finish("atlas_highland_parapet")

    for i in range(4):
        x=(i-1.5)*.98
        size=(.965+RNG.random()*.005,.222+RNG.random()*.018,1.046+RNG.random()*.046)
        row=box("Dressed staircase tread",(x,.001,RNG.uniform(-.022,.022)),size,SLATE[(i+1)%len(SLATE)],.044)
        row.rotation_euler.z=RNG.uniform(-.022,.022)
    finish("atlas_highland_stair_tread")

    waymarker()


def waymarker():
    # Keep the arrows above head height without a chest-high stone plinth.
    box("Buried slate footing",(0,.072,0),(.64,.18,.54),SLATE[2],.036)
    for side in (-1,1):
        box("Split foundation stone",(side*.132,.236,0),(.257,.162,.42),
            SLATE[1 if side<0 else 0],.024)
    box("Coping with a drip edge",(0,.374,0),(.60,.129,.49),SLATE[3],.027)
    box("Waymarker cedar spine",(0,1.496,0),(.166,2.184,.146),LARCH,.017)
    box("Iron foot socket",(0,.503,0),(.20,.142,.18),IRON,.012)
    box("Carved post cap",(0,2.581,0),(.206,.078,.192),TRIM,.019)
    for y in (.60,1.97,2.325):
        box("Iron binding",(0,y,0),(.183,.044,.163),IRON,.006)
    for i,side in enumerate((1,-1)):
        y=2.48-i*.31
        box("Hewn direction arrow",(side*.26,y,.104),(.756,.201,.081),TRIM,.015)
        tri=[(.62,-.13),(.819,0),(.62,.13)]
        verts=[point(side*x,y+v,z) for z in (.052,.155) for x,v in tri]
        faces=[(2,1,0),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)]
        mesh("Carved arrowhead",verts,faces if side>0 else [tuple(reversed(f)) for f in faces],TRIM)
        for sign in (-1,1):
            box("Recessed line",(side*.357,y+sign*.068,.145),(.483,.012,.006),LARCH,.002)
            box("Forged stud",(sign*.046,y,.151),(.03,.03,.019),IRON,.006)
    finish("atlas_highland_waymarker")


def lookout():
    for x in (-2.92,2.92):
        for z in (-1.84,1.84):
            box("Notched stone footing",(x,.16,z),(.81,.32,.80),SLATE[2],.063)
            box("Shelter post",(x,1.95,z),(.25,3.75,.25),LARCH,.041)
            beam("Gable knee angle",(x,2.67,z),(x*.69,3.57,z),.15,TRIM)
    for z in (-2.39,2.39):
        beam("Gabled edge timber",(0,5.01,z),(-3.55,3.61,z),.22,TRIM)
        beam("Gabled edge timber",(0,5.01,z),(3.55,3.61,z),.22,TRIM)
    tiles=SLATE[:3]
    for side in (-1,1):
        for slope in range(8):
            for board in range(11):
                x=side*(.23+slope*.441)
                y=4.94-slope*.17
                z=(board-5)*.441
                roof=box("Lapped slate shingles",(x,y,z),(.56,.078,.465),RNG.choice(tiles),.023)
                roof.rotation_euler.y=side*.368
    beam("Capped ridge timber",(0,5.01,-2.55),(0,5.01,2.55),.15,LARCH)
    for x in (-1.75,1.75):
        box("Timber bench slab",(x,.49,-1.50),(1.70,.155,.50),TRIM,.026)
        for side in (-1,1): box("Solid bench leg",(x+side*.52,.25,-1.50),(.16,.46,.46),LARCH,.021)
    finish("atlas_highland_lookout")


def rock_eave():
    layers = [(1.2,-9.0),(4.6,-10.6),(8.15,-10.0),(9.4,-6.3),(8.35,-1.6),
              (6.55,1.40),(5.04,2.65),(4.48,1.19),(3.81,-2.25),(2.0,-4.23)]
    sections = []
    for i in range(17):
        x=(i-8)*1.45
        taper=.48+.52*math.sin(math.pi*i/16)**.54
        sections.append([point(x,y*taper+RNG.uniform(-.31,.31)+.85*abs(x)/12,
                               z*taper+RNG.uniform(-.35,.35)-1.65*abs(x)/12) for y,z in layers])
    for i in range(16):
        for n in range(len(layers)):
            m=(n+1)%len(layers)
            shell=[sections[i][n],sections[i+1][n],sections[i+1][m],sections[i][m]]
            mesh("Sheared ledge of coastal schist",shell,[(0,1,2),(0,2,3)],SLATE[(n//2+i//4)%len(SLATE)])
    mesh("Fractured left end",sections[0],[tuple(reversed(range(len(layers))))],SLATE[1])
    mesh("Fractured right end",sections[-1],[tuple(range(len(layers)))],SLATE[2])
    finish("atlas_highland_rock_eave")


def wind_arch():
    paint=[mat("Wind-cut sandstone " + str(i),c,.87) for i,c in enumerate(("975f49","a16d55","b5775a","bf8966"))]
    outer=[(-10.0,-1.9),(-9.12,1.68),(-7.5,4.38),(-5.34,6.72),(-2.16,8.04),
           (.79,8.77),(3.18,8.31),(5.57,6.71),(7.96,3.68),(9.5,-1.7)]
    inner=[(-3.56,-1.4),(-3.49,1.3),(-3.16,2.82),(-2.44,4.19),(-1.28,5.28),
           (.49,5.62),(1.69,5.18),(2.73,4.04),(3.42,2.06),(3.44,-1.5)]
    ridges=[]
    for ring in range(7):
        weight=(0.,.42,.76,1.,.76,.36,0.)[ring]
        depth=(1.83,2.25,1.68,.21,-1.72,-2.51,-2.24)[ring]
        ridge=[]
        for i,((xi,yi),(xo,yo)) in enumerate(zip(inner,outer)):
            grain=math.sin(i*1.61+ring*1.28)*.17
            ridge.append(point(xi+(xo-xi)*weight+grain,yi+(yo-yi)*weight+.12*math.sin(i*.9+ring),depth+grain))
        ridges.append(ridge)
    for n in range(len(ridges)):
        first=ridges[n]
        second=ridges[(n+1)%len(ridges)]
        for i in range(len(first)-1):
            verts=[first[i],second[i],second[i+1],first[i+1]]
            mesh("Wind-carved sandstone layer",verts,[(0,1,2),(0,2,3)],paint[(n+i//3)%4])
    for at in (0,-1):
        mesh("Buried arch sole",[row[at] for row in ridges],[tuple(range(len(ridges)))],paint[0])
    finish("atlas_highland_wind_arch")


if __name__ == "__main__":
    import bpy
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    if "arch" not in sys.argv:
        hut()
        rail()
        trailworks()
        lookout()
        rock_eave()
    wind_arch()
