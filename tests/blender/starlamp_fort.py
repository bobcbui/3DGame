"""Author the defensive sockets and the brass arrival gate of Starlamp Fort."""
import math
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, lantern, star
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

ROOT = Path(__file__).resolve().parents[2]
STONE, SHADOW = "687889", "364855"
BRASS, GOLD = "a66c42", "e6bd78"
ENAMEL, JADE, IVORY = "274e55", "72b9a7", "f3dcb3"
CORAL, OXBLOOD = "e49369", "8d4649"


def foundation(s):
    bevel_angle = math.pi / 8
    for z, radius, top, height, color in [
        (.005,1.11,1.23,.065,SHADOW), (.07,1.23,1.23,.077,STONE),
        (.147,1.23,1.16,.047,BRASS), (.194,1.16,1.08,.037,STONE),
    ]:
        s.drum(0,0,[(z,radius),(z+height,top)],color,8,phase=bevel_angle,smooth=False)
    s.drum(0,0,[(.225,.94),(.239,.95),(.247,.93)],ENAMEL,40)
    s.drum(0,0,[(.247,.59),(.254,.59)],SHADOW,32)
    # Inlaid compass rose, flat on the bed so the mechanism can sit over it.
    for i in range(8):
        angle = math.tau * i / 8
        cs, sn = math.cos(angle), math.sin(angle)
        tip = .55 if i % 2 == 0 else .38
        def at(r, tangent, z=.258):
            return (r*cs-tangent*sn, r*sn+tangent*cs, z)
        s.surface([at(0,0),at(.17,-.073),at(tip,0)],[(0,1,2)],GOLD)
        s.surface([at(0,0),at(tip,0),at(.17,.073)],[(0,1,2)],JADE)
    s.drum(0,0,[(.261,.093),(.277,.076)],IVORY,12)
    # Annular graduations outside the switchable light ring.
    for i in range(32):
        a = math.tau * i / 32
        u, v = math.cos(a), math.sin(a)
        r = .82 if i % 4 == 0 else .86
        s.rod((u*r,v*r,.253),(u*.914,v*.914,.253),.012 if i%4 else .022,GOLD,n=5)
    for side in (-1,1):
        # Opposed enamel plates are large enough to read once a tower fills the centre.
        s.box(0,side*1.035,.236,.56,.235,.041,BRASS,.025)
        s.box(0,side*1.035,.260,.51,.197,.016,ENAMEL,.009)
        for x in (-.229,.229):
            s.drum(x,side*1.035,[(.267,.015),(.277,.014)],IVORY,8)
        for x in (-.72,.72):
            s.drum(x,side*.72,[(.232,.068),(.260,.051)],GOLD,6,smooth=False)


def arrival_gate(s):
    for side in (-1,1):
        x = side * 2.23
        s.box(x,0,.18,1.05,1.05,.36,SHADOW,.09)
        s.box(x,0,.39,.95,.96,.16,GOLD,.035)
        s.drum(x,0,[(.47,.49),(.70,.46),(2.56,.35),(2.88,.43)],ENAMEL,8,phase=math.pi/8,smooth=False)
        for z,r in [(.68,.45),(1.03,.436),(2.48,.375),(2.76,.434)]:
            s.drum(x,0,[(z,r),(z+.063,r)],BRASS,8,phase=math.pi/8,smooth=False)
        for y in (-.384,.384):
            s.rod((x,y,.99),(x,y*.84,2.40),.031,GOLD,n=7)
        s.box(x,0,2.93,.95,1.03,.20,STONE,.065)
        s.box(x,0,3.08,1.12,1.06,.13,BRASS)
        # The portal opens onto the route. Side vanes and pendants stay off its centreline.
        for y in (-.44,.44):
            s.curve([(x,y,2.99),(side*2.81,y,3.22),(side*3.18,y,3.60),(side*3.33,y,3.92)],.090,BRASS)
        s.rod((side*2.82,-.43,3.28),(side*2.82,-.43,3.04),.023,GOLD)
        lantern(s,side*2.82,-.43,2.57)
        outer = [(side*a,z) for a,z in [(1.96,2.82),(2.50,2.82),(2.48,1.47),(2.26,1.61),(1.98,1.39)]]
        plate(s,outer,-.48,.060,OXBLOOD)
        plate(s,[(side*a,z) for a,z in [(2.01,2.76),(2.44,2.76),(2.44,2.70),(2.01,2.70)]],-.522,.015,GOLD)
        star(s,x,-.53,2.27,.175,CORAL)
    # Voussoirs follow a flattened arch. The rim and keystone read from both sides.
    for i in range(13):
        a = math.pi * i/13 + .008
        b = math.pi * (i+1)/13 - .008
        def arc(t, rx, rz):
            return (rx*math.cos(t), 2.77+rz*math.sin(t))
        outline = [arc(a,2.64,1.75),arc(b,2.64,1.75),arc(b,1.92,1.17),arc(a,1.92,1.17)]
        plate(s,outline,0,.87,STONE if i % 2 else "84929b")
        for y in (-.46,.46):
            plate(s,[arc(a,2.61,1.73),arc(b,2.61,1.73),arc(b,2.5,1.60),arc(a,2.5,1.60)],y,.065,GOLD)
            plate(s,[arc(a,2.02,1.27),arc(b,2.02,1.27),arc(b,1.92,1.17),arc(a,1.92,1.17)],y,.065,BRASS)
    for y in (-.51,.51):
        plate(s,[(-.40,4.37),(0,3.83),(.40,4.37),(0,4.75)],y,.18,ENAMEL)
        star(s,0,y*1.22,4.34,.286,CORAL)
    for side in (-1,1):
        s.rod((side*1.0,-.40,3.91),(side*1.0,-.40,3.60),.034,BRASS)
    s.box(0,-.41,3.51,2.29,.17,.41,GOLD)
    s.box(0,-.505,3.51,2.19,.045,.333,ENAMEL)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, author in [("compass_socket", foundation), ("arrival_gate", arrival_gate)]:
        sculpture = Sculpture()
        author(sculpture)
        sculpture.export(ROOT, "defense", name)
