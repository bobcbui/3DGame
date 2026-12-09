"""Original jettied bays, shaded hill gate and covered walks for the old harbor."""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))
from estate_harbor_town import cedar, export, glass, lime, oak, roof, shade, slate, stone, timber, window, window_box
from estate_market_gallery import banner, cloth_flag, hanging_ivy
from princess_estate import box, mat, mesh, point


def masonry_ring(x,z,spring,radius,rise,band,depth,top):
    outside=radius+band
    for index in range(17):
        a,b=(index+.025)*math.pi/17,(index+.975)*math.pi/17
        outline=[(x+radius*math.cos(t),spring+rise*math.sin(t)) for t in (a,b)]
        outline.extend((x+outside*math.cos(t),spring+(rise+band)*math.sin(t)) for t in (b,a))
        face=z+.032*math.sin(index*3.60)
        vertices=[point(u,v,w) for w in (face-depth,face) for u,v in outline]
        mesh("Chamfered limestone voussoir",vertices,
             [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],
             stone[(1+index)%len(stone)])
    for sector in range(17):
        a,b=sector*math.pi/17,(sector+1)*math.pi/17
        left,right=[x+outside*math.cos(t) for t in (a,b)]
        ya,yb=[spring+(rise+band)*math.sin(t) for t in (a,b)]
        vertices=[point(u,v,z-.051) for u,v in ((left,ya),(right,yb),(right,top),(left,top))]
        mesh("Dressed stone filling over the arch",vertices,[(0,3,2,1)],stone[2])


def lane_gate():
    for side in (-1,1):
        x=side*2.57
        box("Deep dressed gateway footing",(x,-.3,0),(.98,1.17,2.77),stone[0],.066)
        for level in range(6):
            box("Rusticated jamb course",(x,.47+level*.444,0),
                (.90+.04*(level%2),.433,2.62+.065*(level%2)),stone[(level+side)%4],.042)
        box("Squared springing pad",(x,2.95,0),(1.05,.27,2.74),stone[2],.046)
        box("Gate connection to adjoining wall",(side*3.52,2.32,0),(1.02,5.51,2.37),stone[1],.07)
    masonry_ring(0,1.34,2.93,2.12,1.74,.46,2.64,5.31)
    masonry_ring(0,-1.26,2.93,2.12,1.74,.46,.115,5.31)
    box("Brick and stone parapet over the vault",(0,5.27,0),(6.45,.54,2.87),stone[2],.056)
    for i in range(10):
        box("Individually dressed weathered coping",((i-4.5)*.655,5.55,0),(.644,.16,3.0),stone[i%4],.034)
    for index,x in enumerate((-2.55,-1.51,-.53,.52,1.61,2.70)):
        hanging_ivy(x,1.39,5.65,1.90 if index%2 else 2.47,302+index*23)
        hanging_ivy(x,-1.24,5.53,1.03 if index%2 else 1.72,392+index*16)
    export("atlas_old_lane_ivy_gate")


def bay_lattice(x,y,z,w,h):
    box("Recessed outward bay window",(x,y,z),(w+.28,h+.24,.11),shade,.027)
    box("Bay window colored glazing",(x,y,z+.071),(w,h,.037),glass,.012)
    for direction in (-1,1):
        for offset in (-1.4,-.84,-.28,.28,.84,1.4):
            lo=max(-w*.5,(-h*.5-offset)*direction) if direction==1 else max(-w*.5,offset-h*.5)
            hi=min(w*.5,(h*.5-offset)*direction) if direction==1 else min(w*.5,offset+h*.5)
            if hi-lo>.036:
                timber("Diamond leadwork in the bay",(x+lo,y+lo*direction+offset,z+.107),
                       (x+hi,y+hi*direction+offset,z+.107),.036,.035,oak)
    for side in (-1,1):
        box("Heavy side casing",(x+side*w*.55,y,z+.099),(.119,h+.22,.149),oak,.025)
        box("Dressed horizontal casing",(x,y+side*h*.545,z+.103),(w+.222,.118,.156),cedar,.019)


