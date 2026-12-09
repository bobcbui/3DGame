"""Modular stone arches, timber rails and plants for the surveyed atlas bridges."""

from pathlib import Path
from math import cos, pi, sin, tau
import random
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import beam, box, finish, loft, mat, mesh, point


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    finish(name)


def timber_rail():
    oak = mat("Honey oak handrail", "886446", .83)
    bark = mat("Weathered oak post", "605044", .86)
    metal = mat("Oxidised bronze ties", "857657", .56, .44)
    box("Chamfered rail post",(-1.41,.42,0),(.20,1.04,.19),bark,.035)
    box("Bronze post hood",(-1.41,.981,0),(.24,.095,.234),metal,.026)
    box("Rounded hand rail",(0,.835,0),(3.02,.14,.14),oak,.026)
    box("Mortised lower rail",(0,.475,0),(3.02,.094,.087),oak,.018)
    box("Dark oak outer stringer",(0,-.145,0),(3.02,.28,.22),bark,.03)
    for side in (-1,1):
        loft("Bronze dowel",[(-1.41,.811,side*.092,.04,.04),
                            (-1.41,.811,side*.106,.04,.04)],metal,8)
    export("atlas_timber_rail")


def stone_bridge():
    dressed = [mat("Layered limestone %d" % i,color,.89) for i,color in enumerate(
        ("919a90","929c9f","a8a799","adb1a7"))]
    coping = mat("Weathered coping", "b8b9a7", .86)
    for i in range(3):
        box("Dressed parapet block",((i-1)*1.002,.33,0),(.998,.63,.205),dressed[i],.028)
    box("Chamfered coping course",(0,.713,0),(3.02,.156,.32),coping,.042)
    box("Rounded elbow post",(-1.42,.39,0),(.32,.80,.32),dressed[3],.036)
    box("Carved elbow cap",(-1.42,.875,0),(.38,.14,.37),coping,.032)
    export("atlas_stone_rail")

    span = 4.90
    for i in range(25):
        a,b = pi*i/25,pi*(i+1)/25
        def edge(angle,radius):
            return ((span+radius)*cos(angle),-4.35+(2.95+radius)*sin(angle))
        edge_strip = [edge(a,0),edge(b,0),edge(b,.55),edge(a,.55)]
        for z in (-2.18,2.18):
            vertices = [point(x,y,z+offset) for offset in (-.23,.23) for x,y in edge_strip]
            mesh("Cut limestone voussoir",vertices,[(0,1,2,3),(7,6,5,4),(0,4,5,1),
                (3,2,6,7),(1,5,6,2),(0,3,7,4)],dressed[i%4])
        a0,a1 = edge(a,.53),edge(b,.53)
        vertices = [point(x,y,z) for z in (-2.26,2.26) for x,y in (a0,a1,(a1[0],-.32),(a0[0],-.32))]
        mesh("Load-bearing arch spandrel",vertices,[(0,1,2,3),(7,6,5,4),(0,4,5,1),
             (3,2,6,7),(1,5,6,2),(0,3,7,4)],dressed[(i//3)%4])
    for side in (-1,1):
        box("Tapered quoin pier",(side*5.46,-3.25,0),(1.00,5.90,4.80),dressed[2],.10)
    box("Ashlar string course",(0,-.43,0),(12.0,.25,4.76),coping,.047)
    export("atlas_ashlar_span")


def reed_cluster():
    rng = random.Random(3498)
    green = [mat("Reed leaf %d"%n,color,.93) for n,color in enumerate(("617b52","8e9858","a2a865"))]
    straw = mat("Dry reed seed head", "aa875b", .92)
    for paint in green:
        paint.use_backface_culling = False
    for i in range(24):
        angle = rng.uniform(0,tau)
        radius = rng.uniform(.08,.51)
        x,z = radius*cos(angle),radius*sin(angle)
        h = rng.uniform(.45,1.36)
        sway = rng.uniform(.11,.31)
        paint = green[i%3]
        tip=(x+cos(angle)*sway,h,z+sin(angle)*sway)
        beam("Reed stalk",(x,-.02,z),tip,.012,paint,5)
        if i%4==0:
            loft("Velvet reed spike",[(*tip,.037,.035),(tip[0]+.018,h+.172,tip[2],.028,.029)],straw,7)
        for side in (-1,1):
            a = angle+side*.71
            leaf = [(x,h*.30,z), (x+cos(a)*.26,h*.47,z+sin(a)*.26),
                    (x+cos(a)*.49,h*.66,z+sin(a)*.49), (x+cos(a)*.23,h*.55,z+sin(a)*.23)]
            paint = green[(i+side)%3]
            mesh("Tapered reed blade",[point(*v) for v in leaf],[(0,1,3),(1,2,3)],paint,True)
    export("atlas_reed_cluster")


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    timber_rail()
    stone_bridge()
    reed_cluster()


if __name__ == "__main__":
    main()
