"""Rebuild the summit landmarks and the ground wear from the in-game trail survey.
blender --background --python tests/blender/summit_landmarks.py
"""
import json
import math
import random
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, tiled_roof
from bake_model_pigment import process as bake_contact

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "games/cultivation/assets"
TAU = math.tau


def bell_frame(s):
    for x in (-1.07, 1.07):
        s.box(x, 0, .13, .69, .82, .33, "778480", .09)
        s.box(x, 0, .34, .52, .62, .16, "abba9d")
        s.drum(x, 0, [(.40,.22),(.57,.19),(2.66,.16),(2.77,.23)], "944c38", 12)
        for z in (.60, 2.35):
            s.drum(x, 0, [(z,.192),(z+.07,.192)], "b79457", 12, finish="metal")
        for sign in (-1,1):
            s.rod((x,0,2.14),(x+sign*.36,0,2.55),.085,"764739")
            s.box(x,sign*.21,2.64,.54,.61,.13,"9d6547")
    s.box(0,0,2.71,2.94,.35,.25,"693e36")
    s.box(0,0,2.87,3.1,.73,.10,"bd9a62")
    tiled_roof(s,0,0,2.93,3.28,1.67,.43)
    s.rod((0,0,2.63),(0,0,2.42),.048,"805d39",finish="metal")


def bell(s):
    # The origin is the hanging pin. The skirt swings below it in the game.
    arc=[(.13*math.cos(TAU*i/20),0,-.09+.14*math.sin(TAU*i/20)) for i in range(21)]
    s.curve(arc,.031,"b28d51",finish="metal")
    levels=[(-.20,.16),(-.25,.26),(-.33,.31),(-.51,.34),(-.76,.37),
            (-.99,.43),(-1.12,.49),(-1.16,.51),(-1.115,.455),(-.91,.37),(-.35,.23)]
    rings=[]
    for z,r in levels:
        rings.append([(r*math.cos(a),r*math.sin(a),z+.035*math.cos(4*a)*max(0,(-z-.90)/.26))
                      for a in (TAU*i/48 for i in range(48))])
    s.rings(rings,"8e7950","metal",True,False)
    for z,r in [(-.28,.286),(-.38,.322),(-.72,.37),(-.77,.377),(-1.02,.449)]:
        s.drum(0,0,[(z-.015,r),(z,r+.012),(z+.017,r)],"c4a260",40,finish="metal")
    for i in range(12):
        a=TAU*i/12
        for z,r in [(-.46,.331),(-.57,.347)]:
            s.bulb(r*math.cos(a),r*math.sin(a),z,.024,.024,.025,"c3a16b",8,"metal")
        points=[]
        for j in range(9):
            angle=a+(j-4)*TAU/96
            z=-.90+.07*math.cos((j-4)*math.pi/4)
            r=.39+(-z-.83)*.24
            points.append((r*math.cos(angle),r*math.sin(angle),z))
        s.curve(points,.014,"c19d62",6,"metal")
    s.rod((0,0,-.27),(0,0,-1.05),.036,"5c5345")
    s.bulb(0,0,-1.09,.078,.078,.11,"886747",10,"metal")


def trestle(s):
    rng=random.Random(108)
    # Blender +Y is Godot -Z. All deck tops share zero for continuous footing.
    for i in range(38):
        y=(i+.5)*14/38
        w=rng.uniform(2.08,2.17)
        s.box(rng.uniform(-.022,.022),y,-.085,w,14/38-.016,.17,
              rng.choice(["a47b54","ac835a","97744e","b08a60","9f7956"]),.025)
        for side in (-1,1):
            s.drum(side*.71,y,[(.001,.019),(.009,.016)],"655b4d",6,finish="metal")
    for side in (-1,1):
        x=side*.92
        s.box(x,7,-.26,.23,14.04,.30,"674d3e")
        s.box(x,7,-.95,.18,13.8,.18,"715441")
        stations=[.22,2.92,5.64,8.36,11.08,13.78]
        for j,y in enumerate(stations):
            s.box(x,y,-.04,.16,.18,2.0,"79583f")
            s.box(x,y,.94,.20,.22,.08,"a78a57")
            for z in (.70,.77,-.32):
                s.box(x,y,z,.179,.198,.038,"c5aa72",.012)
            if j==0:
                continue
            start=stations[j-1]
            mid=(start+y)/2
            s.rod((x,start,-.29),(x,mid,-.92),.077,"795a43",n=6)
            s.rod((x,mid,-.92),(x,y,-.29),.077,"886448",n=6)
            for h,sag,r,col in [(.84,.14,.038,"c4ac7c"),(.48,.17,.027,"ae956d")]:
                s.curve([(x,start+(y-start)*t,h-4*sag*t*(1-t)) for t in (0,.2,.4,.6,.8,1)],r,col,7)
        for y in (1.48,5.1,8.9,12.52):
            s.box(0,y,-.45,2.22,.2,.18,"6e5544")


