"""Blender sources for the Aurora Bay starting gantry and the cloud-bridge obstacles."""
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture

ROOT = Path(__file__).resolve().parents[2]
INK, STEEL, ICE, CORAL = "24384b", "476b7b", "74ded7", "ec7765"
IVORY, GOLD, JADE, PLUM = "fff0cf", "d9a15c", "427d83", "52445e"


def plate(s, outline, y, depth, color):
    """Extruded front elevation, facing the approaching player (Blender -Y)."""
    p = list(outline)
    if sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(p, p[1:]+p[:1])) < 0:
        p.reverse()
    n = len(p)
    vertices = [(x, y+offset, z) for offset in (-depth/2, depth/2) for x, z in p]
    faces = [tuple(range(n)), tuple(reversed(range(n, 2*n)))]
    faces.extend(((i+1)%n, i, i+n, (i+1)%n+n) for i in range(n))
    s.surface(vertices, faces, color)


def gantry(s):
    for side in (-1, 1):
        def wing(outline, y, depth, tint):
            plate(s, [(side*x, z) for x, z in outline], y, depth, tint)

        x = side * 7.16
        s.box(x, 0, .22, 1.12, 1.75, .46, STEEL, .11)
        wing([(6.83,.38),(7.48,.38),(7.57,3.57),(6.51,5.43),(5.65,5.43),(6.88,3.35)], 0, .95, INK)
        wing([(7.02,.55),(7.31,.55),(7.40,3.50),(6.45,5.02),(6.10,5.02),(7.07,3.41)], -.50, .10, ICE)
        wing([(6.84,.40),(7.47,.40),(7.46,1.15),(6.85,1.03)], -.52, .14, STEEL)
        for h in (1.24,1.45,1.66):
            s.box(x,-.56,h,.35,.05,.064,IVORY)
        # Side wings frame the start panel with enamel checkerboard pennants.
        wing([(2.02,5.36),(6.38,5.00),(7.24,5.46),(7.50,5.84),(2.04,5.97)], -.06, .78, STEEL)
        wing([(2.22,5.79),(7.20,5.70),(7.44,5.92),(2.08,6.02)], -.49, .09, ICE)
        wing([(2.34,5.33),(6.39,5.08),(6.66,5.22),(2.35,5.47)], -.49, .08, CORAL)
        for col in range(10):
            for row in range(2):
                px = 2.64 + col*.29 + row*.075
                z = 5.49 - .035*(px-2.64) + .139*row
                wing([(px,z),(px+.27,z-.01),(px+.34,z+.119),(px+.07,z+.13)],
                     -.485,.035, IVORY if (col+row)%2==0 else INK)
        for y in (-.36,.36):
            s.rod((side*2.1,y,5.1),(side*6.7,y,4.88),.068,INK)
        for i in range(5):
            a=2.44+i*.78
            s.rod((side*a,-.34,5.10-.044*i),(side*(a+.52),-.34,5.52-.044*i),.040,STEEL)
    plate(s,[(-2.68,5.8),(-2.23,5.14),(2.23,5.14),(2.68,5.8),(2.39,6.07),(-2.39,6.07)],0,1.0,ICE)
    plate(s,[(-2.54,5.79),(-2.18,5.21),(2.18,5.21),(2.54,5.79),(2.33,5.99),(-2.33,5.99)],-.53,.085,INK)
    for x in (-.76,.76):
        s.rod((x,0,5.17),(x,0,4.83),.075,STEEL)
    s.box(0,-.05,4.66,2.51,.64,.61,INK,.09)
    for x in (-.79,0,.79):
        s.rod((x,-.40,4.67),(x,-.49,4.67),.261,STEEL,n=24)
        s.box(x,-.43,4.94,.60,.42,.075,INK)


def jump_rail(s):
    for x in (-.93,.93):
        s.box(x,0,.085,.36,.78,.17,PLUM,.055)
        plate(s,[(x-.13,.12),(x+.13,.12),(x+.15,.53),(x-.15,.53)],0,.58,GOLD)
    plate(s,[(-1.10,.33),(-.98,.16),(.98,.16),(1.10,.33),(.96,.55),(-.96,.55)],0,.50,"c7674f")
    s.box(0,0,.54,2.09,.56,.06,IVORY)
    for x in (-.52,.52):
        plate(s,[(x-.28,.24),(x-.06,.463),(x+.06,.463),(x+.28,.24),(x+.10,.24),(x,.334),(x-.10,.24)],
              -.271,.038,IVORY)


def slide_gate(s):
    for side in (-1,1):
        x=side*1.04
        s.drum(x,0,[(0,.226),(.14,.225),(.22,.166),(.83,.143),(1.54,.162),(1.65,.211)],
               "6b847e",8,1.27)
        for z in (.22,.81,1.51):
            s.drum(x,0,[(z-.026,.174),(z+.029,.174)],GOLD,8,1.24)
        s.box(x,0,1.72,.42,.64,.20,PLUM,.065)
    plate(s,[(-1.23,1.20),(-1.02,1.04),(1.02,1.04),(1.23,1.20),(1.18,1.65),(-1.18,1.65)],0,.72,JADE)
    plate(s,[(-1.25,1.69),(-.88,1.72),(0,2.05),(.88,1.72),(1.25,1.69),
             (1.24,1.82),(.9,1.87),(0,2.20),(-.9,1.87),(-1.24,1.82)],0,.78,GOLD)
    for side in (-1,1):
        s.rod((0,0,2.04),(side*.85,0,1.59),.058,PLUM,n=8)
    for x in (-.61,0,.61):
        plate(s,[(x-.25,1.52),(x,1.27),(x+.25,1.52),(x+.11,1.52),(x,1.414),(x-.11,1.52)],
              -.378,.035,IVORY)
    s.box(0,0,1.071,2.08,.73,.062,"b9e0c9")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for game, name, build in [("racing","aurora_start_gantry",gantry),
                              ("runner","sunstone_hurdle",jump_rail),("runner","jade_slide_gate",slide_gate)]:
        model = Sculpture()
        build(model)
        model.export(ROOT, game, name)

