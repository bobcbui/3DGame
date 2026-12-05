"""Build the chain footbridge, ancient ginkgo and lotus stands in local metres, Z up."""
import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU, lantern

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "games/cultivation/assets"


def iron_link(s, center, along, cross, length, width, gauge, color):
    # Oval rings alternate through the eye of the next link.
    along, cross = along.normalized(), cross.normalized()
    axis = along.cross(cross).normalized()
    rings = []
    for i in range(14):
        a = TAU*i/14
        p = center + along*(length*math.cos(a)) + cross*(width*math.sin(a))
        radial = (along*(width*math.cos(a)) + cross*(length*math.sin(a))).normalized()
        rings.append([p + gauge*(radial*math.cos(TAU*j/6) + axis*math.sin(TAU*j/6)) for j in range(6)])
    s.rings(rings+[rings[0]], color, "metal", True, False)


def bridge():
    s = Sculpture()
    spec = json.loads((ASSETS/"yunling_chain_bridge.json").read_text())
    a, b = spec["start"], spec["end"]
    span = math.hypot(b[0]-a[0], b[2]-a[2])
    rise, half = b[1]-a[1], spec["width"]*.5

    def deck(y):
        t = y / span
        return rise*t - 4*spec["sag"]*t*(1-t)

    def chain(y):
        t = y / span
        return deck(y) + 1.16 + 1.38*(2*t-1)**2

    rng = random.Random(451)
    n = math.ceil(span/.36)
    for i in range(n):
        y0, y1 = span*i/n + .008, span*(i+1)/n - .008
        width = half+rng.uniform(-.028,.028)
        top = [(-width,y0,deck(y0)),(width,y0,deck(y0)),(width,y1,deck(y1)),(-width,y1,deck(y1))]
        near_bank = min(i,n-1-i) < 13
        palette=(["735f50","806b56","8e765d"],["987b5e","9b8266","a18969"],["ba9672","b99777","c0a07c"]) if near_bank else (
                 ["98745a","907058","9b775a"],["a98565","b29371","aa8868"],["bd9b76","c3a47f","bea07c"])
        tint = rng.randrange(3)
        bottom = [(x,y,z-.14) for x,y,z in top]
        s.rings([bottom,top],palette[0][tint],closed=False)
        s.surface(bottom,[(3,2,1,0)],palette[0][tint])
        # Lightly polished foot traffic fades out to damp end grain.
        strip = [-width,-.76+rng.uniform(-.13,.13),-.40+rng.uniform(-.1,.1),
                 .36+rng.uniform(-.11,.11),.80+rng.uniform(-.13,.13),width]
        bounds = [[(x,y0,deck(y0)),(x if j in (0,5) else x+.045*math.sin(i+j),y1,deck(y1))]
                  for j,x in enumerate(strip)]
        for j in range(5):
            a,b=bounds[j],bounds[j+1]
            s.surface([a[0],b[0],b[1],a[1]],[(0,1,2,3)],palette[min(j,4-j)][tint])
        if i%4==1:
            x,y=rng.uniform(-.95,.3),y0+(y1-y0)*.39
            s.surface([(x,y,deck(y)+.003),(x+.56,y+.016,deck(y+.016)+.003),
                       (x+.23,y+.025,deck(y+.025)+.003)],[(0,1,2)],palette[0][tint])
        for x in [-half+.17, half-.17]:
            if i%2 == 0:
                y = (y0+y1)*.5
                s.drum(x,y,[(deck(y),.039),(deck(y)+.015,.031)],"74604a",7,finish="metal")
        if i%5 == 0:
            s.box(0,(y0+y1)*.5,deck((y0+y1)*.5)-.22,2*half+.30,.16,.23,"5e4237")

    for sign in [-1,1]:
        x = sign*(half+.035)
        links = round(span/.32)
        for i in range(links):
            y0, y1 = i*span/links, (i+1)*span/links
            p, q = Vector((x,y0,chain(y0))), Vector((x,y1,chain(y1)))
            along = (q-p).normalized()
            cross = along.cross(Vector((1,0,0))).normalized() if i%2 else Vector((1,0,.28))
            iron_link(s,(p+q)*.5,along,cross,(q-p).length*.73,.099,.031,["586572","87969a"][i%2])
        for dz, color in [(-.19,"4f575e"),(.72,"667477")]:
            s.curve([(x,span*i/32,deck(span*i/32)+dz) for i in range(33)],.054,color,8,"metal")
        for i in range(1,20):
            y = span*i/20
            s.rod((x,y,deck(y)-.18),(x,y,chain(y)),.033,"687479",n=7,finish="metal")
            s.bulb(x,y,chain(y)-.06,.075,.075,.086,"c79753",8,"metal")
        for y in [0,span]:
            z = deck(y)
            s.drum(x,y,[(z-.66,.43),(z+.18,.43),(z+.30,.33)],"888983",8)
            s.drum(x,y,[(z+.22,.23),(z+2.62,.19),(z+2.76,.26)],"814e38",10)
            for dz in [.47,1.32,2.37,2.70]:
                s.drum(x,y,[(z+dz-.05,.253),(z+dz+.05,.253)],"b19563",10,finish="metal")
            s.drum(x,y,[(z+2.74,.29),(z+2.91,.18),(z+2.99,.035)],"bfa06c",8)
            lantern(s,x+sign*.37,y,z+2.17)
            s.rod((x,y,z+2.67),(x+sign*.37,y,z+2.65),.055,"59483b")
    s.export(ROOT,"cultivation","yunling_chain_bridge")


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


