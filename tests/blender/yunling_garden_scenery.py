"""Build the shared cherry tree and garden lantern."""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU, lantern, tiled_roof, cliff
ROOT = Path(__file__).resolve().parents[2]


def limb(s, points, radii, seed, bark):
    """Taper a fluted trunk or branch with stable rings along its bends."""
    pts = list(map(Vector,points))
    rng = random.Random(seed)
    sides=14
    ridges=[rng.uniform(.82,1.18) for _ in range(sides)]
    rings=[]
    for i,(p,r) in enumerate(zip(pts,radii)):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        u=axis.cross(Vector((0,1,0)) if abs(axis.y)<.94 else Vector((1,0,0))).normalized()
        v=axis.cross(u)
        rings.append([p+r*ridges[j]*(u*math.cos(TAU*j/sides+.06*i)+v*math.sin(TAU*j/sides+.06*i)) for j in range(sides)])
    s.rings(rings,bark,smooth=True)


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
    s.export(ROOT, None, "yunling_cherry", ROOT / "content/models")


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
    s.export(ROOT, None, "yunling_stone_lamp", ROOT / "content/models")


def glow_material(name="Landmark_lamp"):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(1,.62,.22,1)
    shader.inputs["Emission Color"].default_value=(1,.56,.17,1)
    shader.inputs["Emission Strength"].default_value=.85


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cherry()
    stone_lamp()
