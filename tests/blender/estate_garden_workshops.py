"""Original garden-square and workshop-street assets for the harbor atlas."""

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from estate_harbor_town import brass, cedar, export, glass, iron, oak, roof, shade, stone, timber, window
from estate_harbor_town import plinth, window_box
from estate_market_gallery import cloth_flag, hanging_ivy, wall_roof
from estate_woodland import OAK_BARK, bark_tube, foliage
from princess_estate import arched, beam, ellipse, loft, mat, mesh, point, box


garden_stone = [mat("Canal limestone garden " + c,c,.86) for c in ("b5ac94","d7cead","c9c3a6","bdbca7")]
garden_lime = mat("Lime plaster garden","d9d3b7",.86)
sage = mat("Oil-painted sage timber","566e4f",.81)
sage_high = mat("Sage brushed edging","77896c",.8)
green_tiles = [mat("Weathered green tile "+c,c,.78) for c in ("566f5f","5c7764","6c8064","4d655d")]
wood_tiles = [mat("Weathered workshop slate "+c,c,.82) for c in ("574d52","635350","725f55","4d474a")]
maple_paints = [mat("Sunset maple foliage "+c,c,.83) for c in ("974435","af5337","cb6638","db823f","e59c46")]
guild_canvas = mat("Weathered rust red guild cloth","834a43",.85)
guild_canvas.use_backface_culling = False
canvas = mat("Unbleached awning linen","e1c49d",.93)
pottery = mat("Garden white glazed ceramic","c9b691",.65)
terracotta = mat("Weathered clay pot","a76b4a",.86)
warm_wood = mat("Fresh sawn softwood","bf9260",.85)
forge_coal = mat("Forge coals","f88b35",.74,.0,.48)
forge_light = mat("Bright forge embers","fbb950",.59,.0,1.8)
blueglass = mat("Armillary suspended blue glass","508db4",.30,.15,.05)
plant_paints = [mat("Garden foliage and blossoms "+c,c,.77) for c in (
    "487849","5f9851","82a156","5087bc","7fa7df","9bc4e9","f2e8cd","e3c878","bd5738","d98643")]
for paint in plant_paints+[canvas]:
    paint.use_backface_culling = False


def plants(x,y,z,count,radii,seed,palette):
    rng = random.Random(seed)
    vertices,faces,slots = [],[],[]

    def fan(center, axis, normal, contour, width, paint):
        start=len(vertices)
        across=axis.cross(normal).normalized()
        vertices.append(center+normal*width*.12)
        vertices.extend(center+(axis*u+across*v)*width for u,v in contour)
        faces.extend((start,start+1+j,start+1+(j+1)%len(contour)) for j in range(len(contour)))
        slots.extend([paint]*len(contour))

    leaf = ((-.92,0),(-.48,-.43),(.30,-.30),(1,0),(.34,.29),(-.44,.45))
    petals = tuple((math.cos(i*math.pi/5)*(1.0 if i%2==0 else .67),
                    math.sin(i*math.pi/5)*(1.0 if i%2==0 else .67)) for i in range(10))
    for i in range(count):
        turn = rng.uniform(0,math.tau)
        spread = math.sqrt(rng.random())
        height = rng.uniform(.21,.56)*(1.0-spread*.52)*radii[2]
        root = point(x+math.cos(turn)*spread*radii[0],y,z+math.sin(turn)*spread*radii[1])
        for side in (-1,1):
            angle=turn+side*rng.uniform(.62,2.2)
            axis=point(math.cos(angle),rng.uniform(.25,.70),math.sin(angle)).normalized()
            size=rng.uniform(.10,.19)*radii[2]
            fan(root+axis*size*.65+Vector((0,0,height*.58)),axis,Vector((0,0,1)),leaf,size,rng.randrange(3))
        if not palette:
            continue
        color = rng.choice(palette)
        tip = root+Vector((0,0,height))
        petals_per_head = 7 if 3<=color<=5 else 1
        for j in range(petals_per_head):
            ray=turn+j*math.tau/petals_per_head
            offset=.078*radii[2] if petals_per_head>1 else 0
            at=tip+point(math.cos(ray)*offset,rng.uniform(-.022,.058)*radii[2],math.sin(ray)*offset)
            normal=point(math.cos(ray)*.45,1.0,math.sin(ray)*.45).normalized()
            axis=point(math.sin(ray),0,-math.cos(ray))
            fan(at,axis,normal,petals,(.054 if petals_per_head>1 else .094)*radii[2],color)
            if color==6:
                fan(at+normal*.006,axis,normal,petals,.027*radii[2],7)
    spray = mesh("Individually shaped leaves and flowers",vertices,faces,plant_paints[0],True)
    for paint in plant_paints[1:]:
        spray.data.materials.append(paint)
    for face,slot in zip(spray.data.polygons,slots):
        face.material_index = slot


