"""Original snowbound cottages, firs and frozen falls for the northern atlas."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import beam, box, finish, loft, mat, mesh, point
from estate_country import door, hung_lantern, window
from estate_riverside import GRANITE, OAK, OAK_CUT


RNG = random.Random(818990)
SNOW = [mat("Wind packed snow " + str(i), color, .87) for i, color in enumerate(
    ("f0f4f5", "d7e6ed", "ebeff1", "c5dbe7"))]
NEEDLES = [mat("Alpine fir needles " + str(i), color, .91) for i, color in enumerate(
    ("314e46", "3f604e", "4f725a", "536955", "284842"))]
ICE = [mat("Fractured glacier ice " + str(i), color, .31, .04) for i, color in enumerate(
    ("78bad2", "a6dbe5", "c8e9f0", "5b9db8", "e1f3f7"))]
SLATE = [mat("Winter slate " + str(i), color, .81) for i, color in enumerate(
    ("3b5868", "486475", "597389", "526779"))]
PLASTER = mat("Snow village lime plaster", "cfbea4", .89)
DOOR_IRON = mat("Blackened door clasp", "3a4140", .66, .33)


def fir():
    height = 11.7
    trunk=[(0,-.31,0,.47,.35),(.11,.85,.09,.32,.27),(.19,3.,.1,.25,.24),
           (.21,6.1,.16,.13,.14),(.22,9.2,.10,.074,.071),(.27,height,.06,.012,.012)]
    loft("Twisted fir trunk",trunk,OAK,11)
    for index in range(44):
        y=2.0+index*.205
        angle=index*2.399963+RNG.uniform(-.13,.13)
        u,v=math.cos(angle),math.sin(angle)
        radius=(2.94-(y-2.0)*.24)*RNG.uniform(.86,1.25)
        droop=.33+radius*.08
        beam("Fir bough stock",(.19,y,.10),(.19+u*radius*.69,y-.29,.10+v*radius*.69),.133-index*.0018,OAK_CUT[1],7)
        for j in range(3):
            bend=angle+(j-1)*.33
            ex,ez=math.cos(bend),math.sin(bend)
            reach=radius*RNG.uniform(.68,1.03)
            skin=[point(.19+ex*s+ez*w,y+h,.10+ez*s-ex*w) for s,w,h in (
                (reach*.08,0,.07),(reach*.40,reach*.23,.12),(reach*.91,reach*.092,-droop*.85),
                (reach*1.09,0,-droop*.52),(reach*.89,-reach*.108,-droop*.83),(reach*.41,-reach*.208,.11),
                (reach*.47,0,.39),(reach*.48,0,-.18))]
            faces=[(k,(k+1)%6,6) for k in range(6)]+[((k+1)%6,k,7) for k in range(6)]
            mesh("Layered fir spray",skin,faces,NEEDLES[(index+j)%5],True)
            if index%7==2 and j==1: continue
            powder=[point(.19+ex*s+ez*w,y+h,.10+ez*s-ex*w) for s,w,h in (
                (reach*.17,0,.23),(reach*.44,reach*.167,.231),(reach*.80,reach*.07,.018),
                (reach*.96,0,-droop*.26),(reach*.80,-reach*.06,.014),(reach*.45,-reach*.14,.221),
                (reach*.51,0,.442),(reach*.46,0,.111))]
            mesh("Overhanging snow cushion",powder,faces,SNOW[(index+j//2)%len(SNOW)],True)
    finish("atlas_winter_snow_fir")


def roof(length,span,eaves,rise,center=0.):
    for side in (-1,1):
        for row in range(8):
            start=(row/8.)*span
            end=min(span,(row+1.19)/8.*span)
            for column in range(math.ceil(length/.41)):
                x=-length*.5+column*.41
                right=min(x+.415,length*.5)
                contour=[point(xx,eaves+rise*(1.-d/span)+.023*(column%3),center+side*d)
                         for xx in (x,right) for d in (start,end)]
                faces=[(0,2,3,1)]
                if side>0: faces=[tuple(reversed(faces[0]))]
                mesh("Roofs of overlapping gray slate",contour,faces,SLATE[(column+row)%4])
        for x in (-length*.5,length*.5):
            beam("Sawn bargeboard",(x,eaves+rise,center),(x,eaves,center+side*span),.17,OAK_CUT[2])
        beam("Heavy eave timber",(-length*.5,eaves-.13,center+side*span),(length*.5,eaves-.13,center+side*span),.19,OAK)
        # Near the eave the accumulation rolls over tile ends and separates into icicles.
        verts=[]
        for i in range(25):
            x=length*(i/24.-.5)
            fringe=span*(1.00+math.sin(i*.91)*.026+math.cos(i*1.97)*.018)
            for step in range(6):
                blend=step/5.
                distance=fringe*blend
                y=eaves+rise*(1.-distance/span)+.15+.12*math.sin(blend*math.pi)+.05*math.sin(i*.59+step)
                verts.append(point(x,y,center+side*distance))
            if i%3==0:
                h=eaves+RNG.uniform(-.04,.08)
                z=center+side*(fringe*.996)
                r=RNG.uniform(.025,.062)
                loft("Eave icicle",[(x,h-RNG.uniform(.18,.43),z,.005,.005),(x,h+.05,z,r,r)],ICE[i%len(ICE)],7,True)
        faces=[]
        for i in range(24):
            for row in range(5):
                base=i*6+row
                face=(base,base+6,base+7,base+1)
                faces.append(face if side<0 else tuple(reversed(face)))
        mesh("Uneven roof snow",verts,faces,SNOW[0],True)
    beam("Iced roof ridge",(-length*.51,eaves+rise+.09,center),(length*.51,eaves+rise+.09,center),.145,SNOW[2],10)


def cottage(watch=False):
    width,depth,eave=(7.62,5.50,4.20) if watch else (5.52,4.75,4.10)
    box("Dressed granite footings",(0,.16,0),(width+.35,.78,depth+.26),GRANITE[2],.076)
    box("Lime plaster between the posts",(0,eave*.52,0),(width,eave-.30,depth),PLASTER,.081)
    for z in (-depth*.5-.065,depth*.5+.065):
        for x in (-width*.5+.11,0,width*.5-.11):
            box("Dark oak framing post",(x,eave*.52,z),(.19,eave-.24,.18),OAK,.035)
        for h in (.55,2.41,eave-.096):
            box("Tie beam",(0,h,z),(width+.19,.21,.22),OAK_CUT[1],.027)
        for side in (-1,1):
            beam("Half timber diagonals",(side*(width*.5-.25),.60,z),(side*(width*.5-.99),2.38,z),.136,OAK)
            beam("Raised gable diagonals",(side*(width*.5-.29),2.51,z),(side*1.11,eave-.16,z),.127,OAK)
    door(0,depth*.5+.094,.22)
    for x in (-width*.28,width*.28):
        window(x,2.99,depth*.5+.09,.98,watch or x<0)
    for x in (-width*.29,width*.29):
        window(x,1.46,depth*.5+.129,.89,False)
        craft.planter(x,.89,depth*.5+.39,1.19)
    craft.pendant(0,2.67,depth*.5+.63)
    for x in (-width*.48,width*.48):
        box("Corner stone footing",(x,.31,depth*.5+.08),(.41,.58,.40),GRANITE[1],.044)
    box("Battered doorstep",(0,.145,depth*.5+.57),(1.95,.21,.80),GRANITE[1],.039)
    hung_lantern(1.12,2.51,depth*.5+.18)
    roof(width+.87,depth*.54+.47,eave,1.81 if watch else 1.48)
    box("Snow edged chimney",(width*.29,eave+1.52,-.8),(.70,1.45,.75),GRANITE[2],.053)
    box("Weatherproof chimney cap",(width*.29,eave+2.22,-.8),(.83,.16,.88),SNOW[2],.043)
    # Snow hangs beyond the glazing of the oriel, clear of the entry below.
    for x in (-width*.28,width*.28):
        craft.planter(x,2.40,depth*.5+.43,1.12)
        if watch:
            craft.dormer(x,eave+.78,2.51,1.66,1.58,craft.FROST)
    craft.roof(0,2.81,depth*.5+.48,1.64,1.32,.77,craft.FROST,across=True,infill=craft.LIME)
    for sign in (-1,1):
        a=sign*width*.5
        for side in (-1,1):
            pz=side*(depth*.5-.06)
            box("Return post",(a,eave*.5,pz),(.21,eave,.18),craft.DARK)
            beam("Timber wind brace",(a,.58,pz),(a,2.40,side*.92),.166,OAK)
        for h in (.55,1.85,3.75):
            box("End tie",(a,h,0),(.167,.157,depth),OAK)
        box("Cross gable panel",(a,eave-.037,0),(.19,.39,depth+.20),OAK)
        box("Loft side transom",(a,2.69,0),(.20,1.52,1.89),OAK)
        box("Light on snow",(a+sign*.129,2.69,0),(.07,1.34,1.65),craft.PANE)
        for k in (-1,0,1):
            box("Mullion",(a+sign*.18,2.69,k*.37),(.06,1.4,.046),OAK,.006)
        box("Rail",(a+sign*.18,2.66,0),(.06,.055,1.65),OAK,.006)
        peak = eave+(1.81 if watch else 1.48)
        wall = [point(a,h,t) for t,h in [(-depth*.55,eave),(depth*.55,eave),(0,peak)]]
        mesh("End gable",wall,[(0,1,2),(2,1,0)],PLASTER)
        for edge in (-1,1):
            beam("A-frame brace",(a,eave,edge*depth*.55),(a,peak,0),.18,OAK)
        beam("A-frame ridge support",(a,eave,0),(a,peak,0),.176,OAK)
    if watch:
        for x in (-1.40,1.40):
            for z in (-.65,.65):
                beam("Watch bell turret post",(x,5.23,z),(x,7.08,z),.147,OAK)
        loft("Old brass warning bell",[(0,6.41,0,.40,.40),(0,6.46,0,.31,.31),
             (0,6.85,0,.18,.18),(0,6.93,0,.08,.08)],DOOR_IRON,16)
        for z in (-.73,.73):
            for side in (-1,1):
                beam("Turret brace",(side*1.4,6.06,z),(side*.81,7.03,z),.16,craft.DARK)
        craft.observatory(7.04)
        for x in (-1.77,1.77):
            for z in (-.9,.9):
                beam("Stepped corbel",(x*.78,6.54,z*.7),(x,7.05,z),.16,OAK)
    else:
        craft.dormer(0,eave+.76,1.89,2.17,1.75,craft.FROST)
    finish("atlas_winter_watchhouse" if watch else "atlas_winter_cottage")


def ice_fringe():
    for i in range(22):
        x=(i-10.5)*.43+RNG.uniform(-.18,.14)
        z=RNG.uniform(-.50,.71)+.18*math.sin(i*1.1)
        h=RNG.uniform(1.15,3.90)
        r=RNG.uniform(.14,.43)
        loft("Falling spear of blue ice",[(x+RNG.uniform(-.18,.17),-h,z+.13,.029,.028),
             (x+.08,-h*.74,z,r*.46,r*.63),(x-.069,-h*.28,z,r*.81,r*.88),
             (x,0,z,r,r*.83),(x,.35,z,r*.91,r*.84)],ICE[i%len(ICE)],8,True)
        if i%4==1:
            loft("Cold white shelf rim",[(x,-.81,z-.16,r*.40,r*.35),(x-.11,.22,z-.16,r*1.12,r*.92),
                 (x-.13,.45,z-.16,r*1.01,r*.84)],SNOW[i%4],9,True)
    finish("atlas_winter_ice_fringe")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    fir()
    cottage()
    cottage(True)
    ice_fringe()
