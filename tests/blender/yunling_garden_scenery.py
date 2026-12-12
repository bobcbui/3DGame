"""Build the monastery's illustrated garden, cut-stone walks and spring cliffs."""
import json
import math
import random
import struct
import sys
import zlib
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU, lantern, tiled_roof, cliff
from yunling_garden import ASSETS, ROOT, limb


def leaf(s, p, direction, width, hue):
    end = p + direction
    side = Vector((-direction.y, direction.x, .08)).normalized()*width
    ridge = p + direction*.52 + Vector((0,0,width*.29))
    s.surface([p,ridge-side,end,ridge,ridge+side],[(0,1,3),(1,2,3),(0,3,4),(3,2,4)],hue)


def florets(s, center, scale, hue, heart):
    for k in range(5):
        t = TAU*k/5
        d = Vector((math.cos(t),math.sin(t),.38))*scale
        side = Vector((-math.sin(t),math.cos(t),.19))*scale*.45
        v = [center,center + d*.58 - side,center + d-side*.32,center+d+side*.32,center+d*.58+side]
        s.surface(v,[(0,1,2),(0,2,3),(0,3,4)],hue)
    c = center+Vector((0,0,scale*.16))
    s.surface([c+Vector((math.cos(TAU*k/5),math.sin(TAU*k/5),0))*scale*.24 for k in range(5)],[(0,1,2,3,4)],heart)


def hydrangeas(name, palette):
    s, rng = Sculpture(), random.Random(17)
    for j in range(8):
        t=j*2.399
        r=.50*math.sqrt(j/8)
        top=Vector((r*math.cos(t),r*math.sin(t),.40+.24*(1-r/.5)+rng.uniform(0,.09)))
        s.rod((top.x*.5,top.y*.5,-.08),top,.033,"586d36",.014,5)
        for k in range(6):
            az=t+k*2.399
            d=Vector((.29*math.cos(az),.29*math.sin(az),.08+.07*(k%2)))
            leaf(s,top-Vector((0,0,.26+.08*(k%2))),d,.12,["467439","638c42","85a651"][k%3])
        for k in range(16):
            az=k*2.399+t
            u=k/16
            pos=top+Vector((math.cos(az)*.18*math.sqrt(u),math.sin(az)*.18*math.sqrt(u),.095*math.sqrt(1-u)))
            florets(s,pos,.068+rng.random()*.026,rng.choice(palette),"f4d890")
    s.export(ROOT,"cultivation",name)


def spring_herb():
    s=Sculpture()
    for j,reach in enumerate((1.08,.94,.86,.46,.39,.34,.30)):
        angle=j*2.399+.4
        axis=Vector((math.cos(angle),math.sin(angle),0))
        root=axis*(.08+.012*j)
        root.z=-.035
        tip=root+axis*(.22+.045*(j%3))+Vector((0,0,reach))
        mid=root.lerp(tip,.52)-axis*.045
        s.curve([root,mid,tip],.014,"557f65",n=7)
        for k in range(4):
            a=angle+k*2.399
            leaf(s,root.lerp(mid,k*.22),Vector((.20*math.cos(a),.20*math.sin(a),.13)),.044,["52886e","75a68a"][k%2])
        for k in range(15):
            a=angle+k*2.399
            u=k/15
            spread=.075*(1-u*.84)
            at=tip+Vector((spread*math.cos(a),spread*math.sin(a),.32*u-.24))
            # A silver calyx reads from the side as well as from above.
            size=.047-.018*u
            s.bulb(at.x,at.y,at.z,size*.68,size*.68,size*1.16,"dae7d9",n=7)
            florets(s,at+Vector((0,0,size*.72)),size*1.32,["fffae2","dfeade","e6eef4"][k%3],"c9a366")
    s.export(ROOT,"cultivation","yunling_spring_herb")


def cherry():
    s, rng = Sculpture(), random.Random(992)
    limb(s,[(0,0,-.9),(.05,-.1,.5),(.3,.1,1.9),(.05,.22,3.4),(-.4,.35,4.85),(-.3,.2,6.1)],
         [.70,.58,.47,.38,.28,.1],52,"644039")
    for i in range(11):
        az=i*2.399
        side=Vector((-math.sin(az),math.cos(az),0))
        d=Vector((math.cos(az),math.sin(az),0))
        h=2.0+i*.30
        start=Vector((.12,.15,h))
        length=4.35-i*.17
        elbow=start+d*length*.40+side*.40+Vector((0,0,1.35))
        tip=start+d*length+Vector((0,0,2.15+rng.uniform(-.3,.4)))
        limb(s,[start,elbow,elbow.lerp(tip,.58)+side*.24,tip],[.37-i*.015,.24,.16,.057],i+70,"755044")
        for j in range(9):
            b=az+rng.uniform(-1.65,1.65)
            twig=Vector((math.cos(b),math.sin(b),rng.uniform(-.35,.42)))
            leaf_tip=tip+twig*rng.uniform(1.05,2.25)
            s.rod(tip,leaf_tip,.038,"886759",.008,5)
            for k in range(13):
                c=tip.lerp(leaf_tip,k/14)+Vector((rng.uniform(-.28,.28),rng.uniform(-.28,.28),rng.uniform(-.18,.21)))
                if k%5==0:
                    leaf(s,c,twig*.19,.038,"89aa59")
                florets(s,c,rng.uniform(.11,.19),rng.choice(["f5bdc9","ffd7df","ea94b1","ffecdf","e98da5"]),"edbc75")
    s.export(ROOT,"cultivation","yunling_cherry")


