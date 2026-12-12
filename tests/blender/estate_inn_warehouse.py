"""Original lantern inn, waterside loading arcade and quay props."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from estate_garden_workshops import garden_stone, plants, pot
from estate_harbor_town import brass, cedar, endgrain, export, glass, iron, lime, oak, on_side
from estate_harbor_town import roof, rope, shade, timber, window, window_box
from estate_market_gallery import cloth_flag, hanging_ivy, wall_roof
from estate_old_town import masonry_ring
from estate_roofs_library import bench, blue_tile, chalk
from princess_estate import arched, beam, box, ellipse, loft, mat, mesh, point


board_paints = [mat("Weathered dock boards "+c,c,.87) for c in ("785b42","947253","806146","644c39")]
canvas = mat("Unbleached cargo cloth","c1b198",.93)
indigo = mat("Woven blue warehouse banner","456084",.89)
lavender = [mat("Lavender bud "+c,c,.84) for c in ("6e6fb3","9681c2","aa94ca")]
indigo.use_backface_culling = False
canvas.use_backface_culling = False


def rounded_door(x,bottom,z,width,spring):
    radius=width*.5
    board_width=width/9
    for i in range(9):
        left=x-radius+i*board_width+.010
        right=left+board_width-.020
        heights=[bottom+spring+math.sqrt(max(0,radius*radius-(u-x)**2)) for u in (left,right)]
        faces=[point(px,y,pz) for pz in (z,z+.095) for px,y in
               ((left,bottom),(right,bottom),(right,heights[1]),(left,heights[0]))]
        mesh("Segmented curved oak entry leaf",faces,
             [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],board_paints[i%4])
    arched("Carved limestone frame at the inn entrance",x,bottom,z+.041,width,spring,.26,chalk[1],True)
    for y in (.49,1.00,1.58):
        box("Blacksmith-made iron hinge strap",(x-width*.26,bottom+y,z+.14),(width*.35,.084,.068),iron,.014)
    ellipse("Bronze knocker back plate",(x+width*.23,bottom+.98,z+.135),(.101,.128,.036),brass,13)


def inn():
    width,depth=10.10,7.70
    box("Deep limestone ground storey",(0,1.48,0),(width,3.80,depth),chalk[2],.071)
    box("Wide jettied rooms above the inn",(0,4.84,0),(width+.37,3.26,depth+.29),lime[0],.058)
    for face in (-1,1):
        front=face*(depth*.5+.16)
        for x in (-4.96,-2.52,0,2.52,4.96):
            box("Exposed blackened timber post",(x,4.93,front),(.21,3.05,.21),oak,.026)
        for y in (3.37,3.65,6.41):
            box("Continuous storey oak rail",(0,y,front),(width+.50,.224,.213),cedar,.033)
        for x in (-4.74,-.14,4.74):
            direction=1 if x<0 else -1
            timber("Pegged diagonal coat brace",(x,3.83,front+.041),
                   (x+direction*.68,5.08,front+.040),.19,.18,oak)
        if face>0:
            for j,x in enumerate((-3.48,-1.23,2.88)):
                window(x,5.05,front+.12,1.28,1.55,j%2==0)
                window_box(x,4.06,front+.38,1.54,265+j)
    for j,x in enumerate((-3.72,3.35)):
        arched("Warm inn sash at ground level",x,.88,3.88,1.29,1.52,.20,glass)
        window_box(x,.69,4.10,1.61,476+j*10)
        hanging_ivy(x,4.19,3.70 if x<0 else 3.40,2.34,117+j*84)
    rounded_door(-.43,.58,3.901,1.98,1.45)
    for j in range(3):
        top=.20+j*.191
        box("Worn half-moon entry step",(-.43,top*.50,5.52-j*.393),(3.44-j*.16,top,.495),chalk[(j+1)%4],.045)
    box("Stone porch landing",(-.43,.281,4.48),(3.11,.561,1.28),chalk[1],.046)
    for side in (-1,1):
        x=-.43+side*1.52
        box("Dressed pedestal under the inn verandah post",(x,1.08,4.67),(.53,1.10,.53),chalk[2],.053)
        box("Hewn oak porch post",(x,2.52,4.69),(.255,2.14,.255),oak,.037)
        timber("Exposed porch bracket",(x,2.65,4.69),(x-side*.73,3.51,4.67),.185,.22,cedar)
        pot(x+side*.36,4.44,.41,.53,694+side)
    roof(-.43,3.57,4.36,3.93,2.52,1.24,blue_tile)
    wall_roof(0,6.48,0,width+.82,depth+.98,2.39,blue_tile)
    box("Upstanding gabled inn bay",(-2.12,6.58,2.61),(4.70,1.68,3.06),lime[0],.039)
    roof(-2.12,7.28,2.60,5.13,3.48,2.12,blue_tile,lime[0])
    window(-2.12,7.19,4.13,1.17,1.43)
    box("Inn chimney built in alternating courses",(3.34,7.80,-.96),(.97,3.17,1.10),chalk[2],.048)
    box("Stepped weathered chimney cap",(3.34,9.41,-.96),(1.19,.23,1.28),chalk[1],.049)
    cloth_flag(1.94,3.96,4.20,.46,1.62,indigo,.08)
    # The market approach sees both the rear and the gable. The entrance
    # remains on the courtyard, with recessed sashes and fabric on the lane.
    for angle, outer, bays in [(math.pi, depth*.5, (-3.71,-1.25,1.25,3.71)),
                               (-math.pi*.5, width*.5, (-2.56,0,2.56)),
                               (math.pi*.5, width*.5, (-2.56,0,2.56))]:
        before = set(bpy.context.scene.objects)
        for x in bays:
            window(x,4.91,outer+.24,1.29,1.59,False)
            craft.planter(x,3.93,outer+.56,1.50)
            window(x,1.56,outer+.083,1.06,1.41,False)
            craft.awning(x,2.76,outer+.19,1.91)
        if angle != math.pi:
            for x in (-3.81,-1.28,1.28,3.81):
                box("Inn gable stud",(x,4.84,outer+.20),(.19,3.22,.18),oak,.016)
            for y in (3.32,3.61,6.33):
                box("Gable sill",(0,y,outer+.19),(depth+.23,.18,.21),cedar,.019)
            for side in (-1,1):
                timber("Loft brace",(side*3.49,6.56,outer+.47),(side*.63,8.29,outer+.47),.135,.124,oak)
            window(0,7.22,outer+.50,.80,1.01,False)
        craft.turn_since(before,angle)
    export("atlas_inn_courtyard_house")


def gate_shape(radius,spring,rise,band,depth):
    height=spring+rise+band+.17
    for side in (-1,1):
        x=side*(radius+band*.49)
        box("Weathered arch foot",(x,.17,0),(band+.29,.33,depth+.24),chalk[2],.067)
        for j in range(6):
            step=spring/6
            box("Tool-cut stone gateway jamb",(x,(j+.50)*step,0),(band+.12,step-.02,depth),chalk[(j+side)%4],.052)
        box("Wide springing stone of the gateway",(x,spring,0),(band+.25,.23,depth+.14),chalk[0],.046)
    masonry_ring(0,depth*.50,spring,radius,rise,band,depth,height)
    masonry_ring(0,-depth*.50+.03,spring,radius,rise,band,.110,height)


def entrance_gate():
    gate_shape(3.05,2.62,2.88,.51,1.12)
    for j,x in enumerate((-3.25,-2.94,2.96,3.34)):
        hanging_ivy(x,.67,5.30+(j%2)*.65,2.18+j*.23,287+j*36)
    for x in (-1.48,.58,1.51):
        plants(x,5.97,.38,24,(.50,.39,1.17),533+round(x*13),(6,7))
    export("atlas_inn_ivy_gate")


def covered_gallery():
    width,depth=21.4,4.16
    for x in (-10.15,-5.08,0,5.08,10.15):
        for z in (-1.69,1.66):
            box("Square stone shoe below a courtyard gallery post",(x,.21,z),(.58,.43,.55),chalk[0],.043)
            box("Gallery full-height oak upright",(x,1.68,z),(.249,2.61,.252),oak,.027)
            for side in (-1,1):
                end=x+side*.79
                if abs(end)<10.59:
                    timber("Splayed oak knee brace below the gallery roof",(x,2.12,z),
                           (end,3.07,z),.18,.205,cedar)
    for z in (-1.69,1.66):
        box("Pegged double longitudinal beam at the eave",(0,3.08,z),(width,.26,.256),cedar,.033)
    for j in range(27):
        x=(j-13)*.793
        timber("Exposed gallery tie rafter",(x,3.15,-2.06),(x,3.15,2.08),.116,.196,oak)
    for i,x in enumerate((-7.63,-2.54,2.54,7.63)):
        bench(x,-.90,3.38)
        for turn in (-1,1):
            timber("Crossed wooden guard for the gallery's rear edge",(x+2.40*turn,.26,-1.72),
                   (x-2.40*turn,1.04,-1.72),.093,.128,cedar)
        box("Gallery rear oak handrail",(x,1.10,-1.71),(4.84,.15,.17),oak,.029)
        if i in (0,3):
            z=1.57
            loft("Suspended wicker flower basket",[(x,2.26,z,.13,.13),(x,2.35,z,.28,.28),
                    (x,2.51,z,.37,.36)],board_paints[1],16)
            for side in (-1,1):
                beam("Thin basket suspension rope",(x+side*.29,2.49,z),(x,3.11,z),.030,rope)
            plants(x,2.53,z,49,(.46,.43,1.24),432+i*2,(6,6,7))
    wall_roof(0,3.21,0,width+.45,depth+.55,1.58,blue_tile)
    export("atlas_inn_oak_gallery")


def lavender_bed():
    box("Lavender bed loam",(0,.154,0),(2.85,.27,1.26),shade,.03)
    for side in (-1,1):
        for j in range(6):
            box("Curved pale bed edge",((j-2.5)*.47,.15,side*.66),(.45,.34,.23),garden_stone[(j+side)%4],.035)
        for j in range(3):
            box("Low limestone planter end",(side*1.35,.15,(j-1)*.38),(.27,.34,.36),garden_stone[j],.040)
    rng=random.Random(4791)
    plants(.1,.28,0,88,(1.26,.62,1.0),4133,(3,4,6))
    for j in range(23):
        x=rng.uniform(-1.14,1.14)
        z=rng.uniform(-.45,.45)
        y=rng.uniform(.60,.96)
        tilt=rng.uniform(-.12,.12)
        beam("Lavender upright green stem",(x,.39,z),(x+tilt,y,z),.018,board_paints[1],5)
        for i in range(4):
            foot=y-.237+i*.053
            size=.052-.007*i
            loft("Small tapered lavender buds",[(x+tilt,foot,z,size,size),
                 (x+tilt,foot+.041,z,size*.55,size*.56)],lavender[(j+i)%3],6)
    export("atlas_inn_lavender_bed")


def load_door(x,z):
    width=3.81
    box("Dark recess behind the loading doors",(x,1.90,z),(width+.27,3.67,.22),shade,.034)
    for i in range(14):
        dx=(i-6.5)*.258
        box("Tall adzed cargo door board",(x+dx,1.81,z+.119),(.247,3.44,.15),
            board_paints[(i*13)%4],.025)
        if i in (1,5,8,12):
            for y in (1.07,2.38):
                box("Square nails in the hand-forged rail",(x+dx,y,z+.245),(.067,.071,.039),iron,.012)
    for y in (.49,2.44,3.37):
        box("Horizontal rubbed loading-door rail",(x,y,z+.20),(width,.169,.153),oak,.023)
    for side in (-1,1):
        timber("Diagonal cargo door brace",(x+side*.16,.55,z+.222),
               (x+side*1.60,2.39,z+.222),.166,.136,cedar)
        ellipse("Dark round cargo door handle",(x+side*.21,1.20,z+.295),(.072,.111,.043),iron,12)


def storehouse():
    length=34.8
    span=5.80
    for j in range(7):
        x=-length*.5+j*span
        for h in range(5):
            box("Full-width lime-stone arcade pier course",(x,.27+h*.497,3.21),
                (.71,.480,1.06),chalk[(j+h)%4],.042)
        box("Moulded pier impost for the waterside arch",(x,2.59,3.21),(.91,.23,1.19),chalk[1],.045)
        box("Pier footing near the quay",(x,.084,3.21),(.88,.21,1.20),chalk[2],.037)
    box("Continuous boarded wall above the rubble plinth",(0,2.03,-3.25),(length,4.20,.43),board_paints[0],.038)
    box("Plank infill tight below the warehouse eave",(0,4.48,-3.24),(length,.80,.47),board_paints[2],.036)
    box("Continuous oak wall plate under the roof lining",(0,4.70,-3.02),(length,.247,.25),oak,.027)
    box("Rubblestone toe guard under the warehouse load doors",(0,.28,-3.15),(length,.57,.63),chalk[2],.053)
    for j in range(6):
        x=(j-2.5)*span
        masonry_ring(x,3.51,2.58,2.50,1.93,.31,.80,4.86)
        load_door(x,-2.98)
        for corner in (-1,1):
            board_x=x+corner*2.77
            box("Deep warehouse oak corner upright",(board_x,2.39,-3.08),(.19,4.79,.21),oak,.027)
            timber("Knee brace for alternating oak roof bays",(board_x,3.23,2.58),
                   (board_x-corner*.86,4.56,2.65),.229,.26,cedar)
        for offset in (-1.64,0,1.64):
            timber("Soffit tie beam over the warehouse path",(x+offset,4.70,-3.03),
                   (x+offset,4.70,3.49),.18,.34,oak)
        if j%2==0:
            cloth_flag(x+.97,4.45,-2.61,.46,1.77,indigo,.123)
            hanging_ivy(x+2.45,3.63,4.85,2.47,587+j*83)
    for n in range(18):
        z=-3.2+n*.397
        box("Continuous wood soffit lining",(0,4.82,z),(length+.30,.12,.382),board_paints[n%4],.017)
    wall_roof(0,4.94,.14,length+.64,7.65,1.76,blue_tile)
    on_side(lambda: gate_shape(3.04,2.35,2.09,.42,.69),-17.13,math.pi*.5)
    export("atlas_warehouse_waterside_arcade")


def cask(x,z,scale):
    rows=[(.015,.298),(.107,.355),(.295,.390),(.52,.408),(.78,.375),(.954,.331)]
    verts=[point(x+r*scale*math.cos(a),y*scale,z+r*scale*math.sin(a)) for y,r in rows
           for a in (math.tau*i/18 for i in range(18))]
    quads=[]
    for j in range(5):
        for i in range(18):
            k=(i+1)%18
            quads.append((j*18+i,j*18+k,(j+1)*18+k,(j+1)*18+i))
    barrel=mesh("Curved jointed oak barrel staves",verts,quads+[tuple(range(90,108))],board_paints[0],True)
    for paint in board_paints[1:]:
        barrel.data.materials.append(paint)
    for i,face in enumerate(barrel.data.polygons):
        face.material_index=(i%18)%4
    for y,r in ((.213,.380),(.720,.393)):
        loft("Hammered iron barrel hoop",[(x,y*scale,z,r*scale,r*scale),
             (x,(y+.051)*scale,z,r*scale,r*scale)],iron,22,False)


def crate(x,y,z,w,h,d):
    box("Scratched timber packing box",(x,y+h*.5,z),(w,h,d),board_paints[1],.041)
    for side in (-1,1):
        for q in (-.44,.44):
            box("Mitred packing frame rail",(x+side*w*.478,y+h*(q+.50),z),(.10,.078,d+.06),oak,.014)
        f=z+side*(d*.50+.037)
        for i in range(5):
            box("Narrow split between packing planks",(x+(i-2)*w*.16,y+h*.50,f),(.018,h*.86,.045),board_paints[3],.006)
        timber("Cross-stiffened crate face",(x-w*.45,y+h*.12,f),(x+w*.45,y+h*.91,f),.078,.073,cedar)


def cargo():
    crate(-.43,0,0,.88,.74,.78)
    crate(-.39,.74,-.12,.62,.39,.58)
    cask(.52,-.06,.89)
    verts,faces=[],[]
    for j in range(5):
        t=j/4
        for i in range(10):
            u=i/9
            verts.append(point(-.76+u*.75,1.15-.56*t*t+.022*math.cos(u*17+t),-.29+.65*t))
    for j in range(4):
        for i in range(9):
            k=j*10+i
            faces.append((k,k+1,k+11,k+10))
    mesh("Canvas rolled over the cargo",verts,faces,canvas,True)
    export("atlas_warehouse_courtyard_cargo")


def hoist():
    for x in (-.47,.47):
        box("Squared hoist anchorage",(x,.17,0),(1.10,.34,1.44),chalk[2],.055)
        box("Shipyard lifting mast",(x,2.43,0),(.27,4.61,.31),oak,.046)
        timber("Angled crane head spar",(x,3.77,-.07),(x,4.96,2.94),.26,.29,cedar)
        timber("Braced truss below the crane",(x,2.55,0),(x,4.74,2.28),.195,.217,oak)
    for y,z in ((3.55,-.02),(4.42,1.73),(4.90,2.64)):
        timber("Through-bolted cross member of the hoist",(-.65,y,z),(.66,y,z),.23,.23,oak)
    for i in range(2):
        x=(-1 if i else 1)*.124
        beam("Taut lifting line",(x,4.86,2.71),(x,1.89,2.72),.045,rope)
        beam("Sling leg across the load",(x,1.89,2.72),(x*2.4,1.33,2.72),.041,rope)
    crate(0,.79,2.70,.72,.65,.68)
    export("atlas_warehouse_quay_hoist")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    inn()
    entrance_gate()
    covered_gallery()
    lavender_bed()
    storehouse()
    cargo()
    hoist()
