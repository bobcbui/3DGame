"""Build the timber halls and covered walk of the Loli Sect using the island's roof kit."""
import math
from pathlib import Path
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, tiled_roof, lantern, TIMBER, GOLD

ROOT = Path(__file__).resolve().parents[2]


def teaching_hall_front(s, w, d, h):
    # Negative Y faces the arrival path. Keep the veranda clear for the guide.
    rear, front = d * .39, -d * .39
    wood, red, teal, ivory = "76483b", "a05a45", "396e70", "fae5b8"
    s.box(0, rear, 2.01, w*.86, .17, 3.62, "e0ccb2")
    s.box(0, rear-.11, .44, w*.86, .15, .42, "91877a")
    s.box(0, rear-.20, .67, w*.87, .20, .10, "d6c4a8")
    s.box(0, -d*.5-.43, .044, 3.24, .62, .14, "bba991", .06)
    s.box(0, -d*.5-.26, .117, 3.02, .46, .12, "dbc7a5", .045)
    for side in (-1, 1):
        # Leave a wide landing in the centre; the rails bookend the front steps.
        inner, outer = side * 1.66, side * w*.43
        for x in (inner, outer):
            s.box(x, front-.31, .48, .16, .17, .54, wood)
            s.box(x, front-.31, .79, .21, .21, .10, "c59866")
        for z, tint in ((.38, wood), (.69, red)):
            s.box((inner+outer)/2, front-.31, z, abs(outer-inner), .11, .09, tint)
        for portion in (.24, .50, .76):
            s.box(inner+(outer-inner)*portion, front-.31, .53, .07, .065, .26, teal)
        # Raised panels and paired bronze pulls identify the double door at eye level.
        x = side * .54
        s.box(x, rear-.18, 1.59, 1.06, .19, 2.69, red)
        s.box(x, rear-.30, .81, .83, .065, .77, wood)
        s.box(x, rear-.34, .81, .67, .05, .59, "b47453")
        s.box(x, rear-.30, 2.10, .81, .09, 1.14, teal)
        for dx in (-.27, 0, .27):
            s.box(x+dx, rear-.36, 2.10, .036, .036, 1.11, "e1b174")
        for z in (1.63, 2.04, 2.54):
            s.box(x, rear-.37, z, .81, .035, .037, "e1b174")
        s.drum(side*.16, rear-.35, [(1.28,.066),(1.36,.073)], GOLD, 10, finish="metal")
        pull = [(side*.16+.057*math.cos(i*math.tau/12), rear-.392,
                 1.26+.073*math.sin(i*math.tau/12)) for i in range(13)]
        s.curve(pull, .014, GOLD, 7, "metal")
        s.box(side*1.14, rear-.21, 1.65, .15, .31, 2.89, wood)
        # Two paper casements with a centered lozenge and a deep projecting sill.
        x = side * 2.30
        s.box(x, rear-.16, 1.93, 1.77, .17, 1.63, wood)
        s.box(x, rear-.27, 1.93, 1.58, .08, 1.43, ivory)
        for dx in (-.62, -.47, 0, .47, .62):
            s.box(x+dx, rear-.33, 1.93, .045, .05, 1.43, wood)
        for dz in (-.53, -.39, .39, .53):
            s.box(x, rear-.34, 1.93+dz, 1.58, .05, .042, wood)
        diamond = [(x+dx, rear-.35, 1.93+dz) for dx,dz in [(0,.39),(.47,0),(0,-.39),(-.47,0),(0,.39)]]
        s.curve(diamond, .026, wood, 6)
        s.box(x, rear-.26, 1.09, 1.96, .34, .13, "a78262")
        # Stepped corbels under the front purlin.
        x = side * w*.43
        s.drum(x, front, [(.21,.29),(.34,.29),(.43,.22),(.49,.19)], "b6aa92", 12)
        for z, length, tint in [(3.36,.45,red),(3.52,.73,teal),(3.69,1.02,red),(3.85,1.28,teal)]:
            s.box(x, front, z, length, .32, .17, tint)
    s.box(0, rear-.22, 3.07, 2.53, .33, .23, wood)
    s.box(0, rear-.30, 3.21, 2.66, .33, .10, GOLD)
    s.box(0, rear-.20, 3.53, w*.85, .19, .46, teal)
    for z in (3.32, 3.73):
        s.box(0, rear-.31, z, w*.86, .075, .05, "d9b880")
    s.box(0, front, h-.25, w*.84, .28, .23, red)
    s.box(0, front-.14, h-.49, 2.80, .12, .66, wood)
    s.box(0, front-.21, h-.49, 2.66, .052, .55, GOLD)
    s.box(0, front-.245, h-.49, 2.56, .035, .46, "315c59")
    for x in (-w*.31, w*.31):
        lantern(s, x, front, h-.86)