def stone_lamp():
    """Six-pane garden lantern in metres. Keep the original asset key for saved placements."""
    s = Sculpture()
    iron, patina, brass, gold = "496065", "537e84", "b58853", "ecc779"

    # The foot bites into uneven ground. Separate worn voussoirs break up the paving ring.
    s.drum(0, 0, [(-.14, .212), (.02, .211), (.064, .185)], "7b796c", 16)
    for i in range(9):
        a = TAU*i/9
        h = .082 + .006*math.cos(i*2.4)
        rings = []
        for z, inset in [(-.045, .004), (h-.017, 0), (h, .012)]:
            r, R = .137+inset, .237-inset
            t = .335-inset*4
            rings.append([(d*math.cos(a+b), d*math.sin(a+b), z)
                          for b, d in [(-t, r), (-t, R-.012), (-t+.05, R), (0, R+.006),
                                       (t-.05, R), (t, R-.012), (t, r), (0, r)]])
        s.rings(rings, ["c0bca5", "b2af9f", "d4c7ae"][i%3])

    def turned(steps, hue=iron, n=12):
        s.drum(0, 0, steps, hue, n, finish="metal", smooth=n>6)

    turned([(.04,.113),(.079,.113),(.09,.098),(.10,.084),(.14,.062),
            (.19,.056),(.23,.046),(.705,.038),(.774,.059),(.806,.043),
            (.859,.045),(.893,.077),(.925,.108),(.936,.128)])
    for z, r in [(.085,.113), (.203,.055), (.635,.044), (.77,.06), (.802,.05)]:
        turned([(z-.009,r-.005),(z-.006,r),(z+.005,r),(z+.009,r-.005)], brass)
    for i in range(6):
        angle = i*TAU/6
        def radial(z, r):
            return Vector((r*math.cos(angle), r*math.sin(angle), z))
        s.curve([radial(.10,.079),radial(.14,.062),radial(.21,.05)],.006,patina,5,"metal")
        s.rod(radial(.23,.045),radial(.63,.039),.004,patina,.003,5,"metal")

    # One emissive surface, so the existing time-of-day controller can dim the entire lens.
    turned([(.915,.11),(.934,.135),(.949,.139),(.96,.123)], brass, 6)
    glow_material("Landmark_garden_glass")
    s.drum(0,0,[(.95,.114),(1.25,.156)],"ffe8ad",6,finish="garden_glass",smooth=False)
    turned([(1.237,.158),(1.252,.179),(1.269,.197)], iron, 6)
    turned([(1.253,.186),(1.263,.202),(1.274,.202),(1.281,.184)], gold, 6)
    cap = [(1.272,.195),(1.302,.136),(1.353,.075),(1.392,.043)]
    turned(cap, patina, 6)
    for i in range(6):
        a = TAU*i/6
        side = Vector((math.cos(a),math.sin(a),0))
        up = Vector((0,0,1))
        s.rod(side*.118+up*.95, side*.16+up*1.25, .010, brass, .012, 6, "metal")
        s.curve([side*r+up*h for h,r in cap],.005,"ce9550",5,"metal")
        # A small star stands proud of each sloping glass panel, even in grazing views.
        n = Vector((math.cos(a+TAU/12),math.sin(a+TAU/12),0))
        tangent = up.cross(n)
        def fret(x, y):
            return n*((.135+.14*y)*math.cos(TAU/12)+.004) + up*(1.10+y) + tangent*x
        for sign in (-1,1):
            s.curve([fret(.067*sign,0),fret(.025*sign,0),fret(.009*sign,.014),
                     fret(0,.050)], .0035, gold, 4, "metal")
            s.curve([fret(.025*sign,0),fret(.009*sign,-.014),fret(0,-.050)], .0035, gold, 4, "metal")
    turned([(1.385,.043),(1.396,.042),(1.402,.021),(1.423,.019)],brass)
    s.bulb(0,0,1.433,.031,.031,.033,gold,10,"metal")
    s.export(ROOT,"cultivation","yunling_stone_lamp")


