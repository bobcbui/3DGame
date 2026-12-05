"""Build the individual Yunling scenery props in Blender; terrain uses the survey generator."""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, lantern, tiled_roof
from yunling_footpath import bracken

ROOT = Path(__file__).resolve().parents[2]


def crags():
    rock = Sculpture()
    # Broad fractured slabs lie against the hillside. Each has one dipped bedding
    # plane, a chamfered lip, a deep buried foot and an irregular crown.
    for i,(x,y,rx,ry,h,dip) in enumerate([
        (-1.4,.2,3.3,2.2,3.4,.42),(1.65,.8,2.65,2.25,4.6,-.36),
        (-3.4,-1.1,2.1,1.6,1.7,-.29),(.9,-1.55,2.05,1.35,1.35,.23),
        (3.25,-.9,1.65,1.22,1.94,.32)]):
        rng = random.Random(177+i)
        outline = [(-.91,-.58),(-.42,-.96),(.51,-.89),(.96,-.46),
                   (1.02,.28),(.54,.91),(-.30,.98),(-.89,.59),(-1.04,.06)]
        outline = [(u+rng.uniform(-.07,.07),v+rng.uniform(-.07,.07)) for u,v in outline]
        rings = []
        for level,spread,offset in [(-.82,.79,-.14),(.22,1.0,-.06),(.76,.96,.07),(.94,.86,.12)]:
            rings.append([(x+rx*(u*spread+offset), y+ry*v*spread,
                           h*(level + .15*u + .07*v) + dip*u + .13*math.sin(5*v+u+i))
                          for u,v in outline])
        tones = ['78878a','93a0a1','adb5a9']
        for k,(bottom,top) in enumerate(zip(rings,rings[1:])):
            for j in range(len(outline)):
                n = (j+1)%len(outline)
                rock.surface([bottom[j],bottom[n],top[n],top[j]],[(0,1,2),(0,2,3)],tones[k])
        center = (x+rx*.10,y+ry*.03,h*1.02)
        for j in range(len(outline)):
            rock.surface([center,rings[-1][j],rings[-1][(j+1)%len(outline)]],[(0,1,2)],'9da98a')
        rock.surface(rings[0],[tuple(reversed(range(len(outline))))],'687879')
    rock.export(ROOT,'cultivation','yunling_crags')


