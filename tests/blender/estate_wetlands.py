"""Original timber, tidal plants and weathered stone for the estate delta."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import beam, box, ellipse, finish, loft, mat, mesh, point
from estate_country import hung_lantern
from estate_riverside import GRANITE, OAK, OAK_CUT


RNG = random.Random(710891)
FOLIAGE = [mat("Swamp cypress needles " + str(i), color, .89) for i, color in enumerate(
    ("795141", "924c34", "b46c3c", "c6814b", "96613a", "a99651"))]
BARK = [mat("Wet cypress bark " + str(i), color, .97) for i, color in enumerate(
    ("503a30", "684434", "795443", "93725b"))]
LILY = [mat("Lily pad " + str(i), color, .50) for i, color in enumerate(
    ("527e48", "6a9b55", "89ac57", "477953"))]
PETAL = [mat("Lily petal " + str(i), color, .57) for i, color in enumerate(("fbf1da", "f3b6c3", "e7a1b0"))]
IRIS = [mat("Iris petals " + str(i), color, .67) for i, color in enumerate(("8874bd", "9e93d8", "c0ade9"))]
RUSH = mat("Iris foliage", "597f45", .82)
POLLEN = mat("Ochre stamens", "edbc57", .74)
CHALK = mat("Spring limestone", "b3ab89", .93)
MOSS = mat("Wet moss", "60754b", .98)
TWINE = mat("Hemp fishing net", "b4a183", .93)
TILE_BLUE = mat("Pavilion painted teal", "527579", .78)


def pavilion():
    # Open refuge. Corner posts and railings leave the central aisle clear.
    for x in (-2.43, 2.43):
        for z in (-1.94, 1.94):
            box("Stepped limestone footing", (x, .12, z), (.72, .28, .72), GRANITE[1], .068)
            box("Oiled post", (x, 1.77, z), (.30, 3.32, .30), OAK, .04)
            box("Painted capital", (x, 3.32, z), (.44, .24, .44), TILE_BLUE, .032)
            beam("Braced shoulder", (x, 2.42, z), (x * .71, 3.34, z), .12, OAK_CUT[2])
            beam("Braced gable", (x, 2.57, z), (x, 3.36, z * .59), .10, OAK_CUT[2])
        for h in (.57, 1.25, 3.36):
            beam("Side rail", (x, h, -2.10), (x, h, 2.1), .07 if h < 2 else .18, OAK)
        for index in range(9):
            beam("Balustrade spindle", (x, .62, -1.74 + index * .43), (x, 1.21, -1.74 + index * .43), .044, TILE_BLUE)
        box("Window seat", (x * .83, .58, 0), (.58, .13, 2.76), OAK_CUT[1], .038)
    for z in (-2.02, 2.02):
        beam("Decorative frieze", (-2.55, 3.37, z), (2.55, 3.37, z), .17, TILE_BLUE)
        for i in range(9):
            x = (i - 4) * .48
            beam("Linked frieze inlay", (x - .19, 3.28, z), (x, 3.45, z), .027, OAK_CUT[1])
            beam("Linked frieze inlay", (x, 3.45, z), (x + .19, 3.28, z), .027, OAK_CUT[1])
    craft.roof(0,3.53,0,6.42,2.59,1.52,craft.SEA)
    craft.finial(0,5.07,0,.86)
    for x in (-3.19, 3.19):
        beam("Raised ridge finial", (x * .86, 4.84, 0), (x, 5.035, 0), .12, TILE_BLUE)
    hung_lantern(-2.18, 2.68, 2.21)
    hung_lantern(2.18, 2.68, 2.21)
    finish("atlas_wetlands_pavilion")


def cypress():
    rows = [(0, -.33, 0, 1.0, .74), (.04, .22, .03, .75, .55), (.15, 1.24, .08, .39, .34),
            (.26, 4.3, .23, .28, .25), (.32, 7.41, .33, .18, .16), (.41, 10.85, .24, .088, .085),
            (.44, 13.2, .2, .029, .029), (.48, 14.05, .18, .006, .006)]
    loft("Tapered fluted trunk", rows, BARK[1], 19)
    for i in range(8):
        a = i * math.tau / 8 + RNG.uniform(-.14, .14)
        x, z = math.cos(a), math.sin(a)
        loft("Buttress roots", [(x*1.53, -.21, z*1.53, .19, .15), (x*.86, .10, z*.82, .23, .17),
                                (x*.32, 1.10, z*.34, .19, .14)], BARK[i % 4], 9)
    vertices = [[] for _ in FOLIAGE]
    faces = [[] for _ in FOLIAGE]
    for branch in range(43):
        y = 4.95 + branch * .205
        angle = branch * 2.39996
        extent = (2.58 - (y - 5.0) * .225) * RNG.uniform(.75, 1.24)
        ax, az = math.cos(angle), math.sin(angle)
        tip = (.35 + ax*extent, y + RNG.uniform(.44, 1.10), .18 + az*extent)
        elbow = (.31 + ax*extent*.47, y + .24, .18 + az*extent*.47)
        beam("Ascending branch", (.32, y, .20), elbow, .095 - branch*.0011, BARK[2])
        beam("Forked bough", elbow, tip, .066 - branch*.0007, BARK[3])
        for j in range(17):
            at = RNG.uniform(.27, 1.08)
            spread = RNG.uniform(-.68, .68) * (1.1 - at*.52)
            x = .32 + ax*extent*at - az*spread
            z = .2 + az*extent*at + ax*spread
            rise = y + (tip[1] - y)*at + RNG.uniform(-.24, .31)
            yaw = angle + RNG.uniform(-1.18, 1.18)
            ux, uz = math.cos(yaw), math.sin(yaw)
            length = RNG.uniform(.17, .47)
            width = RNG.uniform(.048, .133)
            paint = RNG.randrange(len(FOLIAGE))
            start = len(vertices[paint])
            vertices[paint].extend((point(x-ux*length*.43,rise,z-uz*length*.43),
                point(x-uz*width,rise+.09,z+ux*width), point(x+ux*length,rise+.13,z+uz*length),
                point(x+uz*width,rise-.065,z-ux*width), point(x,rise+.045,z)))
            faces[paint].extend(tuple(start + v for v in face) for face in ((0,1,4),(1,2,4),(2,3,4),(3,0,4)))
    for i, paint in enumerate(FOLIAGE):
        mesh("Feathery crown", vertices[i], faces[i], paint, True)
    finish("atlas_wetlands_cypress")


def radial_leaf(name, origin, radius, angle, paint):
    x,y,z = origin
    vertices = [point(x,y+.02,z)]
    for i in range(21):
        a = angle + .16 + (math.tau-.32)*i/20
        r = radius * (1. + .04*math.sin(i*2.4))
        vertices.append(point(x+r*math.cos(a),y+math.sin(a*2.0)*.018,z+r*math.sin(a)*.84))
    mesh(name, vertices, [(0,i+2,i+1) for i in range(20)], paint, True)


def petals(x, y, z, radius, span, lift, count, palette):
    for i in range(count):
        a = i*math.tau/count
        ux, uz = math.cos(a), math.sin(a)
        inner = point(x+ux*radius,y,z+uz*radius)
        shoulder_y = y + lift*.29
        base_reach = radius + span*.43
        tip = point(x+ux*(radius+span),y+lift,z+uz*(radius+span))
        left = point(x+ux*base_reach-uz*span*.28,shoulder_y,z+uz*base_reach+ux*span*.28)
        right = point(x+ux*base_reach+uz*span*.28,shoulder_y,z+uz*base_reach-ux*span*.28)
        fold = point(x+ux*base_reach,shoulder_y+lift*.14,z+uz*base_reach)
        mesh("Folded flower petal", [inner,left,tip,right,fold], [(0,1,4),(1,2,4),(2,3,4),(3,0,4)], palette[i % len(palette)], True)


def lily():
    for i, (x,z,r) in enumerate(((0,0,.31),(.52,.28,.26),(-.35,.22,.22),(.28,-.40,.24),(-.31,-.34,.17))):
        radial_leaf("Split water lily pad", (x,.024+i*.002,z), r, i*1.6, LILY[i % 4])
    for x,z,scale in ((.16,.13,1.),(-.27,.33,.66)):
        beam("Flower stem", (x,-.08,z), (x,.14,z), .034*scale, RUSH)
        petals(x,.117,z,.029,.121*scale,.065*scale,10,PETAL)
        petals(x,.132,z,.021,.091*scale,.093*scale,7,PETAL)
        ellipse("Golden stamen cushion", (x,.154,z), (.034*scale,.029*scale,.033*scale), POLLEN, 10)
    finish("atlas_wetlands_lilies")


def iris():
    for i in range(19):
        angle = i*2.39996
        x,z = -.19+RNG.random()*.38, -.22+RNG.random()*.44
        h = RNG.uniform(.41,.85)
        u,v = math.cos(angle),math.sin(angle)
        mesh("Iris sword leaf", [point(x,0,z),point(x+u*.13-v*.044,h*.44,z+v*.13+u*.044),
             point(x+u*.26,h,z+v*.26),point(x+u*.13+v*.044,h*.44,z+v*.13-u*.044),
             point(x+u*.16,h*.54,z+v*.16)], [(0,1,4),(1,2,4),(2,3,4),(3,0,4)], RUSH, True)
    for x,y,z in ((0,.75,-.04),(.18,.61,-.13),(-.18,.90,-.03),(.10,.70,.20)):
        beam("Slender flower stem", (x*.72,0,z*.72), (x,y,z), .021, RUSH)
        petals(x,y,z,.023,.13,-.043,3,IRIS)
        petals(x,y,z,.014,.079,.092,3,IRIS[::-1])
        ellipse("Golden throat", (x,y+.026,z), (.029,.023,.028), POLLEN, 10)
    finish("atlas_wetlands_iris")


def spring():
    for layer in range(4):
        for i in range(6):
            x = (i-2.5)*.365 + (layer % 2)*.115
            box("Weathered retaining ashlar", (x,.19+layer*.24,-.34+layer*.041),
                (.351,.222+RNG.uniform(-.015,.014),.66), GRANITE[(layer+i)%len(GRANITE)], .04)
    for i in range(7):
        x = (i-3)*.34
        box("Rounded coping", (x,1.143,-.195), (.333,.176,.82), CHALK, .049)
    for x in (-.38,.38):
        box("Stone channel flanks", (x,.69,.39), (.18,.25,.70), CHALK,.057)
    box("Stone spillway", (0,.54,.37), (.89,.18,.83), CHALK,.055)
    for x,y,z in ((-.96,.25,.057),(.86,.51,.14),(.12,1.16,-.57),(-.57,1.22,-.42)):
        ellipse("Moss mantle", (x,y,z),(.36,.05,.18),MOSS,10)
    finish("atlas_wetlands_spring")


def fishing_rack():
    for x in (-2.3,2.3):
        beam("Tapered drying pole", (x,-.18,0), (x,2.87,0), .105, OAK_CUT[1])
        beam("Cross-brace", (x,1.4,0), (x*.72,2.71,0), .065, OAK)
        box("Reused stone ballast", (x,.17,0), (.53,.39,.54), GRANITE[2], .071)
    beam("Drying rack lintel", (-2.57,2.74,0), (2.57,2.74,0), .094, OAK_CUT[0])
    beam("Weighted foot rope", (-2.2,.60,.025), (2.2,.60,.025), .027, TWINE)
    for slope in (-1.28,1.28):
        for i in range(-13,14):
            x = .27*i
            lo,hi = sorted(((-2.21-x)/slope,(2.21-x)/slope))
            lo,hi = max(0,lo),min(2.08,hi)
            if hi <= lo: continue
            beam("Knotted loose fishing net", (x+lo*slope,2.69-lo,.075*math.sin(lo*1.5)),
                 (x+hi*slope,2.69-hi,.075*math.sin(hi*1.5)), .010, TWINE, 5)
    for j in range(7):
        x = (j-3)*.65
        ellipse("Cork float", (x,2.66,.035), (.085,.103,.071), OAK_CUT[2], 9)
        ellipse("Clay sinker", (x,.55,.04), (.065,.091,.047), GRANITE[j % len(GRANITE)], 8)
    finish("atlas_wetlands_net_rack")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for build in (pavilion,cypress,lily,iris,spring,fishing_rack):
        build()
