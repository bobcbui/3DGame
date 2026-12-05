"""Sect lantern gate and articulated beast crests, in metres."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU, lantern

ROOT = Path(__file__).resolve().parents[2]


def lamp_gate():
    s=Sculpture()
    for x in [-2.9,2.9]:
        s.drum(x,0,[(-.2,.32),(.08,.38),(.22,.31),(.50,.22)],"899d92",10)
        s.rod((x,0,.22),(x,0,3.48),.112,"775842",.088,12)
        for z in [.58,2.86,3.34]:
            s.drum(x,0,[(z-.033,.124),(z+.033,.124)],"d8ad68",12)
        s.bulb(x,0,3.54,.12,.12,.16,"7daba2")
    line=lambda x: 2.94+.41*(x/2.9)**2
    s.curve([(i*.29,0,line(i*.29)) for i in range(-10,11)],.026,"72533a",8)
    for i in range(-3,4):
        x=i*.76; z=line(x)
        if i in [-3,0,3]:
            lantern(s,x,0,z-.47)
        else:
            w=.22; color="6baca2" if i%2 else "b98186"
            pts=[(x-w,0,z),(x+w,0,z),(x+w*.88,-.05,z-.40),(x,-.07,z-.56),(x-w*.90,-.04,z-.39)]
            s.surface(pts,[(0,1,2,3,4),(4,3,2,1,0)],color)
            s.curve(pts[2:],.010,"efd398",6)
            for j in [-1,0,1]:
                s.curve([(x,-.073,z-.42),(x+j*.065,-.042,z-.28),(x+j*.104,-.025,z-.21)],.008,"fbe1a8",6)
    s.export(ROOT,"cultivation","yunling_festival_gate")


def blade(s, a, b, width, depth, tint, species):
    a, b = Vector(a), Vector(b)
    axis = (b-a).normalized()
    u = axis.cross(Vector((0,1,0)) if abs(axis.y)<.85 else Vector((1,0,0))).normalized()
    v = axis.cross(u)
    if v.z < 0:
        v = -v
    # A cambered vane and a raised midrib stay legible against fur in motion.
    bend = {"crane":.24, "wolf":.11, "serpent":.17, "stag":.30}[species]
    profile = [(0,.10),(.18,.53),(.38,.93),(.58,1.0),(.79,.66),(.92,.30),(1,.018)]
    ridge = []
    rings = []
    for t, span in profile:
        mid = a.lerp(b,t) + v*(math.sin(math.pi*t)*width*bend)
        rings.append([mid-u*width*span, mid+v*depth*span, mid+u*width*span, mid-v*depth*span*.58])
        ridge.append(mid+v*depth*span)
    s.rings(rings,tint)
    metal = "e7c58b" if species in ("crane","stag") else "b3cfc0"
    s.curve(ridge[:-1],width*.046,metal,6,finish="metal")
    for i in (2,3,4):
        for side in (0,2):
            point = ridge[i].lerp(rings[i+1][side],.78)
            s.rod(ridge[i],point,width*.029,metal,end=width*.010,n=5)
    s.bulb(a.x,a.y,a.z,width*.22,width*.18,width*.18,metal,8,finish="metal")


def beast_crests():
    # Convert Godot pivot-local coordinates to Blender, retaining the baked gait.
    for species in ["stag","wolf","crane","serpent"]:
        s=Sculpture()
        for sign in [-1,1]:
            for i in range(3):
                if species=="stag":
                    x,y,z=[(.153,.42,.057),(.218,.571,-.104),(.269,.64,-.258)][i]
                    start=(sign*x,-z,y); tip=(sign*(x+.05),-z+.025,y+.115)
                    colors=["95c79d","e7be72","73b8a6"]
                elif species=="wolf":
                    start=(sign*.115,-(.24-.035*i),.38-.048*i)
                    tip=(sign*(.205+.018*i),-.10+.051*i,.46-.077*i)
                    colors=["6c9fba","9fc1c8","d8cb9b"]
                elif species=="crane":
                    start=(sign*.045,-(.20-.01*i),.597)
                    tip=(sign*(.070+.019*i),.061+.041*i,.715-.058*i)
                    colors=["9a5652","dfb563","4d8288"]
                else:
                    start=(sign*.100,-(.31-.032*i),.55-.045*i)
                    tip=(sign*(.260-.009*i),-.225+.070*i,.692-.10*i)
                    colors=["5ca899","e5bb70","72c1b4"]
                blade(s,start,tip,.037 if species!="serpent" else .055,.016,colors[i],species)
        s.export(ROOT,"cultivation","crest_"+species)


if __name__=="__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lamp_gate()
    beast_crests()

