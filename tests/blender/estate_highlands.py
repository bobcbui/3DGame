"""Original pasture architecture and trail furniture for the estate highlands."""

import math
import random
import sys
from pathlib import Path

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import box, beam, finish, loft, mat, mesh, point

RNG = random.Random(79321)
SLATE = [mat("Highland slate " + str(i), p, .91) for i, p in enumerate(
    ("87969b", "9fa9a3", "77858b", "b5afa0", "657881"))]
LARCH = mat("Weathered larch", "704b36", .82)
TRIM = mat("Adzed larch end grain", "91694a", .81)
IRON = mat("Blackened straps", "4c5759", .54, .4)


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
    # The windward side is a closed wall. The door and windows face local +Z.
    box("Deep rubble footing",(0,-.046,0),(9.25,.72,6.18),SLATE[2],.037)
    box("Lime infill",(0,1.74,0),(9.12,2.94,6.0),craft.LIME,.044)
    for side in (-1,1):
        stone_course("Foundation",(-4.57,side*3.0),(4.57,side*3.0),.15,.84,.38,.52)
        stone_course("Foundation",(side*4.52,-3),(side*4.52,3),.15,.84,.38,.52)
        box("Tie beam",(side*4.55,3.07,0),(.23,.24,6.30),craft.DARK)
        box("Cedar boarding",(side*4.55,.72,0),(.13,.81,6.1),LARCH)
        for z in (3.04,-3.04):
            for y in (.45,1.12,2.65,3.065):
                box("Chestnut beam",(0,y,z),(9.31,.14,.23),craft.DARK)
            for x in (-4.48,-1.24,1.24,4.48):
                box("House post",(x,1.74,z),(.20,3.10,.25),craft.OAK)
                box("Post cap",(x,2.98,z),(.29,.22,.52),craft.DARK)
        for j in range(16):
            box("Vertical boards",(side*(1.28+.199*j),.77,3.05),(.194,.64,.099),TRIM if j%3 else LARCH,.009)
        x=side*2.86
        box("Deep window recess",(x,1.88,3.12),(1.96,1.44,.15),craft.DARK,.024)
        box("Frosted paper",(x,1.88,3.21),(1.79,1.25,.036),craft.PANE)
        for k in range(-3,4):
            box("Sash",(x+k*.222,1.88,3.246),(.053 if k%2==0 else .028,1.27,.047),TRIM,.006)
        for k in range(-2,3):
            box("Lattice",(x,1.88+k*.21,3.25),(1.80,.037,.037),TRIM,.005)
        box("Drip sill",(x,1.16,3.21),(2.08,.105,.436),LARCH)
        craft.planter(x,1.15,3.41,1.73)
    box("Twin sliding doors",(0,1.43,3.13),(2.26,2.28,.17),craft.DARK,.04)
    for side in (-1,1):
        for i in range(6):
            x=side*(.113+.173*i)
            box("Sugi door leaf",(x,1.44,3.231),(.166,2.22,.061),LARCH,.006)
            box("Paper screen",(x,1.81,3.27),(.117,1.22,.028),craft.PANE,.004)
        for y in (1.26,1.76,2.27):
            box("Shoji rail",(side*.58,y,3.299),(1.05,.072,.053),TRIM,.006)
    for i in range(2):
        box("Worn entry stone",(0,.076+.14*i,3.73-.34*i),(2.58-.22*i,.19,.61),SLATE[1+i],.046)
    for x in (-3.92,0,3.92):
        craft.pendant(x,2.78 if x else 2.85,3.53)
    craft.valance(0,2.62,3.39,2.29,craft.pigment("Marigold linen","eaa239"))
    craft.valance(1.57,2.62,3.33,.46,panels=1)
    craft.roof(0,3.20,0,10.68,3.88,1.79,craft.MOSS,infill=craft.LIME)
    for x in (-2.63,0,2.63):
        craft.dormer(x,3.82,2.67,1.56,1.58,craft.MOSS)
    # Dry logs below a board shelf, away from both the entrance and the lamp.
    box("Drying shed",(3.81,.91,3.52),(1.46,.11,.84),LARCH,.021)
    for x in (3.16,4.46):
        box("Side support",(x,.43,3.52),(.097,.86,.65),TRIM)
    for j in range(3):
        for i in range(5):
            x = 3.34+i*.234
            y = .204+j*.221
            beam("Split log",(x,y,3.13),(x,y,3.90),.239,craft.DARK)
            beam("End grain",(x,y,3.90),(x,y,3.92),.197,craft.LIGHT)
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
    craft.roof(0,3.64,0,4.93,3.64,1.99,craft.SEA,across=True)
    for z in (-2.07,2.07):
        box("Truss",(0,3.62,z),(6.52,.20,.21),LARCH)
        box("King post",(0,4.56,z),(.195,1.87,.205),LARCH)
        for side in (-1,1):
            beam("Collar brace",(0,3.65,z),(side*1.76,4.53,z),.147,TRIM)
            beam("Notched rafter",(0,5.56,z),(side*3.45,3.53,z),.183,TRIM)
    # The crest, pendants and flowers are visible from both trail approaches.
    for sign in (-1,1):
        face = sign*2.20
        for side in (-1,1):
            x = side*2.92
            box("Mortised column cap",(x,3.49,sign*1.84),(.43,.19,.47),TRIM,.023)
            box("Post shoe",(x,.51,sign*1.84),(.36,.39,.36),IRON,.019)
            beam("Bronze lamp hanger",(side*2.17,3.66,sign*2.06),
                 (side*2.17,3.11,sign*2.10),.042,IRON,6)
            craft.pendant(side*2.17,2.82,sign*2.10)
        for j in range(8):
            a,b=math.tau*j/8,math.tau*(j+1)/8
            beam("Compass medallion",(.56*math.cos(a),4.43+.56*math.sin(a),face),
                 (.56*math.cos(b),4.43+.56*math.sin(b),face),.069,craft.gold,6)
        for dx,dy in ((.27,0),(0,.41)):
            beam("Inlaid compass",(-dx,4.43-dy,face),(dx,4.43+dy,face),.092,craft.gold,6)
    craft.finial(0,5.64,0,.82)
    for side in (-1,1):
        for z in (-1.84,1.84):
            beam("Eaves corbel",(side*2.92,2.63,z),(side*2.92,3.39,z*.55),.141,TRIM)
        # The flower boxes sit on the two end benches, clear of the centre.
        craft.planter(side*1.75,.67,-1.55,1.43)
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
