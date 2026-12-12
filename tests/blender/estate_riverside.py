"""Build the original riverside mill, detachable undershot wheel and lookout."""

import math
import bpy
import random
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import beam, box, finish, loft, mat, mesh, point

RNG = random.Random(412489)
OAK = mat("Adzed river oak", "805137", .77)
OAK_CUT = [mat("Cedar plank " + str(i), color, .79) for i, color in enumerate(
    ("976941", "af7c4e", "9f734b", "bb8a55"))]
GRANITE = [mat("Ivory limestone river " + str(i), color, .89) for i, color in enumerate(
    ("9d9d8c", "a9ad9b", "92998c", "b6b3a4"))]
SHINGLES = [mat("Lichen on split slate " + str(i), color, .86) for i, color in enumerate(
    ("4e6261", "657670", "59675c", "67755c", "788366", "535d51"))]
PANEL = mat("Warm limewashed infill", "e2cead", .86)
IRON = mat("Mill forged iron", "535657", .50, .52)
GLASS = mat("Lead glass blue", "4c6769", .30, .07, .065)
DOOR = mat("Mill door recess", "4d382a", .92)
BRASS = mat("Worn lantern brass", "c49c54", .47, .43)
LIGHT = mat("Lookout lantern glass", "edbf78", .42, 0, .23)


def ashlar(first, last, bottom, courses, depth=.33, course=.29, width=.78):
    angle = math.atan2(last[1]-first[1],last[0]-first[0])
    span = math.dist(first,last)
    for row in range(courses):
        edge = 0.
        while edge < span-.035:
            amount = min(span-edge,width*RNG.uniform(.75,1.26))
            middle = edge+amount*.5
            x = first[0]+math.cos(angle)*middle
            z = first[1]+math.sin(angle)*middle
            block = box("Water dressed stone", (x,bottom+(row+.5)*course,z),
                        (max(.018,amount-.017),course-.013,depth+RNG.uniform(-.041,.047)),
                        RNG.choice(GRANITE), .045)
            block.rotation_euler.z = -angle
            edge += amount