def cliff_pine(snow=False):
    pine = Sculpture()
    rng = random.Random(70196)
    frost_rng = random.Random(8195)
    # A continuous S-bend supports horizontal sprays swept to one side by wind.
    spine = [(0,0,-.50,.52),(.12,-.04,.28,.44),(.55,.07,1.47,.31),
             (.29,.16,2.42,.27),(.62,.06,3.33,.20),(1.18,.12,4.15,.13),
             (1.12,.21,4.98,.09),(1.62,.16,5.54,.045)]
    pine.rings([[(x+radius*math.cos(j*math.tau/11),y+radius*math.sin(j*math.tau/11),z)
                 for j in range(11)] for x,y,z,radius in spine], '765948', smooth=True)
    for j in range(6):
        angle = j*math.tau/6 + rng.uniform(-.25,.25)
        pine.rod((.10,0,.30), (.86*math.cos(angle),.86*math.sin(angle),-.12),
                 .19, '775b45', end=.07)
    def spray(x,y,z,width):
        # Irregular scallops along the edge keep the sky visible between boughs.
        n = 15
        phase = rng.random()*math.tau
        profile = [(math.cos(a)*r, math.sin(a)*r*.72, rng.uniform(-.07,.07))
                   for j in range(n) for a in [j*math.tau/n+phase]
                   for r in [width*rng.uniform(.78,1.10)]]
        rings = [[(x+u*spread+lean*width,y+v*spread,z+dz*width+jitter)
                  for u,v,jitter in profile]
                 for spread,lean,dz in [(.46,-.08,-.22),(.95,0,-.08),(1.0,.05,.01),(.63,.10,.16)]]
        for lower, upper, color in zip(rings,rings[1:],['32564f','497865','619377']):
            pine.rings([lower,upper],color,closed=False)
        top = (x+.16*width,y+.05*width,z+.26*width)
        for j in range(n):
            pine.surface([rings[-1][j],rings[-1][(j+1)%n],top],[(0,1,2)],
                         rng.choice(['76a17a','77a77c','81a878']))
        pine.surface(rings[0],[tuple(reversed(range(n)))],'4c7163' if snow else '365e55')
        if not snow:
            # Short needle sprays soften each pad without closing the gaps between boughs.
            for j,(u,v,jitter) in enumerate(profile):
                if j%3==0:
                    continue
                tip=(x+1.13*u,y+1.13*v,z+jitter-.14*width)
                twig=[(x+.74*u+.09*v,y+.74*v-.09*u,z+jitter+.045*width),
                      (x+u+.12*v,y+v-.12*u,z+jitter),
                      tip,(x+.91*u-.10*v,y+.91*v+.10*u,z+jitter+.045*width)]
                pine.surface(twig,[(0,1,2),(0,2,3),(3,2,1)],frost_rng.choice(['699279','87a98a','58856d']))
        if snow:
            # A crescent of wind-packed snow perches on the lee side of each
            # spray. Leave dark needles projecting beyond the snow lip.
            # Short drooping needle clusters interrupt the horizontal silhouette.
            for j in range(0,n,2):
                u,v,jitter = profile[j]
                a = frost_rng.uniform(.08,.15)
                tuft = [(x+.86*u+a*v,y+.86*v-a*u,z+jitter),
                        (x+1.07*u,y+1.07*v,z+jitter+.024),
                        (x+.93*u-a*v,y+.93*v+a*u,z+jitter-.06),
                        (x+1.14*u,y+1.14*v,z+jitter-width*frost_rng.uniform(.12,.25))]
                pine.surface(tuft,[(0,1,2),(0,3,1),(1,3,2),(2,3,0)],
                             frost_rng.choice(['547c68','65846e','446e60']))
            cap = []
            skew = frost_rng.uniform(.03,.13)
            for spread,off,dz in [(.69,.11,.085),(.77,.12,.14),(.61,.15,.22),(.29,.17,.28)]:
                cap.append([(x+u*spread+off*width,y+v*spread+skew*width,z+width*dz+jitter*.42)
                            for u,v,jitter in profile])
            for lower,upper,color in zip(cap,cap[1:],['879fae','aebfc8','c6d2d0']):
                pine.rings([lower,upper],color,closed=False)
            pine.surface(cap[-1],[tuple(range(n))],'d3d8ce')
    for index,angle,reach,lift in [(2,3.2,2.6,.82),(3,1.05,2.4,.67),(3,5.8,2.68,.95),
                                   (4,4.34,2.11,.84),(5,2.78,1.75,.75),(5,.35,1.90,.77),
                                   (6,5.15,1.34,.62),(7,1.0,1.16,.40)]:
        x,y,z,r = spine[index]
        ux,uy = math.cos(angle), math.sin(angle)
        elbow = (x+reach*.51*ux,y+reach*.51*uy,z+.16)
        pine.rod((x,y,z),elbow,r*.57,'795e4b',end=r*.39)
        for fork in [-1,0,1]:
            distance = reach*(.79 if fork else 1.02)
            tip = (x+distance*ux-.40*fork*uy,y+distance*uy+.40*fork*ux,
                   z+lift+(.19 if fork==0 else -.04))
            pine.rod(elbow,tip,r*.38,'8d7154',end=.033)
            spray(*tip,reach*(.61 if fork==0 else .40))
    spray(1.64,.20,5.68,1.02)
    pine.export(ROOT,'cultivation','yunling_snow_pine' if snow else 'yunling_cliff_pine')