def shrine():
    s=Sculpture()
    s.drum(0,0,[(-1.8,2.25),(.12,2.30),(.30,2.12)],"89938b",8)
    s.box(0,0,1.68,2.75,2.25,2.75,"9d5740",.06)
    for y in [-1.135,1.135]:
        for x in [-.88,0,.88]:
            s.box(x,y,1.80,.70,.045,1.6,"ffe29b",.018,"lamp")
            s.box(x,y*1.017,1.8,.045,.035,1.64,"926543",.005)
            s.box(x,y*1.017,2.08,.7,.035,.045,"926543",.005)
    tiled_roof(s,0,0,2.92,4.3,3.9,1.05)
    s.box(0,0,4.12,1.66,1.43,1.33,"ba8256",.04)
    for x in [-.46,.46]:
        for y in [-.73,.73]:
            s.box(x,y,4.15,.58,.035,.74,"ffdf91",.015,"lamp")
    tiled_roof(s,0,0,4.79,3.05,2.79,.97)
    s.drum(0,0,[(5.69,.17),(5.97,.13),(6.30,.025)],"d8ac5d",9)
    s.export(ROOT,"cultivation","yunling_summit_shrine")


def glow_material(name="Landmark_lamp"):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(1,.62,.22,1)
    shader.inputs["Emission Color"].default_value=(1,.56,.17,1)
    shader.inputs["Emission Strength"].default_value=.85


def survey():
    # Height PNG uses lossless unfiltered scanlines from the terrain survey generator.
    data=(ASSETS/"yunling_heights.png").read_bytes()
    index=data.index(b"IDAT")
    size=struct.unpack_from(">I",data,index-4)[0]
    rows=zlib.decompress(data[index+4:index+4+size])
    width=struct.unpack_from(">I",data,16)[0]
    def pixel(i,j):
        k=j*(width*3+1)+1+i*3
        return rows[k]+rows[k+1]/256-8
    def height(x,z):
        u,v=(x+154)/2,(z+310)/2
        i,j=math.floor(u),math.floor(v)
        u,v=u-i,v-j
        b,c=pixel(i+1,j),pixel(i,j+1)
        if u+v <= 1:
            a=pixel(i,j)
            return a+(b-a)*u+(c-a)*v
        d=pixel(i+1,j+1)
        return d+(b-d)*(1-v)+(c-d)*(1-u)
    return height


def flagstones(s,height,points,width,rng):
    # Lay irregular pairs of flagstones tangent to each local terrain triangle.
    for a,b in zip(points,points[1:]):
        dx,dz=b[0]-a[0],b[1]-a[1]
        length=math.hypot(dx,dz)
        ux,uz=dx/length,dz/length
        n=math.ceil(length/.88)
        for j in range(n):
            y0,y1=j*length/n+.024,(j+1)*length/n-.024
            off=rng.uniform(-.20,.20)
            for left,right in [(-width*.5,off-.025),(off+.025,width*.5)]:
                verts=[]
                for x,y in [(left+.085,y0),(right-.085,y0),(right,y0+.075),(right,y1-.085),
                            (right-.09,y1),(left+.07,y1),(left,y1-.065),(left,y0+.085)]:
                    wx=a[0]+ux*y-uz*x
                    wz=a[1]+uz*y+ux*x
                    verts.append((wx,-wz,height(wx,wz)+.046))
                top=verts
                s.rings([[(x,y,h-.12) for x,y,h in top],top],rng.choice(["d3c2a1","ccc0a5","c3b694","d8c9ac","b9b599"]))