def canopy(s, rng, center, radius):
    """Fan-shaped leaves on forked sprays leave gaps for the sky and light."""
    center = Vector(center)
    palette = ["94a244","b4ac39","ccae37","dfb337","edc245","f8d861","fbe387"]
    phase = rng.random()*TAU
    for j in range(21):
        az = phase + 2.39996*j
        out = Vector((math.cos(az), math.sin(az)*.88, 0))
        aside = Vector((-math.sin(az), math.cos(az), 0))
        length = radius * rng.uniform(.58,1.08)
        bend = center + out*(length*.43) + aside*rng.uniform(-.30,.30)
        top = rng.uniform(-.03,.30)*radius
        bend.z += top
        end = center + out*length
        end.z += top - length*rng.uniform(.08,.33)
        s.rod(center,bend,.065,"8a7245",.036,5)
        s.rod(bend,end,.037,"a58a4d",.012,5)
        for k in range(7):
            joint = bend.lerp(end,(k+.1)/7)
            for side in (-1,1):
                bearing = az + side*rng.uniform(.50,1.33)
                d = Vector((math.cos(bearing), math.sin(bearing), rng.uniform(-.65,.38)))
                w = Vector((-math.sin(bearing), math.cos(bearing), rng.uniform(-.24,.35)))
                size = radius*rng.uniform(.12,.21)
                tip = joint + d*size
                wing = w * size*.42
                crease = joint + d*size*.76 + Vector((0,0,.07*size))
                verts = [joint,tip-wing*.88-d*size*.16,tip-wing*.67,crease,tip+wing*.67,tip+wing*.88-d*size*.16]
                hue = min(6, max(0, int((top/radius+.1)*7)+rng.randrange(0,4)))
                s.surface(verts[:4],[(0,1,2,3)],palette[hue])
                s.surface([verts[i] for i in (0,3,4,5)],[(0,1,2,3)],palette[min(6,hue+1)])


def ginkgo():
    rng=random.Random(6021)
    s=Sculpture()
    limb(s,[(0,0,-1.6),(0,0,.4),(.14,-.10,3.5),(-.8,.2,6.8),(-.4,.45,10.2),(.4,.2,14),(1,.4,18.2),(.4,.6,20.6)],
         [2.65,2.27,1.63,1.45,1.2,.88,.49,.15],10,"70513c")
    for i in range(10):
        t=TAU*i/10+.17
        d=Vector((math.cos(t),math.sin(t),0))
        reach=rng.uniform(3.1,4.5)
        limb(s,[d*.6+Vector((0,0,2.3)),d*1.65+Vector((0,0,.82)),d*(reach*.72)+Vector((0,0,.1)),d*reach-Vector((0,0,1.1))],
             [.72,.71,.43,.10],i,"725541")
    for j in range(13):
        angle = TAU*j/13
        fold=[]
        for x,y,z,r in [(0,0,-.45,2.18),(.04,0,1.4,1.99),(.14,-.1,3.5,1.62),(-.39,.02,5.3,1.45),(-.8,.20,6.8,1.38),(-.4,.45,10.2,1.14)]:
            t = angle + .10*math.sin(z*.47 + j)
            fold.append((x+r*math.cos(t),y+r*math.sin(t),z))
        limb(s,fold,[.25,.22,.14,.105,.08,.025],j+110,["79614b","685244","866b50"][j%3])
    crowns=[]
    for i in range(13):
        t=2.4*i+.3
        h=6+i*.91
        long=8.7-i*.32+rng.uniform(-.45,.45)
        d=Vector((math.cos(t),math.sin(t),0))
        side=Vector((-d.y,d.x,0))
        start=Vector((-.55 if i<5 else .1,.20,h))
        bend=start+d*long*.43+side*.84+Vector((0,0,2.4))
        fork=start+d*long*.68+side*.33+Vector((0,0,3.6))
        tip=start+d*long+Vector((0,0,5.05))
        limb(s,[start,bend,fork,tip],[.83-i*.032,.66-i*.023,.39,.1],i+30,"785943")
        for sign in [-1,1]:
            leaf=tip+side*sign*rng.uniform(1.4,2.9)+Vector((0,0,rng.uniform(.4,1.9)))
            limb(s,[fork,leaf-d*.7-Vector((0,0,1)),leaf],[.36,.23,.07],i+60,"896747")
            crowns.append((leaf,rng.uniform(2.75,4.1)))
        crowns.append((tip,rng.uniform(3.1,4.25)))
    crowns.append((Vector((.6,.5,21.7)),4.4))
    for center,radius in crowns:
        canopy(s,rng,center,radius)
    s.export(ROOT,"cultivation","yunling_ancient_ginkgo")