def projecting_bay():
    box("Lime plaster filled timber bay",(0,1.12,.68),(3.47,2.21,1.31),lime[0],.053)
    for x in (-1.73,0,1.73):
        box("Mortised window bay framing",(x,1.22,1.39),(.177,2.45,.164),oak,.029)
        timber("Tapered jetty knee brace",(x,-.83,.18),(x,.040,1.17),.213,.23)
    for y in (.028,2.25):
        box("Overhanging carved bay sill",(0,y,.74),(3.74,.22,1.61),oak,.042)
    for direction in (-1,1):
        bay_lattice(direction*.81,1.39,1.411,1.25,1.43)
        window_box(direction*.81,.495,1.59,1.45,97+direction)
        timber("Side diagonal brace",(direction*1.75,.22,.154),
               (direction*1.75,1.83,1.25),.138,.126)
    roof(0,2.29,.71,3.98,1.81,1.10,slate,lime[0])
    hanging_ivy(1.65,1.51,2.27,2.18,485)
    export("atlas_old_lane_projecting_bay")


def canal_arcade():
    # Build length along X, then orient the open arches toward the canal.
    span=6.0
    for x in (-12,-6,0,6,12):
        for y,h,w,d,paint in ((.198,.38,.94,.99,stone[2]),(2.68,.287,.88,.98,stone[1])):
            box("Square column moulding",(x,y,2.22),(w,h,d),paint,.049)
        for level in range(5):
            box("Course of the canal column",(x,.593+level*.426,2.22),
                (.717,.422,.827),stone[(level+round(x))%4],.039)
    for index in range(4):
        x=(index-1.5)*span
        masonry_ring(x,2.62,2.72,2.55,1.59,.36,.82,4.83)
        for z in (-2.22,-.27,1.51):
            timber("Dark timber overhead beam",(x-2.9,4.37,z),(x+2.9,4.37,z),.188,.283)
        if index==1:
            for side in (-1,1):
                box("East aisle entrance wall",(x+side*2.02,2.20,-2.31),(1.96,4.39,.56),stone[1],.049)
            box("Low ashlar aisle door head",(x,3.94,-2.31),(2.44,1.12,.56),stone[1],.035)
        else:
            box("Canal shop house front",(x,2.22,-2.31),(5.98,4.44,.61),stone[1],.055)
            window(x+.93,1.68,-1.949,1.11,1.55,index==2)
            cloth_flag(x-1.18,3.90,-1.86,.44,1.54,banner,.062)
        if index%2==0:
            hanging_ivy(x+2.65,2.73,4.78,2.80,604+index*29)
    for x in (-12,-6,0,6,12):
        timber("Oak roof tie spanning the full aisle",(x,4.44,-2.38),(x,4.44,2.68),.221,.32)
        timber("Knee brace below the canal roof",(x,3.72,2.36),(x,4.44,1.28),.147,.18)
    for row in range(17):
        z=(row-8)*.305
        box("Ochre roof soffit board",(0,4.58,z),(24.12,.143,.297),cedar if row%3 else oak,.019)
    for i in range(-11,12):
        box("Low stone toe guard along the water",(i*.99,.23,2.72),(.976,.22,.392),stone[2],.039)
    # Shared eaves and the pitched roof run along the colonnade.
    from estate_market_gallery import wall_roof
    wall_roof(0,4.72,.043,24.96,6.33,1.45)
    bpy.context.view_layer.update()
    turn=Matrix.Rotation(-math.pi*.5,4,"Z")
    for ob in bpy.context.scene.objects:
        ob.matrix_world=turn @ ob.matrix_world
    export("atlas_old_port_canal_arcade")


def terrace_guard():
    box("Stone curb along the terraced lane",(0,.11,0),(3.0,.42,.47),stone[2],.041)
    for x in (-1.43,1.43):
        box("Mortised guard post",(x,.75,0),(.117,1.10,.143),oak,.026)
        box("Dressed wooden post cap",(x,1.34,0),(.193,.095,.198),cedar,.024)
    for y in (.55,1.10):
        box("Lane guard plank",(0,y,0),(3,.129,.116),cedar,.016)
    export("atlas_old_lane_guard")


if __name__=="__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    lane_gate()
    projecting_bay()
    canal_arcade()
    terrace_guard()