def landing(s):
    for x in (-.78,.78):
        s.box(x,1.75,-.26,.20,3.52,.28,"705844")
    for i in range(10):
        y=(i+.5)*.35
        s.box(0,y,-.078,2.14+.035*math.sin(i*4),.338,.156,
              ["ad8963","a67d56","b79067"][i%3],.025)
        for x in (-.78,.78):
            s.drum(x,y,[(.001,.020),(.008,.018)],"786954",6,finish="metal")


def schist(s):
    rng=random.Random(742)
    for cx,cy,w,d,base in [(0,0,1.7,.86,-.38),(.93,.06,1.05,.74,-.24),(-1.03,.28,.73,.58,-.22)]:
        outline=[(math.cos(TAU*i/9)*rng.uniform(.85,1.09)*w,
                  math.sin(TAU*i/9)*rng.uniform(.86,1.12)*d) for i in range(9)]
        previous=None
        for z,scale,dx,color in [(0,.88,0,"676962"),(.29,1.0,0,"73786f"),(.43,1.04,.04,"a09980"),
                                  (.49,.95,.04,"69736b"),(.75,.92,.09,"929888"),(.87,.78,.14,"9b9e83")]:
            row=[(cx+x*scale+dx,cy+y*scale,base+z+.075*x+.045*math.sin(i*2.4)) for i,(x,y) in enumerate(outline)]
            if previous:
                s.rings([previous,row],color,closed=False)
            previous=row
        center=(cx+.14,cy,base+.91)
        s.surface(previous+[center],[(i,(i+1)%9,9) for i in range(9)],"88926d")


def bake_trails():
    data=json.loads((ASSETS/"sect_footpaths.json").read_text(encoding="utf8"))
    x0,z0,width,depth=data["bounds"]
    x=x0+(np.arange(512)+.5)*width/512
    z=z0+(np.arange(480)[:,None]+.5)*depth/480
    wear=np.zeros((480,512))
    for trail in data["paths"]:
        for a,b in zip(trail["points"],trail["points"][1:]):
            dx,dz=b[0]-a[0],b[1]-a[1]
            t=np.clip(((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz),0,1)
            dist=np.hypot(x-a[0]-dx*t,z-a[1]-dz*t)
            verge=.09*np.sin(x*2+z*.81)+.07*np.cos(z*3.24-x*.6)
            wear=np.maximum(wear,np.clip((trail["width"]+.47+verge-dist)/.86,0,1))
    pixels=(wear*255+.5).astype("uint8")
    def chunk(tag,payload):
        return struct.pack(">I",len(payload))+tag+payload+struct.pack(">I",zlib.crc32(tag+payload)&0xffffffff)
    raw=b"".join(b"\0"+row.tobytes() for row in pixels)
    (ASSETS/"sect_footpaths.png").write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",512,480,8,0,0,0,0))
        +chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))


if __name__=="__main__":
    for name,build in [("sect_bell_frame",bell_frame),("sect_bronze_bell",bell),("north_trestle",trestle),("north_trestle_landing",landing),("summit_schist",schist)]:
        sculpture=Sculpture()
        build(sculpture)
        sculpture.export(ROOT,"cultivation",name)
        bake_contact(ASSETS/"models"/(name+".glb"))
    bake_trails()
