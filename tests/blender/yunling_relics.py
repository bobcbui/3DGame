"""Firefly staff. Blender Z is up, +Y faces forward."""
from pathlib import Path
import math
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU

ROOT = Path(__file__).resolve().parents[2]
GOLD, PALE, WOOD, JADE = "d7a34f", "ffe4a0", "604333", "469e93"


def leaf(s, base, tip, span, color, vein=GOLD):
    a, b = Vector(base), Vector(tip)
    delta = b - a
    side = delta.cross(Vector((0, 1, 0))).normalized() * span
    if side.length_squared < 1e-8:
        side = Vector((span, 0, 0))
    mid = a + delta * .50
    ridge = mid + Vector((0, -.009, .002))
    s.surface([a, mid + side, b, mid - side, ridge],
              [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],color)
    s.curve([a, ridge, b], .0018, vein, 5)


def wrapped_grip(s, bottom, top, radius, leather):
    s.drum(0,0,[(bottom,radius*.86),(bottom+.018,radius),(top-.018,radius),(top,radius*.86)],leather,16)
    path = []
    for i in range(73):
        t = i / 72
        path.append((radius*math.cos(5*TAU*t),radius*math.sin(5*TAU*t),bottom+.012+(top-bottom-.024)*t))
    s.curve(path,.0025,"bf9968",6)
    for h in [bottom,top]:
        s.drum(0,0,[(h-.006,radius+.002),(h+.006,radius+.003)],GOLD,16,finish="metal")


def firefly_staff():
    s = Sculpture()
    s.curve([(0,0,-.28),(.001,0,.16),(0,0,.40),(-.018,.007,.63),(.016,0,.83),(.030,0,.90)],.027,WOOD,13)
    wrapped_grip(s,.194,.375,.030,"56635a")
    for side in [-1,1]:
        path = [(side*.016,0,.67),(side*.056,0,.77),(side*.126,.005,.85),(side*.135,0,.97),
                (side*.094,0,1.085),(side*.043,0,1.143),(0,0,1.135)]
        s.curve(path,.015,"89643b",9)
        s.curve([(x,y-.013,z+.004) for x,y,z in path],.0039,GOLD,6)
        for k in range(3):
            z = .73+k*.13
            x = side*(.044 if k==0 else .115)
            leaf(s,(x,0,z),(x+side*(.066 if k!=1 else .083),.008,z+.056+.011*k),.018,["7ba772","68a67a","9bb981"][k])
    # A little hexagonal travelling lantern hangs freely inside two curving branches.
    s.rod((0,0,1.134),(0,0,1.059),.005,GOLD,n=8)
    s.drum(0,0,[(.858,.042),(.884,.077),(.984,.081),(1.027,.053)],"ffd37c",8,finish="paper_glow")
    for h, r in [(.863,.055),(.887,.083),(1.008,.086),(1.035,.055)]:
        s.drum(0,0,[(h-.004,r*.94),(h+.004,r)],GOLD,8,finish="metal")
    for i in range(8):
        t=TAU*i/8
        s.curve([(r*math.cos(t),r*math.sin(t),z) for z,r in [(.865,.049),(.887,.080),(.983,.083),(1.014,.076)]],.0048,"91643c",6)
    s.drum(0,0,[(1.008,.089),(1.018,.100),(1.038,.063),(1.054,.031)],"4b8279",8)
    s.bulb(0,0,.836,.018,.018,.024,JADE)
    s.export(ROOT, None, "relic_firefly_staff", ROOT / "content/models")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    firefly_staff()