def roof(cx, cz, length, half, eaves, rise):
    crest = eaves+rise
    for side in (-1,1):
        for row in range(round(half/.46)+1):
            end = min(half, row*.46+.54)
            start = row*.46
            if start>=end: continue
            for col in range(round(length/.71)+1):
                x = cx-length*.5+col*.71-(row%2)*.18
                left = max(cx-length*.5,x-.358)
                right = min(cx+length*.5,x+.358)
                if left>=right: continue
                z0,z1 = cz+side*start,cz+side*(end+.025*RNG.random())
                y0 = crest-rise*start/half+.033
                y1 = crest-rise*end/half+RNG.uniform(.017,.104)
                verts = [point(u,v,w) for u,v,w in [(left,y0,z0),(right,y0,z0),(right,y1,z1),(left,y1,z1),
                                                     (left,y0-.071,z0),(right,y0-.071,z0),(right,y1-.071,z1),(left,y1-.071,z1)]]
                faces = [(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(3,2,6,7),(0,3,7,4)]
                mesh("Hand split roof courses",verts,faces if side==-1 else [tuple(reversed(face)) for face in faces],RNG.choice(SHINGLES))
        for x in (cx-length*.5,cx+length*.5):
            beam("Scarf-jointed bargeboard",(x,crest-.06,cz),(x,eaves-.02,cz+side*half),.205,OAK)
        beam("Eave fascia",(cx-length*.5,eaves-.105,cz+side*half),(cx+length*.5,eaves-.105,cz+side*half),.204,OAK)
    beam("Rounded ridge cap",(cx-length*.5-.065,crest+.056,cz),(cx+length*.5+.065,crest+.056,cz),.197,SHINGLES[0],12)


def window(x,y,z,width=1.1):
    box("Deep window lining",(x,y,z),(width,1.12,.19),OAK,.054)
    box("Lead glass panes",(x,y,z-.114),(width-.17,.925,.049),GLASS,.015)
    for t in (-.30,0,.30):
        box("Window muntin",(x+t*width,y,z-.151),(.043,.96,.061),OAK_CUT[1],.009)
    box("Cross sash",(x,y,z-.147),(width-.105,.058,.067),OAK_CUT[0],.012)
    box("Stone drip edge",(x,y-.58,z-.12),(width+.212,.174,.39),GRANITE[2],.041)


def barrel(x,y,z,scale=1.):
    rows=[(x,y+h*scale,z,r*scale,r*scale) for h,r in [(0,.31),(.10,.37),(.42,.405),(.77,.36),(.83,.32)]]
    loft("Coopered oat barrel",rows,OAK_CUT[1],14,False)
    for h,r in [(.11,.369),(.66,.394),(.78,.362)]:
        band=[(x,y+(h-.032)*scale,z,r*scale,r*scale),(x,y+(h+.032)*scale,z,r*scale,r*scale)]
        loft("Riveted barrel hoops",band,IRON,14,False)


def mill():
    for a,b in [((-5.35,-3.05),(-1.1,-3.05)),((1.05,-3.05),(5.3,-3.05)),
                ((-5.35,3.08),(5.31,3.08)),((-5.34,-3.08),(-5.34,3.1)),((5.31,-3.08),(5.31,3.1))]:
        ashlar(a,b,-.74,15,.45,.287,.82)
    for x in (-5.3,5.3):
        for z in (-3.14,3.13):
            box("Limestone pier heel",(x,-.44,z),(.68,.76,.68),GRANITE[2],.068)
            beam("Corner oak framing",(x,.14,z),(x,4.20,z),.223,OAK)
    for x in (-5.3,5.3):
        for row in range(9):
            z=3.13*(1.-row/9)
            box("Lime infill inside gable",(x,3.53+row*.27,0),(.26,.282,z*2),PANEL,.012)
        for z in (-2.55,-1.29,0.,1.29,2.55):
            beam("Oak gable stud",(x,3.44,z),(x,5.80-abs(z)*.68,z),.16,OAK)
        beam("Sill tie beam",(x,3.43,-3.15),(x,3.43,3.15),.231,OAK)
    craft.roof(0,3.54,0,11.95,3.83,2.64,craft.MOSS)
    # The mill faces -Z. The wheel, shaft and porch remain in their original local frame.
    before=set(bpy.context.scene.objects)
    for x in (-2.87,2.87):
        craft.dormer(x,4.20,2.70,2.07,2.14,craft.MOSS)
        craft.planter(x,1.22,3.56,1.73)
    craft.roof(0,2.93,3.83,1.86,1.73,.89,craft.MOSS,across=True,infill=craft.LIME)
    craft.turn_since(before)
    for side in (-1,1):
        for y in (.61,3.25):
            box("Shore plate",(0,y,side*3.27),(10.92,.193,.22),craft.DARK)
        for x in (-5.15,-1.37,1.37,5.15):
            box("Jettied oak frame",(x,1.94,side*3.28),(.22,3.22,.25),OAK)
        for x in (-3.26,3.28):
            beam("Oak knee",(x*1.5,2.24,side*3.31),(x*1.18,3.32,side*3.31),.199,craft.DARK)
    for x in (-3.21,0,3.21):
        box("Mill casement",(x,1.91,3.29),(1.94,1.47,.188),OAK)
        box("Stream reflection",(x,1.91,3.40),(1.79,1.32,.045),craft.PANE)
        for k in (-1,0,1):
            box("Rebated muntin",(x+k*.413,1.91,3.43),(.053,1.38,.04),OAK,0)
        box("Glazing transom",(x,1.88,3.43),(1.94,.061,.04),OAK,0)
        craft.planter(x,1.19,3.55,1.61)
    craft.dormer(0,4.14,2.83,2.13,2.04,craft.MOSS)
    box("Dark plank door backing",(-.035,1.26,-3.08),(2.15,2.63,.21),DOOR,.053)
    for j in range(8):
        x=-.96+j*.269
        box("Vertical grain door board",(x,1.28,-3.207),(.253,2.43,.075),RNG.choice(OAK_CUT),.012)
    for x in (-1.155,1.16):
        box("Hand hewn jamb",(x,1.33,-3.17),(.25,2.74,.38),OAK,.039)
    box("Door lintel with drip edge",(0,2.74,-3.19),(2.64,.27,.46),OAK,.039)
    for y in (.66,1.92): box("Iron door strap",(-.43,y,-3.278),(1.32,.092,.033),IRON,.018)
    for x in (-3.28,3.22): window(x,1.88,-3.37,1.22)
    for i in range(14,23):
        y=i*.302
        for a,b in [((2.63,.27),(3.48,.27)),((2.63,1.15),(3.48,1.15)),
                    ((2.62,.27),(2.62,1.15)),((3.49,.27),(3.49,1.15))]:
            ashlar(a,b,y,1,.24,.29,.522)
    box("Chimney rain crown",(3.065,6.99,.71),(1.25,.242,1.19),GRANITE[1],.07)
    for x in (1.37,3.27,5.18):
        box("Canopy sandstone footing",(x,.16,-5.56),(.46,.39,.46),GRANITE[3],.049)
        beam("Covered porch column",(x,.31,-5.56),(x,2.62,-5.56),.216,OAK)
        beam("Curved oak knee brace",(x,1.97,-5.55),(x+.32,2.59,-5.55),.138,OAK_CUT[1])
    for i in range(5):
        a=1.05+i*.955
        for j in range(6):
            z=-3.2-j*.445
            y=3.33-j*.12
            box("Staggered porch slate",(a,y,z),(.96,.107,.49),RNG.choice(SHINGLES),.022).rotation_euler.x=.26
    beam("Porch fascia",(.67,2.63,-5.75),(5.88,2.63,-5.75),.24,OAK)
    for x,z,s in [(3.99,-4.89,1.11),(4.83,-3.94,.84),(2.96,-3.87,.77)]: barrel(x,0,z,s)
    beam("Shaft saddle",(-5.11,.58,-.4),(-7.44,.58,-.4),.27,OAK)
    finish("atlas_riverside_mill")


def wheel():
    radius=2.63
    for tooth in range(24):
        angle=math.tau*tooth/24
        for side in (-1,1):
            x=side*.53
            a=radius-.12
            b=radius+.115
            verts=[point(x+dx,math.cos(t)*r,math.sin(t)*r) for dx in (-.112,.112)
                   for t,r in [(angle-.131,a),(angle-.131,b),(angle+.131,b),(angle+.131,a)]]
            mesh("Scarfed rim segment",verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],RNG.choice(OAK_CUT))
            y,z=math.cos(angle)*radius,math.sin(angle)*radius
            bolt=box("Square hand-set rim nail",(x+side*.128,y,z),(.057,.073,.069),IRON,.008)
            bolt.rotation_euler.x=-angle
        blade=box("Beveled undershot paddle",(0,math.cos(angle)*2.44,math.sin(angle)*2.44),(1.11,.61,.156),RNG.choice(OAK_CUT),.044)
        blade.rotation_euler.x=-angle
    for i in range(10):
        t=i*math.tau/10
        for side in (-1,1):
            x=side*.535
            beam("Draw-bored oak spoke",(x,.23*math.cos(t),.23*math.sin(t)),(x,2.56*math.cos(t),2.56*math.sin(t)),.205,OAK,8)
    loft("Banded central hub",[(-.83,0,0,.34,.34),(.83,0,0,.34,.34)],OAK_CUT[0],18,False)
    for x in (-.66,.61):
        loft("Iron hub strap",[(x,0,0,.373,.373),(x+.067,0,0,.373,.373)],IRON,18)
    beam("Turned wheel shaft",(-1.14,0,0),(1.86,0,0),.293,OAK_CUT[2],16)
    finish("atlas_riverside_wheel")