def pot(x,z,r,h,seed,autumn=False):
    loft("Thrown ceramic planter",[(x,-.02,z,r*.61,r*.61),(x,.07,z,r*.72,r*.72),
         (x,h*.77,z,r*.96,r*.96),(x,h*.86,z,r,r),(x,h,z,r*1.036,r*1.036),
         (x,h+.01,z,r*.88,r*.88),(x,h*.84,z,r*.84,r*.84)],terracotta if autumn else pottery,22)
    loft("Recessed planter loam",[(x,h*.82,z,r*.80,r*.80),(x,h*.87,z,r*.84,r*.84)],shade,16)
    if autumn:
        for i in range(4):
            angle=i*math.tau/4
            beam("Potted maple branch",(x,h*.92,z),
                 (x+math.cos(angle)*r*.54,h+r*1.83,z+math.sin(angle)*r*.54),.042,oak,6)
        plants(x,h+r*.67,z,35,(r*1.23,r*1.15,r*2.5),seed,(8,8,9,7))
    else:
        plants(x,h*.89,z,24,(r*.92,r*.91,r*1.85),seed,(3,4,5,6))


def awning(x,y,z,width,depth,paint):
    verts,faces = [],[]
    for j in range(11):
        v=j/10
        for i in range(17):
            u=(i/16-.5)
            drop=-.33*v-.19*math.sin(v*math.pi)-.26*v**9
            verts.append(point(x+width*u,y+drop+.071*math.cos(u*math.tau*3)*v**2,z+depth*v))
    for j in range(10):
        for i in range(16):
            v=j*17+i
            faces.append((v,v+1,v+18,v+17))
    mesh("Sagging linen shop awning",verts,faces,paint,True)
    for side in (-1,1):
        timber("Awning oak arm",(x+side*width*.48,y-.79,z),(x+side*width*.48,y-.49,z+depth),.075,.074,sage)


def garden_shop():
    w,d=7.24,6.35
    plinth(w,d,.2)
    box("Sage shop plaster infill",(0,2.87,0),(w,5.74,d),garden_lime,.055)
    box("Dressed limestone lower footing",(0,.27,0),(w+.17,.56,d+.20),garden_stone[2],.046)
    for end in (-1,1):
        z=end*d*.504
        for x in (-3.53,-.94,1.42,3.53):
            box("Painted vertical half-timber",(x,3.12,z),(.23,5.25,.22),sage,.031)
        for y in (.57,2.92,5.69):
            box("Painted sill and tie beam",(0,y,z),(w+.21,.23,.24),sage,.033)
        for side in (-1,1):
            timber("Curved-silhouette upper diagonal",(side*3.40,3.05,z),
                   (side*2.44,5.61,z),.21,.23,sage_high)
        if end>0:
            window(-2.22,4.17,z+.11,1.08,1.39)
            window(2.41,4.19,z+.11,1.01,1.31)
            window(.24,1.65,z+.15,1.92,1.70,False)
            box("Boarded garden shop door",(-2.23,1.33,z+.17),(1.35,2.55,.20),sage,.034)
            for j in range(6):
                box("Beaded door boards",(-2.79+j*.22,1.29,z+.284),(.012,2.32,.029),sage_high,.005)
            ellipse("Brass garden door pull",(-1.83,1.31,z+.34),(.061,.063,.039),brass,10)
    roof(0,5.75,0,w+.92,d+.84,2.42,green_tiles,garden_lime)
    awning(.18,2.76,3.31,3.87,1.15,canvas)
    window_box(2.40,3.38,3.35,1.42,168)
    hanging_ivy(-3.26,3.45,4.58,2.50,7)
    pot(-2.96,3.70,.44,.69,217)
    pot(2.20,3.81,.42,.46,395)
    export("atlas_garden_sage_shop")


