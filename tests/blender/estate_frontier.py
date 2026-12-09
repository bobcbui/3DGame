"""Build the southern frontier's original rocks, plants and gondola equipment."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import beam, box, ellipse, finish, loft, mat, mesh, point
from estate_riverside import BRASS, GRANITE, IRON, OAK, OAK_CUT


RNG = random.Random(992136)
BASALT = [mat("Wave washed basalt " + str(i), color, .88) for i,color in enumerate(
    ("465057", "50595e", "5a6063", "3c474d", "697476", "373f45"))]
CHAULK = [mat("Weathered coastal sandstone " + str(i), color, .91) for i,color in enumerate(
    ("ac9f82", "c1b28c", "8f9382", "9e967b", "c3bba0", "827d6a"))]
LAVENDER = [mat("Lavender calyx " + str(i), color, .76) for i,color in enumerate(
    ("7865b4", "916abf", "b28dd7", "655799", "c4a8dc"))]
PETIOLE = mat("Dry sage lavender stems", "697c58", .87)
PALM = [mat("Oasis palm feather " + str(i), color, .87) for i,color in enumerate(
    ("63854a", "7c9a52", "8fae5a", "527b48"))]
RED = mat("Weathered vermilion gondola", "915d44", .72, .12)
HONEY = mat("Amber railing trim", "bd9560", .77)
SLATE = mat("Sea-air slate tile", "556470", .84)


def basalt():
    for x,z,height,r,spin in [(0,0,2.4,.9,.19),(.77,.14,1.51,.66,.44),(-.53,.71,1.71,.63,.22),
                             (-.66,-.61,.91,.47,0),(.32,-.79,.78,.51,.31)]:
        rows=[]
        for j,(y,scale) in enumerate(((-.39,.93),(.13,1.),(height*.74,.94),(height*.91,.88),(height,.71))):
            row=[]
            for s in range(7):
                a=math.tau*s/7+spin
                distance=r*scale*(1.+.09*math.sin(s*2.28+j*.56))
                row.append(point(x+distance*math.cos(a),y+math.sin(s*1.21+j)*.083,z+distance*math.sin(a)))
            rows.append(row)
        for j in range(len(rows)-1):
            for s in range(7):
                n=(s+1)%7
                mesh("Tidal basalt cleavage",[rows[j][s],rows[j+1][s],rows[j+1][n],rows[j][n]],
                     [(0,1,2),(0,2,3)],BASALT[(s+j)%len(BASALT)])
        center=point(x-.11,height-.035,z+.08)
        for s in range(7): mesh("Broken top of basalt column",[center,rows[-1][(s+1)%7],rows[-1][s]],[(0,1,2)],BASALT[(s+1)%4])
    finish("atlas_frontier_basalt")


def ring():
    profiles=[]
    for bead,(blend,depth) in enumerate(((0,1.42),(.23,2.46),(.62,3.07),(1.,2.14),(.94,-.42),(.56,-2.96),(.27,-2.72),(0,-1.52))):
        path=[]
        for i in range(32):
            a=i*math.tau/32
            chip=.37*math.sin(a*5.0+.17*bead)+.23*math.sin(a*11+.89*bead)
            rx=10.6+3.47*blend+chip
            ry=8.9+3.78*blend+.69*math.sin(a*2.0+.4)+chip
            x=rx*math.cos(a)+1.30*math.sin(a)
            y=ry*math.sin(a)+12.3+.54*math.cos(a*3)
            z=depth+.91*math.sin(a*2.25+bead*.25)
            path.append(point(x,y,z))
        profiles.append(path)
    for n,row in enumerate(profiles):
        next_row=profiles[(n+1)%len(profiles)]
        for i in range(len(row)):
            j=(i+1)%len(row)
            mesh("Cracked ring stratigraphy",[row[i],next_row[i],next_row[j],row[j]],[(0,1,2),(0,2,3)],CHAULK[(i//3+n//2)%len(CHAULK)])
    finish("atlas_frontier_meadow_ring")


def lavender():
    for i in range(18):
        a=i*2.39996
        radius=RNG.uniform(.07,.37)
        dx,dz=math.cos(a)*radius,math.sin(a)*radius
        y=RNG.uniform(.62,1.08)
        u,v=math.cos(a),math.sin(a)
        beam("Tapering lavender stalk",(dx*.37,0,dz*.37),(dx,y,dz),.019,PETIOLE,5)
        for j in range(3):
            y0=y*(.23+j*.105)
            for side in (-1,1):
                x,z=dx*y0/y,dz*y0/y
                mesh("Sage green lance leaf",[point(x,y0,z),point(x+side*u*.09-v*.02,y0+.04,z+side*v*.09+u*.02),
                     point(x+side*u*.17,y0+.10,z+side*v*.17),point(x+side*u*.09+v*.02,y0+.045,z+side*v*.09-u*.02)],
                     [(0,1,2),(0,2,3)],PETIOLE,True)
        for cluster in range(5):
            center=y-.12+cluster*.036
            scale=.068-cluster*.009
            loft("Colored bloom whorl",[(dx,center-.016,dz,scale*.79,scale*.79),
                (dx,center,dz,scale,scale),(dx+.011,center+.024,dz,scale*.63,scale*.63)],
                LAVENDER[(i+cluster//2)%len(LAVENDER)],8,True)
    finish("atlas_frontier_lavender")


def palm():
    rows=[(.0,-.34,.0,.35,.32),(.04,.32,.08,.26,.24),(.16,1.66,.13,.21,.21),(.43,3.1,.21,.18,.168),
          (.76,4.7,.14,.14,.14),(1.05,6.17,.08,.123,.119),(1.25,7.05,.14,.107,.105)]
    loft("Leaning date palm trunk",rows,OAK_CUT[0],15,True)
    for i in range(23):
        y=.27+i*.286
        x=.02+.211*y-.018*math.sin(i*.42)
        width=.24-.017*y
        loft("Overlapping palm leaf scars",[(x,y-.026,.10,width*.83,width*.81),(x,y+.025,.10,width*.98,width*.94),
             (x+.021,y+.083,.10,width*.79,width*.80)],OAK_CUT[i%4],10,False)
    for i in range(13):
        a=i*2.39996
        ex,ez=math.cos(a),math.sin(a)
        size=RNG.uniform(2.64,4.15)
        stem=lambda t:(1.23+size*t*ex,7.04+1.47*math.sin(t*math.pi*.84)-1.40*t*t,.14+size*t*ez)
        for j in range(8): beam("Arching palm rachis",stem(j/8),stem((j+1)/8),.074-j*.0075,PALM[i%len(PALM)],7)
        for j in range(18):
            t=(j+2)/21
            x,y,z=stem(t)
            length=1.23*math.sin(t*math.pi)**.87
            for side in (-1,1):
                v=[point(x,y,z),point(x+ex*.24-ez*side*length*.46,y-.053,z+ez*.24+ex*side*length*.46),
                   point(x+ex*.46-ez*side*length,y-.16-length*.31,z+ez*.46+ex*side*length),
                   point(x+ex*.11-ez*side*length*.43,y-.136,z+ez*.11+ex*side*length*.43)]
                mesh("Split palm pinnae",v,[(0,1,2),(0,2,3)] if side>0 else [(0,2,1),(0,3,2)],PALM[(i+j//3)%len(PALM)],True)
    finish("atlas_frontier_oasis_palm")


def gondola():
    box("Lantern red steel underframe",(0,-.17,0),(2.83,.32,3.58),RED,.13)
    for i in range(17): box("Oiled cabin floor boards",((i-8)*.16,.013,0),(.151,.14,3.38),OAK_CUT[i%4],.022)
    for x in (-1.34,1.34):
        for z in (-1.58,1.58):
            beam("Riveted cabin stanchion",(x,.05,z),(x*.94,2.32,z*.99),.112,RED)
        for height in (.41,1.15):
            for z in (-1.58,1.58): beam("Open cabin end balustrade",(-1.32,height,z),(1.32,height,z),.091,HONEY)
        beam("Short boarding-side rails",(x,1.15,-1.59),(x,1.15,-.75),.087,HONEY)
        beam("Short boarding-side rails",(x,1.15,.75),(x,1.15,1.59),.087,HONEY)
    for side in (-1,1):
        for x in (-.86,0,.86):
            beam("Guard spindle",(x,.44,side*1.59),(x,1.15,side*1.59),.052,IRON)
        box("Oak passenger bench",(0,.47,side*1.24),(2.12,.14,.43),OAK,.029)
    for x in (-1.28,-.99,-.63,-.24,.24,.63,.99,1.28):
        height=2.51+.29*(1-x*x/1.8)
        box("Curved painted canopy panel",(x,height,0),(.46,.129,3.66),RED,.063)
    for z in (-1.18,1.18):
        beam("Twin steel hanger",(.02,2.77,z),(.02,5.26,z),.091,IRON)
        beam("Forged wheel truck",(-.27,5.14,z),(.27,5.14,z),.13,BRASS)
        for x in (-.29,.29):
            loft("Cable bearer sheave",[(x,5.02,z,.212,.214),(x,5.14,z,.233,.234),(x,5.28,z,.210,.202)],IRON,18)
    finish("atlas_frontier_gondola")


def gantry():
    for x in (-3.22,3.22):
        for z in (-1.76,1.76):
            box("Stone gantry footing",(x,.18,z),(.91,.72,.89),GRANITE[2],.072)
            beam("Splayed timber gantry leg",(x,.40,z),(x*.69,6.91,z*.68),.25,OAK)
            beam("Diagonal gantry brace",(x,1.48,z),(x*.67,4.66,-z*.71),.103,OAK_CUT[1])
        beam("Side beam",(x*.72,6.60,-1.48),(x*.72,6.60,1.48),.214,OAK)
    for z in (-1.45,1.45):
        beam("Overhead suspension crossbeam",(-2.53,6.94,z),(2.53,6.94,z),.24,OAK_CUT[1])
        for x in (-1.48,1.48):
            box("Iron suspension plate",(x,6.96,z+.18),(.55,.49,.073),IRON,.022)
    for x in (-.27,.27):
        beam("Cable guide",(x,5.80,-1.44),(x,5.80,1.44),.098,IRON)
    for side in (-1,1):
        beam("Gantry slate roof brace",(-2.45,7.05,side*.96),(2.45,7.05,side*.96),.19,OAK)
        for i in range(17):
            x=(i-8)*.29
            mesh("Short ridge roof tiles",[point(x,7.71,0),point(x+.31,7.71,0),point(x+.31,7.05,side*1.41),point(x,7.05,side*1.41)],
                 [(0,3,2,1)] if side>0 else [(0,1,2,3)],SLATE)
    finish("atlas_frontier_cable_gantry")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for build in (basalt,ring,lavender,palm,gondola,gantry):
        build()
