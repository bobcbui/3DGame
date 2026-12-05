"""Low bracken along the mountain footpaths."""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector
from illustrated_scenery import Sculpture


def bracken():
    plant = Sculpture()
    rng = random.Random(6819)
    up = Vector((0,0,1))
    for i in range(9):
        a = i*2.39996 + rng.uniform(-.13,.13)
        axis = Vector((math.cos(a),math.sin(a),0))
        side = Vector((-axis.y,axis.x,0))
        reach = rng.uniform(.38,.73)
        arch = rng.uniform(.23,.46)
        def spine(t):
            return axis*(.04+reach*t) + up*(-.04+arch*math.sin(t*2.0))
        plant.curve([spine(k/6) for k in range(7)],.009,'647745',n=4)
        for j in range(1,8):
            t = j/8.5
            base = spine(t)
            span = (.04+.13*math.sin(t*math.pi)**.72) * reach/.55
            for sign in [-1,1]:
                tip = base + sign*side*span + axis*(span*.65) + up*(.04-.07*t)
                axis_leaf = tip-base
                half = Vector((-axis_leaf.y,axis_leaf.x,0)).normalized()*span*.34
                ridge = base+axis_leaf*.48+up*(span*.12)
                v = [base,base+axis_leaf*.42-half,tip,ridge,base+axis_leaf*.42+half]
                tones = ['749e69','76ad73','82b575','92bf79','a3c67c']
                tier = min(len(tones)-1,max(0,int(t*3)+rng.randrange(-1,2)))
                for face in [(0,1,3),(1,2,3),(0,3,4),(3,2,4)]:
                    a,b,c = (v[k] for k in face)
                    upward = (b-a).cross(c-a).z >= 0
                    plant.surface(v,[face if upward else face[::-1]],tones[tier])
    plant.export(Path(__file__).resolve().parents[2],'cultivation','yunling_bracken')