def garden_house():
    plinth(7.56,6.16,.2)
    box("Pale limestone garden residence",(0,2.73,0),(7.56,5.50,6.16),garden_stone[2],.072)
    box("Irregular lower garden wing",(-4.62,1.71,-.13),(3.36,3.56,5.74),garden_lime,.063)
    box("Moulded string course",(0,3.16,3.10),(7.61,.23,.37),garden_stone[1],.034)
    for x in (-3.68,3.67):
        for j in range(8):
            box("Staggered wall quoin",(x,.33+j*.66,3.10),(.56+(j%2)*.19,.62,.19),garden_stone[(j+1)%4],.041)
    arched("Fanlight above a garden door",1.63,.04,3.16,1.25,2.01,.24,glass)
    box("Arched doorway lower leaves",(1.63,1.04,3.28),(1.18,1.99,.127),sage,.027)
    for x,y in ((-1.75,3.62),(1.45,3.57),(-1.72,1.01)):
        arched("Leaded garden casement",x,y,3.11,1.13,1.13,.16,glass)
        window_box(x,y-.15,3.31,1.51,124+round(x+y))
    arched("Low wing arched opening",-4.90,.30,2.79,1.33,1.54,.24,glass)
    roof(0,5.56,0,8.22,6.95,2.01,green_tiles,garden_stone[1])
    roof(-4.62,3.57,-.13,3.94,6.43,.99,green_tiles,garden_lime)
    box("Pale chimney",(2.47,6.97,-1.11),(.82,2.24,.91),garden_stone[2],.04)
    box("Chimney cap",(2.47,8.06,-1.11),(1.04,.18,1.08),garden_stone[1],.04)
    hanging_ivy(1.56,3.31,3.17,1.47,1421)
    hanging_ivy(-3.49,3.32,4.84,2.43,121)
    pot(-4.32,3.15,.40,.53,629)
    export("atlas_garden_limestone_house")


def garden_bed():
    box("Raised prepared flowerbed",(0,.09,0),(3.27,.31,1.60),shade,.053)
    rng=random.Random(436)
    for side in (-1,1):
        for i in range(7):
            box("Individually dressed low planter curb",((i-3)*.482,.15,side*.75),
                (.467,.38+rng.uniform(-.022,.02),.27),garden_stone[(i+side)%4],.043)
        for j in range(3):
            box("Dressed planter end block",(side*1.598,.15,(j-1)*.43),(.25,.38,.417),garden_stone[j],.043)
    for i in range(7):
        plants((i-3)*.396,.29,math.sin(i*2.04)*.20,14,(.53,.45,1.12),
               740+i*51,(3,4,5) if i%3!=2 else (6,6,7))
    export("atlas_garden_blue_white_bed")


def ring(name,center,radius,tube,tilt):
    verts,faces = [],[]
    hub=point(*center)
    for j in range(48):
        a=math.tau*j/48
        for i in range(8):
            b=math.tau*i/8
            r=radius+tube*math.cos(b)
            verts.append(hub+tilt @ point(r*math.cos(a),r*math.sin(a),tube*math.sin(b)))
    for j in range(48):
        for i in range(8):
            m,n=(j+1)%48,(i+1)%8
            faces.append((j*8+i,m*8+i,m*8+n,j*8+n))
    mesh(name,verts,faces,brass,True)


def armillary():
    for z in (-.48,.42):
        arched("Double moulded garden arch",0,.18,z,3.99,3.87,.47,garden_stone[2],True)
    for side in (-1,1):
        x=side*2.32
        for j in range(7):
            box("Fine-jointed limestone arch shaft",(x,.44+j*.54,0),(.68,.528,1.14),garden_stone[(j+1)%4],.033)
        box("Arch base and capital",(x,.20,0),(.93,.36,1.35),garden_stone[1],.051)
        box("Arch moulded springer",(x,3.93,0),(.91,.28,1.23),garden_stone[1],.047)
    box("Chamfered plinth for bronze instrument",(0,.20,0),(1.78,.40,1.42),garden_stone[2],.067)
    loft("Carved pedestal",[(0,.40,0,.54,.50),(0,.72,0,.36,.28),(0,1.31,0,.28,.25),
                            (0,1.51,0,.62,.59)],garden_stone[1],12,False)
    ring("Tilted celestial meridian",(0,3.10,0),1.34,.059,Quaternion(Vector((0,1,0)),.36))
    ring("Intersecting equatorial ring",(0,3.10,0),1.19,.051,Quaternion(Vector((1,0,0)),1.26))
    ring("Inner sighting arc",(0,3.10,0),.94,.039,Quaternion(Vector((0,0,1)),1.11))
    beam("Bronze axial rod",(0,1.49,0),(0,4.53,0),.083,brass,10)
    loft("Faceted azure pendant",[(0,2.23,0,.014,.014),(0,2.78,0,.47,.39),
                                 (0,3.41,0,.39,.34),(0,4.09,0,.009,.009)],blueglass,8,False)
    hanging_ivy(2.21,.65,4.04,3.16,922)
    hanging_ivy(-2.19,.61,5.23,1.72,453)
    for x in (-1.16,1.06):
        plants(x,5.88,.10,24,(.65,.45,.99),185+round(x*16),(6,7))
    export("atlas_garden_armillary")