def landscape_details():
    s, rng, height = Sculpture(), random.Random(13109), survey()
    flagstones(s,height,[(-62,-224),(-63,-216),(-61,-209),(-60,-203)],2.12,rng)
    flagstones(s,height,[(-63,-216),(-70,-218.5),(-76.5,-217.3),(-80,-215),(-83.5,-213),(-87.5,-213.2)],1.47,rng)
    flagstones(s,height,[(-45,-217),(-45,-207),(-45.3,-200.5),(-47,-196)],1.82,rng)
    flagstones(s,height,[(-66,-168),(-68,-165),(-62,-157)],1.55,rng)
    # The downhill path opens into a flagstone fan beside the waterfall.
    flagstones(s,height,[(-77.8,-200.6),(-76.5,-201.5),(-75.9,-202.8)],3.4,rng)
    flagstones(s,height,json.loads((ASSETS/"sect_spring.json").read_text())["garden_walk"],1.20,rng)
    s.export(ROOT,"cultivation","yunling_garden_walks")
    s=Sculpture()
    posts=[]
    for x,z in [(-79.1,-202.6),(-78.7,-203.6),(-77.2,-204.4)]:
        y=height(x,z)
        s.drum(x,-z,[(y-.28,.25),(y+.12,.28),(y+.22,.16),(y+.87,.13)],"89958a",9)
        s.drum(x,-z,[(y+.83,.19),(y+.91,.14)],"cba577",9)
        posts.append((x,-z,y+.68))
    for a,b in zip(posts,posts[1:]):
        s.rod(a,b,.075,"916b4f",n=9)
    spring=json.loads((ASSETS/'sect_spring.json').read_text())
    hx,hz=spring['herb_bank']
    # Damp slate forms a persistent backdrop behind the silver inflorescences.
    for dx,dz,rx,rz,rise in [(-.84,-.20,.79,.95,.83),(-.65,.62,.48,.51,.44)]:
        x,z=hx+dx,hz+dz
        cliff(s,x,-z,height(x,z)-.22,rx,rz,rise,917+round(dz*10),
              ["4b6162","526b69","5c726f","687d76","728579"])
    for j,(x,z,r,depth) in enumerate(spring['split_stones']):
        for a,b in zip(spring['brook'],spring['brook'][1:]):
            if b[1] <= z <= a[1]:
                level=a[2]+(b[2]-a[2])*(z-a[1])/(b[1]-a[1])
                # Weathered schist breaks on one side, with a low, slanted crown.
                rim=[(math.cos(i*TAU/13)*rng.uniform(.85,1.08),
                      math.sin(i*TAU/13)*rng.uniform(.86,1.08)) for i in range(13)]
                rings=[[(x+r*(u*scale+shift),-z+depth*(v*scale+.22*u),
                         level+y+.17*u+.05*v+.04*u*v) for u,v in rim]
                       for scale,shift,y in [(.71,-.10,-.56),(1.04,-.04,-.13),(.93,.02,.08),(.59,.12,.21),(.22,.15,.25)]]
                for lo,hi,tone in zip(rings,rings[1:],["677b79","758a8a","8c9992","a0a99a"]):
                    s.rings([lo,hi],tone,closed=False,smooth=True)
                s.surface(rings[-1],[tuple(range(13))],"a4ad9c")
                break
    for bank in (-1,1):
        for j,(dx,z,level,span) in enumerate([(2.0,-197.65,65.84,2.8),(3.4,-198.6,63.85,3.3),
                (3.0,-199.45,61.0,2.95),(4.1,-200.3,58.4,3.45),(3.8,-201.0,55.54,2.75)]):
            x=-93.85+bank*dx
            crest=min(level,height(x,z)+.75)
            for layer in range(3):
                rim=[]
                for i in range(12):
                    a=TAU*(i+rng.uniform(-.13,.13))/12
                    u=math.cos(a)*rng.uniform(.91,1.08)
                    v=math.sin(a)*rng.uniform(.88,1.10)
                    rim.append((u,v))
                if bank < 0:
                    rim.reverse()
                base=crest-layer*.36
                rings=[[(x+bank*(.37*layer+u*span*scale+.28*v),-z+v*1.08*scale+.18*u,
                          base+rise+.33*u+.21*v+.035*math.sin(7*u)) for u,v in rim]
                       for rise,scale in [(-.70,.82),(-.28,1.0),(-.10,1.03),(0,.91)]]
                if layer==2:
                    foot=[(px+.22*bank,py,min(y-.18,height(px,-py)-.32)) for px,py,y in rings[0]]
                    s.rings([foot,rings[0]],"899996",closed=False)
                for low,high,tone in zip(rings,rings[1:],["84938e","a4afa2","8d9e96"]):
                    s.rings([low,high],tone,closed=False)
                s.surface(rings[-1],[tuple(range(12))],"859b79" if layer%2==0 else "85918b")
    # The exposed rock lip meets the upper film, then pulls away beneath the falling sheet.
    cliff(s,-94.05,197.62,64.55,1.68,.44,1.34,981,["607673","89968b","657e7c","8c9e92","759068"])
    for j in range(35):
        t=TAU*j/35
        # Leave the eastern swimming entry and the falls chute open.
        if abs(math.sin(t))<.28 and math.cos(t)>0 or 1.45<t<1.95:
            continue
        x=-91+math.cos(t)*8.6
        z=-207+math.sin(t)*6.15
        r=rng.uniform(.44,.98)
        y=height(x,z)-r*.50
        cliff(s,x,-z,y,r,r*.80,r*rng.uniform(.7,1.3),600+j,["899b9a","a6afa3","73868b","a8ae96","98ab70"])
    s.export(ROOT,"cultivation","yunling_spring_rocks")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    glow_material()
    hydrangeas("yunling_hydrangea",["7f96e9","9aacff","9595de","b7c6ff","a18edb"])
    cherry()
    spring_herb()
    stone_lamp()
    shrine()
    landscape_details()

