"""Bake the east coast's original limestone arches, reefs and lighthouse."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import beam, box, finish, loft, mat, mesh, point


RNG = random.Random(162431)
CHALK = [mat("Salt weathered limestone " + str(i), color, .85) for i, color in enumerate(
    ("e0ded3", "f5eada", "e9e3d6", "d6d0c3", "c3c1bb", "f1eedc"))]
BED = [mat("Reef sediment " + str(i), color, .84) for i,color in enumerate(
    ("9d8c74", "aa936e", "c5aa84", "d1ba96", "80786c"))]
BRONZE = mat("Aged copper fittings", "8f6840", .47, .52)
METAL = mat("Dark forged balcony iron", "354951", .49, .49)
WINDOW = mat("Lake glass", "526775", .36, .08, .12)
LENS = mat("Ribbed amber lens", "fbb66f", .37, .04, .19)
OAK = mat("Sealed harbour oak", "7a533a", .89)
SEAM = mat("Weathered lime mortar", "918d7e", .96)


def stone_arch():
    # The lower left pillar is wider where the old shelf meets the water.
    angles = [
        (-24,-5,-13,-5), (-23,.4,-12.4,.9), (-22,5.8,-12.1,4.4),
        (-20.6,12.1,-11.3,10.0), (-18.6,18.5,-9.5,14.6), (-16.3,22.1,-7.0,17.5),
        (-12.4,25.9,-3.9,19.1), (-6.0,27.8,.2,20.25), (-.8,28.9,4.0,19.5),
        (4.9,27.4,7.2,17.3), (9.9,24.6,9.35,14.4), (14.7,19.5,10.3,10.5),
        (17.4,13.4,11.65,6.6), (19.1,6.8,11.55,2.8), (20.8,1.0,12.1,-.2), (22.7,-5.3,12.5,-5.2),
    ]
    ribs = []
    # The textured bands wrap around both faces so the arch reads from the cliff or the reef.
    for index, (shell,depth) in enumerate(((0,3.0),(.17,5.35),(.56,6.42),(.91,4.95),(1.,1.45),
            (.95,-1.9),(.55,-5.2),(.18,-4.55),(0,-3.1))):
        band = []
        for i,(ox,oy,ix,iy) in enumerate(angles):
            grain = math.sin(i*1.25+index*.62)
            x=ix+(ox-ix)*shell+grain*.39
            y=iy+(oy-iy)*shell+math.cos(i*1.84-index*.79)*.30
            z=depth+math.cos(i*.61+index*.28)*.83+(1.-y/30.)*.43*depth
            band.append(point(x,y,z))
        ribs.append(band)
    for n,first in enumerate(ribs):
        following=ribs[(n+1)%len(ribs)]
        for i in range(len(angles)-1):
            color=(i//3+n//2+(i%3==0))%len(CHALK)
            mesh("Eroded limestone bed",[first[i],following[i],following[i+1],first[i+1]],[(0,1,2),(0,2,3)],CHALK[color])
    for i in (0,-1):
        mesh("Buried pillar end", [rib[i] for rib in ribs], [tuple(range(len(ribs)))], CHALK[4])
    finish("atlas_coast_sea_arch")


def reef_slab():
    perimeter = [(-2.5,-.66),(-1.72,-1.30),(-.57,-1.52),(1.55,-1.21),(2.37,-.54),
                 (2.69,.42),(1.82,1.15),(.57,1.29),(-.86,1.71),(-1.94,1.16),(-2.53,.43)]
    levels = []
    for j, (h,spread) in enumerate(((-.44,.85),(-.15,1.02),(.09,1.),(.45,.89),(.64,.70))):
        row = []
        for i,(x,z) in enumerate(perimeter):
            row.append(point(x*spread+math.sin(i*2.4+j)*.11,h+math.sin(i*1.91+j*.86)*.13,z*spread+math.cos(i*2.25-j)*.09))
        levels.append(row)
    for j in range(len(levels)-1):
        for i in range(len(perimeter)):
            k=(i+1)%len(perimeter)
            mesh("Wave worn layer",[levels[j][i],levels[j][k],levels[j+1][k],levels[j+1][i]],
                 [(0,1,2),(0,2,3)],BED[(i//2+j)%len(BED)])
    top=levels[-1]
    core=point(-.33,.69,.01)
    for i in range(len(top)):
        mesh("Dry stone facets", [core,top[(i+1)%len(top)],top[i]], [(0,1,2)],BED[(i//3+2)%4])
    finish("atlas_coast_reef_slab")


def ring(name,y,inner,outer,thickness,paint,sides=36):
    for index in range(sides):
        a=index*math.tau/sides
        b=(index+1)*math.tau/sides
        v=[point(r*math.cos(angle),floor,r*math.sin(angle))
           for floor in (y-thickness*.5,y+thickness*.5) for r in (inner,outer) for angle in (a,b)]
        mesh(name,v,[(1,5,4,0),(6,7,3,2),(5,7,6,4),(2,3,1,0)],paint)


def lighthouse():
    loft("Harbour stone foundation",[(0,-.58,0,3.69,3.69),(0,.17,0,3.63,3.63),
         (0,.36,0,3.13,3.13),(0,.80,0,2.99,2.99)],CHALK[3],40,False)
    loft("Lime mortar on battered tower",[(0,.43,0,2.94,2.94),(0,8.8,0,2.44,2.44),
         (0,15.4,0,2.07,2.07),(0,15.92,0,2.07,2.07)],SEAM,48,False)
    for row in range(31):
        y=.57+row*.49
        for i in range(20):
            da=math.tau/20
            a=(i+(row%2)*.5)*da+.009
            b=a+da-.017
            verts=[]
            for h in (y,y+.467):
                r=2.978-(h-.57)*.056+RNG.uniform(-.021,.034)
                verts.extend(point(r*math.cos(angle),h,r*math.sin(angle)) for angle in (a,(a+b)*.5,b))
            mesh("Hand set limestone courses",verts,[(0,3,4,1),(1,4,5,2)],CHALK[RNG.randrange(len(CHALK))])
    for y,r in [(1.1,2.96),(4.9,2.77),(10.7,2.47),(14.72,2.29)]:
        ring("Rain shedding ledge",y,r-.27,r+.12,.11,CHALK[2])
    for y in (4.1,8.8,12.2):
        z=2.99-(y-.57)*.056
        box("Recessed lookout window", (0,y,z+.044),(.58,1.13,.104),WINDOW,.03)
        for side in (-1,1): box("Weathered stone jamb",(side*.337,y,z+.13),(.133,1.12,.17),CHALK[1],.031)
        for h in (-.62,.60): box("Cut stone sill",(0,y+h,z+.12),(.87,.14,.29),CHALK[1],.036)
        box("Copper glazing bar",(0,y,z+.105),(.047,1.02,.048),METAL,.012)
    box("Lighthouse oak door", (0,1.53,3.01),(1.33,2.34,.13),OAK,.072)
    for i in range(7): box("Beveled door planks",((i-3)*.169,1.55,3.09),(.154,2.19,.059),OAK,.018)
    for x in (-.79,.79): box("Door surround",(x,1.51,3.11),(.24,2.41,.36),CHALK[1],.041)
    for j in range(5):
        a=math.pi*j/5
        b=math.pi*(j+1)/5
        beam("Segmented arched lintel",(.80*math.cos(a),2.58+.64*math.sin(a),3.19),
             (.80*math.cos(b),2.58+.64*math.sin(b),3.19),.194,CHALK[1],10)
    ring("Cantilever lantern gallery",15.78,1.7,2.92,.27,CHALK[5])
    ring("Gallery fascia",15.61,2.05,2.87,.17,CHALK[3])
    for i in range(18):
        a=i*math.tau/18
        x,z=2.78*math.cos(a),2.78*math.sin(a)
        beam("Forged rail stanchion",(x,15.88,z),(x,16.83,z),.069,METAL)
        beam("Corbel buttress",(x*.73,14.94,z*.73),(x*.95,15.66,z*.95),.18,CHALK[3])
    for y in (16.17,16.79): ring("Continuous railing",y,2.74,2.84,.085,METAL)
    for i in range(12):
        a,b=math.tau*i/12,math.tau*(i+1)/12
        u=(1.61*math.cos(a),1.61*math.sin(a))
        v=(1.61*math.cos(b),1.61*math.sin(b))
        beam("Cast lantern mullion",(u[0],16.02,u[1]),(u[0],18.70,u[1]),.077,METAL)
        for j in range(4):
            foot=16.12+j*.635
            mesh("Lantern glazing",[point(u[0],foot,u[1]),point(v[0],foot,v[1]),
                  point(v[0],foot+.58,v[1]),point(u[0],foot+.58,u[1])],[(0,3,2,1)],WINDOW)
    for y in (16.08,17.34,18.68): ring("Lantern frame band",y,1.53,1.76,.074,METAL)
    ring("Lantern copper roof plate",18.76,0,2.18,.14,craft.SEA[1])
    for row in range(6):
        h=18.81+row*.349
        for i in range(24):
            a=(i+(row%2)*.5)*math.tau/24
            b=a+math.tau/24+.026
            verts=[]
            for t in (row/6,(row+1.15)/6):
                r=max(.12,2.20*(1-t)**1.13) if t<1 else .12
                verts.extend(point(r*math.cos(q),h+(t-row/6)*2.094,r*math.sin(q)) for q in (a,(a+b)*.5,b))
            mesh("Overlapping roof slates",verts,[(3,4,1,0),(4,5,2,1)],craft.SEA[i%4])
    loft("Finial",[(0,20.82,0,.27,.27),(0,21.02,0,.17,.17),(0,21.71,0,.033,.033)],BRONZE,18)
    ring("Refracting hourglass lens",17.34,.92,1.35,.56,LENS,32)
    craft.finial(0,21.29,0,1.54)
    for level,radius in [(4.93,2.86),(10.70,2.55),(14.74,2.37)]:
        ring("Harbor blue navigation band",level,radius-.30,radius,.38,craft.SEA[1])
        ring("Copper drip edge",level+.21,radius-.13,radius+.045,.085,BRONZE)
    finish("atlas_coast_lighthouse")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for build in (stone_arch,reef_slab,lighthouse):
        build()