def work_frame(span,depth):
    for x in (-span*.48,0,span*.48):
        box("Squared foundation shoe",(x,.15,depth*.42),(.57,.31,.55),garden_stone[0],.033)
        box("Craftsman's post",(x,1.77,depth*.42),(.31,3.10,.30),cedar,.027)
        for side in (-1,1):
            if x*side>span*.43:
                continue
            timber("Mortised brace",(x,2.42,depth*.42),(x+side*.79,3.30,depth*.42),.21,.21,oak)
    box("Continuous open-front lintel",(0,3.36,depth*.42),(span,.30,.29),oak,.039)
    box("Oaken sole plate",(0,.135,-depth*.44),(span,.27,.32),cedar,.028)
    box("Rubble and plaster rear wall",(0,1.67,-depth*.46),(span,3.33,.36),garden_lime,.036)
    wall_roof(0,3.45,0,span+.60,depth+.67,1.66,wood_tiles)


def workshop():
    w,d=10.08,5.24
    work_frame(w,d)
    box("Blacksmith chimney",(-2.32,2.98,-1.34),(1.90,6.20,1.57),stone[2],.056)
    box("Chimney cap of split limestone",(-2.32,6.02,-1.34),(2.12,.23,1.78),stone[1],.043)
    box("Hearth stone",(-2.32,.29,-1.12),(2.93,.62,1.96),stone[0],.051)
    box("Soot-black recess",(-2.32,1.03,-.052),(1.86,1.06,.156),shade,.041)
    arched("Dressed hearth opening",-2.32,.51,.07,1.69,.52,.33,stone[1],True)
    rng=random.Random(143)
    for i in range(17):
        ellipse("Glowing bed of coals",(-2.32+rng.uniform(-.69,.69),.61+rng.uniform(-.02,.13),
                rng.uniform(.16,.33)),(.12,.055,.16),forge_light if i%4==0 else forge_coal,7)
    loft("Maple stump under the anvil",[(-2.32,-.05,1.08,.45,.43),(-2.32,.80,1.08,.42,.41)],oak,14,False)
    box("Blacksmith anvil foot",(-2.32,.86,1.08),(.62,.18,.47),iron,.043)
    box("Forged anvil and face",(-2.29,1.05,1.08),(1.14,.28,.45),iron,.084)
    loft("Tapered anvil horn",[(-2.78,1.08,1.08,.19,.18),(-3.01,1.15,1.08,.12,.12),
                              (-3.29,1.16,1.08,.021,.025)],iron,8,False)
    box("Tool rail across the workbench",(2.34,2.34,-2.15),(3.67,.19,.13),oak,.02)
    for n in range(7):
        x=1.0+n*.44
        timber("Forged hanging chisel or hammer",(x,1.60+(n%2)*.18,-2.00),(x,2.28,-1.97),.063,.068,iron)
        box("Hammer or chisel head",(x,1.59+(n%2)*.19,-1.96),(.21,.14,.14),iron,.016)
    box("Worn bench worktop",(2.39,1.12,-1.64),(3.64,.17,.85),warm_wood,.036)
    for x in (.84,3.94):
        box("Workbench trestle",(x,.56,-1.64),(.22,1.02,.67),cedar,.026)
    awning(-2.23,3.13,2.31,4.20,1.11,canvas)
    timber("Forged guild-banner rod",(1.56,3.07,2.58),(3.10,3.07,2.58),.07,.07,iron)
    cloth_flag(2.32,3.02,2.60,.53,1.65,guild_canvas,.12)
    pot(-4.90,2.76,.46,.66,366,True)
    pot(4.82,2.55,.46,.58,767,True)
    export("atlas_workshop_forge")