def hall(s, w, d, open_sides=False):
    h = 3.4 if open_sides else 4.1
    s.box(0, 0, -.36, w+.4, d+.5, .9, "a89f87", .13)
    s.box(0, 0, .13, w+.62, d+.7, .17, "ddcdb2", .08)
    for x in (-w*.43, 0, w*.43):
        for y in (-d*.39, d*.39):
            if not open_sides and x == 0:
                continue
            s.drum(x,y,[(.20,.23),(.38,.25),(.49,.17),(h,.14)],"975746",12)
            s.box(x,y,h-.2,.63,.44,.20,GOLD)
    s.box(0,0,h-.04,w,d,.22,TIMBER)
    if not open_sides:
        teaching_hall_front(s, w, d, h)
    tiled_roof(s,0,0,h+.05,w+1.5,d+1.35,1 if open_sides else 1.58)


def wall(s):
    s.box(0, 0, -.05, 3.2, .46, .82, "aea491")
    s.box(0, 0, .9, 3.14, .25, 1.21, "eddfbd")
    for x in (-1.52, 1.52):
        s.box(x, 0, .96, .18, .35, 1.55, TIMBER)
    for side in (-1, 1):
        y = side * .14
        s.box(0, y, .95, 1.35, .05, .74, "536e68")
        for i in range(-2, 3):
            s.box(i*.25, side*.18, .95, .035, .045, .72, "d6ad72")
        for z in (.6, .95, 1.30):
            s.box(0, side*.18, z, 1.36, .045, .035, "d6ad72")
    tiled_roof(s, 0, 0, 1.55, 3.18, .62, .21)


def silk_rack(s):
    for x in (-.94, .94):
        s.box(x, 0, .10, .26, .74, .20, TIMBER)
        s.rod((x, 0, .15), (x, 0, 1.94), .067, TIMBER)
        s.bulb(x, 0, 1.96, .09, .09, .09, GOLD)
    s.rod((-1.08, 0, 1.79), (1.08, 0, 1.79), .04, GOLD)
    for i, (color, hem) in enumerate([("cf8386", .39), ("a5c8bd", .54), ("ae9ac3", .44)]):
        x = (i - 1) * .53
        for side in (-1, 1):
            folds = [(x + j*.049, side*(.034 + .028*math.cos(j*math.pi/2)), h)
                     for h in (hem, hem+.06, 1.70, 1.78) for j in range(-4, 5)]
            for k in range(3):
                faces = [(k*9+j, k*9+j+1, (k+1)*9+j+1, (k+1)*9+j) for j in range(8)]
                s.surface(folds, faces if side < 0 else [face[::-1] for face in faces], GOLD if k == 0 else color)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name,w,d,opened in [("sect_main_hall",8.1,4.6,False),("sect_gallery",6.4,2.25,True)]:
        model = Sculpture()
        hall(model,w,d,opened)
        model.export(ROOT,"cultivation",name)
    for name, build in [("sect_garden_wall", wall), ("sect_silk_rack", silk_rack)]:
        model = Sculpture()
        build(model)
        model.export(ROOT, "cultivation", name)