def lookout():
    for x in (-2.82,2.82):
        for z in (-1.94,1.94):
            box("Sandstone post pad",(x,.23,z),(.60,.48,.62),GRANITE[3],.071)
            beam("Porch pillar",(x,.36,z),(x,2.87,z),.228,OAK,8)
            beam("Tenoned longitudinal brace",(x,2.12,z),(x*.78,2.80,z),.163,OAK_CUT[2])
            beam("Tenoned transverse brace",(x,2.12,z),(x,2.80,z*.68),.153,OAK_CUT[2])
    for z in (-1.94,1.94): beam("Upper lintel",(-3.12,2.79,z),(3.12,2.79,z),.263,OAK)
    craft.roof(0,2.92,0,6.66,2.36,1.53,craft.SEA)
    craft.finial(0,4.51,0,.64)
    for x in (-2.7,2.7):
        beam("Copper pendant arm",(x,2.61,-1.94),(x,2.44,-2.28),.047,BRASS)
        loft("Frosted candle case",[(x,2.00,-2.29,.09,.09),(x,2.06,-2.29,.125,.125),
                                  (x,2.34,-2.29,.125,.125),(x,2.39,-2.29,.075,.075)],LIGHT,6,False)
        for y in (2.005,2.388): box("Lantern crown",(x,y,-2.29),(.259,.052,.255),BRASS,.024)
    finish("atlas_riverside_lookout")


if __name__ == "__main__":
    mill()
    wheel()
    lookout()
    print("ESTATE_RIVERSIDE_ASSETS_OK")