def lumber_shed():
    w,d=8.56,4.27
    work_frame(w,d)
    for x in (-2.11,2.08):
        for y in (.33,1.23,2.07):
            box("Cross-braced timber rack shelf",(x,y,-.36),(3.71,.16,2.31),oak,.024)
            for i in range(3):
                for j in range(4):
                    if (j==3 and (i+int(y*3))%2==0):
                        continue
                    length=2.26+.45*math.sin(x+y*4+i*6+j)
                    box("Stack of sorted planed lumber",(x+math.sin(i+3*j)*.10,y+.15+i*.128,
                        -.96+j*.42),(length,.115,.358),warm_wood if j%3 else cedar,.011)
        for side in (-1,1):
            box("Storage rack upright",(x+side*1.77,1.24,.83),(.19,2.49,.20),cedar,.017)
    pot(3.91,2.30,.42,.63,233,True)
    export("atlas_workshop_lumber")


def mill_tower():
    plinth(5.25,5.85,.2)
    box("Dressed limestone mill tower",(0,4.08,0),(5.25,8.28,5.85),garden_stone[2],.061)
    for z in (-2.96,2.96):
        for x in (-2.49,2.49):
            for i in range(10):
                box("Projecting mill corner quoin",(x,.38+i*.77,z),(.57+(i%2)*.23,.738,.20),garden_stone[i%4],.032)
    for x in (-1.54,1.54):
        window(x,6.69,2.98,.92,1.31,False)
    box("Projecting timber mill upper floor",(0,8.92,0),(5.65,1.75,6.07),garden_lime,.042)
    for x in (-2.78,-.83,.83,2.78):
        box("Upper loft upright",(x,8.86,3.08),(.18,1.66,.19),oak,.023)
    roof(0,9.71,0,6.57,6.84,1.69,wood_tiles,garden_lime)
    hanging_ivy(2.23,3.14,4.37,2.57,452)
    export("atlas_workshop_watermill")


def waterwheel():
    for z in (-.73,.73):
        for i in range(18):
            a=i*math.tau/18
            b=(i+1)*math.tau/18
            timber("Oak wheel felloe",(2.99*math.cos(a),2.99*math.sin(a),z),
                   (2.99*math.cos(b),2.99*math.sin(b),z),.27,.22,cedar)
            if i%2==0:
                timber("Tapered radial wheel spoke",(.24*math.cos(a),.24*math.sin(a),z),
                       (2.98*math.cos(a),2.98*math.sin(a),z),.21,.24,oak)
            middle=(a+b)*.5
            paddle=box("Radial water paddle",(2.86*math.cos(middle),2.86*math.sin(middle),0),(.36,.128,1.66),warm_wood,.019)
            paddle.rotation_euler.z=middle
        loft("Iron-bound hub",[(0,0,z-.24,.46,.46),(0,0,z+.24,.46,.46)],iron,14,False)
    loft("Oak waterwheel axle",[(0,0,-1.04,.28,.28),(0,0,1.14,.28,.28)],oak,16,False)
    export("atlas_workshop_waterwheel")


def autumn_maple():
    rng=random.Random(6984)
    bark_tube("Maple trunk",[(0,-.22,0,.38),(-.15,1.12,0,.32),(-.19,2.38,.09,.26),
              (.17,3.65,.15,.18),(.49,4.92,.19,.076),(.67,5.72,.12,.016)],OAK_BARK,.32,15)
    tufts=[]
    for i in range(12):
        angle=i*2.399963
        start=Vector((-.11,1.94+i*.19,.08))
        outward=Vector((math.cos(angle),0,math.sin(angle)))
        middle=start+outward*rng.uniform(.65,1.15)+Vector((0,.71,0))
        end=middle+outward*rng.uniform(.82,1.39)+Vector((0,1.19,0))
        bark_tube("Open maple scaffold",[(*start,.123),(*middle,.085),(*end,.017)],OAK_BARK,.72+i,10)
        for j in range(5):
            pos=middle.lerp(end,.40+j*.14)
            ray=angle+(-1 if j%2 else 1)*.74
            leaf=pos+Vector((math.cos(ray)*.81,.34+j*.082,math.sin(ray)*.81))
            bark_tube("Tapered maple twig",[(*pos,.037),(*leaf,.006)],OAK_BARK,.12+j,7)
            tufts.append((*leaf,rng.uniform(.63,1.18),rng.uniform(.43,.72),rng.uniform(.60,1.06),37))
    foliage(tufts,maple_paints)
    export("atlas_workshop_autumn_maple")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    garden_shop()
    garden_house()
    garden_bed()
    armillary()
    workshop()
    lumber_shed()
    mill_tower()
    waterwheel()
    autumn_maple()