def lotus_leaf(s, x,y,z, r, phase):
    n=24
    rings=[]
    for fraction in [.025,.42,.82,1.0]:
        ring=[]
        for i in range(n+1):
            t=phase+(TAU-.19)*i/n
            size=r*fraction*(1+.045*math.sin(5*t))
            ring.append((x+size*math.cos(t),y+size*math.sin(t)*.90,z+r*(.13*fraction+.045*math.sin(t*6)*fraction**2)))
        rings.append(ring)
    for j in range(3):
        for i in range(n):
            s.surface([rings[j][i],rings[j+1][i],rings[j+1][i+1],rings[j][i+1]],[(0,1,2,3)],["458778","60a482","75ad82"][j])
    for i in range(0,n,3):
        points=[Vector(row[i])+Vector((0,0,.005)) for row in rings]
        s.curve(points,.006,"a4c58c",4)


def blossom(s, x,y,h,scale,closed):
    s.curve([(x-.08,y,-.40),(x-.07,y+.025,h*.44),(x,y,h)],.021,"648c52")
    for layer,(n,reach,lift) in enumerate([(11,.38,.18),(9,.30,.31),(7,.21,.37)]):
        for i in range(n):
            a=TAU*(i+.44*layer)/n
            d=Vector((math.cos(a),math.sin(a),0))
            side=Vector((-d.y,d.x,0))
            base=Vector((x,y,h))
            if closed:
                reach,lift=.14-.023*layer,.36+.025*layer
            rows=[]
            for t,width in [(0,.012),(.32,.083),(.67,.09),(1,.006)]:
                pos=base+scale*(d*reach*(math.sin(math.pi*t*.83) if closed else t)+Vector((0,0,lift*t**1.25)))
                rows.append([pos+side*width*scale,pos+Vector((0,0,-.031*scale*math.sin(t*math.pi))),pos-side*width*scale])
            for j,col in enumerate(["f3b4b6","ffe0d5","ec85a7"]):
                for k in range(2):
                    face=[rows[j][k],rows[j][k+1],rows[j+1][k+1],rows[j+1][k]]
                    s.surface(face,[(0,1,2,3)],col)
    if not closed:
        s.bulb(x,y,h+.13*scale,.09*scale,.09*scale,.060*scale,"f7c454",10)
        for i in range(8):
            a=TAU*i/8
            s.bulb(x+.065*math.cos(a)*scale,y+.065*math.sin(a)*scale,h+.17*scale,.015,.015,.024,"ffd679",6)


def lotus():
    s=Sculpture()
    for i,(x,y,r,h) in enumerate([(-.57,.10,.48,.035),(.21,-.47,.40,.085),(.47,.30,.53,.065),(-.18,.57,.29,.20)]):
        lotus_leaf(s,x,y,h,r,i*1.27)
        s.rod((x-.06,y,-.58),(x,y,h+.012),.018,"678f60",n=6)
    blossom(s,-.14,.08,.48,1.0,False)
    blossom(s,.56,-.24,.69,.72,True)
    s.export(ROOT,"cultivation","yunling_lotus")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bridge()
    ginkgo()
    lotus()

