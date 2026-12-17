"""Build the individual Yunling scenery props in Blender; terrain uses the survey generator."""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, lantern, tiled_roof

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
    rock.export(ROOT, None, 'yunling_crags', ROOT / "content/models")


def landmarks():
    s = Sculpture()
    s.drum(0,0,[(-.65,2.5),(.1,2.5),(.25,2.28)],'bcb2a0',8, smooth=False)
    for x in [-1.45,1.45]:
        for y in [-1.15,1.15]:
            s.drum(x,y,[(.24,.21),(.50,.24),(.58,.16),(3.15,.13)],'884e37',12)
            s.drum(x,y,[(.28,.25),(.50,.23)],'caba9e',12)
    tiled_roof(s,0,0,3.1,4.65,3.95,1.05)
    lantern(s,-1.4,-1.2,2.55)
    s.export(ROOT, None, 'yunling_pavilion', ROOT / "content/models")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    crags()
    landmarks()