def snow_cairn():
    cairn = Sculpture()
    rng = random.Random(71452)
    # Chipped, off-centre slabs overlap on their broad faces. Each layer
    # breaks at a different angle, with snow catching only the lee edge.
    slabs = [(0,0,-.29,.66,.55,.62),(.06,.01,.24,.53,.41,.34),
             (-.035,.025,.52,.42,.34,.30),(.025,-.015,.78,.33,.27,.25),
             (-.01,.03,.99,.20,.17,.27)]
    for index,(x,y,z,rx,ry,height) in enumerate(slabs):
        rotation = rng.random()*math.tau
        outline = []
        for j in range(10):
            a = math.tau*j/10 + rotation
            size = rng.uniform(.87,1.07)
            outline.append((rx*size*math.cos(a),ry*size*math.sin(a),rng.uniform(-.025,.025)))
        rings = [[(x+u*factor+dx,y+v*factor,z+h*height+.09*u+.05*v+chip)
                  for u,v,chip in outline]
                 for factor,dx,h in [(.70,-.02,.0),(.99,0,.16),(1.0,0,.62),(.78,.025,.95)]]
        for layer,(bottom,top) in enumerate(zip(rings,rings[1:])):
            for j in range(10):
                k = (j+1)%10
                color = rng.choice([['536465','60706e'],['74807f','7c8d8b','687c80'],
                                    ['9baba6','a7ada4']][layer])
                cairn.surface([bottom[j],bottom[k],top[k],top[j]],[(0,1,2,3)],color)
        cairn.surface(rings[-1],[tuple(range(10))],'a6b1ad')
        cairn.surface(rings[0],[tuple(reversed(range(10)))],'516269')
        if index in (0,2,4):
            cap = [[(x+.10*rx+u*f,y+.10*ry+v*f,z+height*h+.09*u+.05*v+chip*.5)
                    for u,v,chip in outline] for f,h in [(.76,.92),(.78,.99),(.57,1.08)]]
            cairn.rings(cap,'b7c9ce',closed=False)
            cairn.surface(cap[-1],[tuple(range(10))],'d8ddda')
    cairn.export(ROOT,'cultivation','yunling_snow_cairn')


def landmarks():
    s = Sculpture()
    s.drum(0,0,[(-.65,2.5),(.1,2.5),(.25,2.28)],'bcb2a0',8, smooth=False)
    for x in [-1.45,1.45]:
        for y in [-1.15,1.15]:
            s.drum(x,y,[(.24,.21),(.50,.24),(.58,.16),(3.15,.13)],'884e37',12)
            s.drum(x,y,[(.28,.25),(.50,.23)],'caba9e',12)
    tiled_roof(s,0,0,3.1,4.65,3.95,1.05)
    lantern(s,-1.4,-1.2,2.55)
    s.export(ROOT,'cultivation','yunling_pavilion')
    stone = Sculpture()
    stone.drum(0,0,[(-.38,.63),(.08,.62),(.17,.54),(.25,.41)],'a7a99b',8,.75,smooth=False)
    stone.box(0,0,.79,.70,.41,1.18,'768e8b',.09)
    stone.box(0,-.20,.84,.50,.052,.77,'415e61',.045)
    stone.drum(0,0,[(1.36,.46),(1.43,.50),(1.48,.38),(1.62,.26),(1.65,.11)],'99b3aa',8,.68)
    for x,h in [(-.14,.12),(0,.23),(.14,.15)]:
        stone.curve([(x-.095,-.237,.68),(x,-.237,.68+h),(x+.095,-.237,.68)],.015,'e8cd8c')
    stone.drum(0,0,[(1.64,.11),(1.71,.12),(1.83,.055),(1.88,.015)],'d6ac6d',10)
    stone.export(ROOT,'cultivation','yunling_stele')


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    crags()
    cliff_pine()
    cliff_pine(snow=True)
    snow_cairn()
    bracken()
    from yunling_garden_scenery import landscape_details, spring_herb
    landscape_details()
    spring_herb()
    if '--landscape-props' not in sys.argv:
        landmarks()

