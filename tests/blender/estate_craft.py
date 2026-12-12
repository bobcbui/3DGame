"""Architectural details for the atlas. Dimensions use Godot's metre and Y-up basis."""

import math
import random

import bpy
from mathutils import Matrix, Vector

from princess_estate import beam, box, mat, mesh, point, loft, gold, iron


def pigment(name, color, rough=.77, metal=0, glow=0):
    return bpy.data.materials.get(name) or mat(name, color, rough, metal, glow)


def palette(name, colors):
    return [pigment(name + " " + h, h) for h in colors.split()]


TERRA = palette("Sun-baked pantile", "993e32 b85838 c86040 cf7548 da8054")
MOSS = palette("Mossy shake", "565d45 656945 797a47 888949 777a51")
SEA = palette("Harbor glaze", "263d5d 355577 45708a 5789a3 37647e")
FROST = palette("Fir snow", "a5bcd5 c9d8e8 d8e6f3 dbe9fa e8f4ff")
LIME = pigment("Lime plaster cottage", "f2d6aa", .89)
DARK = pigment("Seasoned chestnut", "59352a")
OAK = pigment("Peeled chestnut", "975b35")
LIGHT = pigment("Cut ends", "c68650")
PANE = pigment("Honeyed cased glass", "f6c879", .43, .05, .12)
INDIGO = pigment("Indigo noren", "324e7d")
LEAVES = palette("Vine", "42673e 78a13c 97b83c")
PETALS = palette("Geranium", "fff3c7 f09370 e9ae38")


def roof(x, y, z, length, half, rise, tiles, *, across=False, infill=None):
    """Lapped, clipped shingles with a slightly dished silhouette and closed soffit."""
    rng = random.Random(round((length + half + x)*500))
    edge = length * .5
    small = half < 1.9
    courses = max(3, round(math.hypot(half, rise) / (.33 if small else .43)))
    count = max(4, round(length / (.36 if small else .45)))
    cap = SEA if tiles in (MOSS, FROST) else tiles
    gauge = .10 if small else .17

    def at(s, h, t):
        return (x+t, y+h, z-s) if across else (x+s, y+h, z+t)

    def height(v):
        return rise*(1-v)*(1-.22*v)

    def line(a, b, w, finish):
        beam("Trim", at(*a), at(*b), w, finish, 8)

    # One mesh per tint, including the fascia return on the lowest course.
    batches = {m: ([], []) for m in tiles}
    for sign in (-1, 1):
        for row in range(courses):
            a, b = row/courses, (row+1)/courses
            under = [point(*at(u, height(t), sign*half*t))
                     for t in (a,b) for u in (-edge,edge)]
            mesh("Roof deck", under, [(0,1,3,2),(2,3,1,0)], DARK)
            for c in range(count + row%2):
                start = (c-.5*(row%2))/count
                left = max(-edge, length*(start-.5)) + .004
                right = min(edge, length*(start-.5+1/count)) - .004
                v = b + rng.uniform(.01,.06)/courses
                top = height(a)+.026
                low = height(v)+rng.uniform(.066,.092)
                if tiles is FROST:
                    low += rng.uniform(.03,.09)
                cut = min(.047, .22*(right-left))
                outline = [(left,top,a),(right,top,a),(right,low+.016,v-.06/courses),
                           (right-cut,low,v),(left+cut,low,v),(left,low+.016,v-.06/courses)]
                verts, faces = batches[rng.choice(tiles)]
                index = len(verts)
                verts.extend(point(*at(u, h, sign*half*t)) for u,h,t in outline)
                verts.extend(point(*at(u,h-.092,sign*half*t)) for u,h,t in outline[2:])
                for face in [(0,1,2,3,4,5),(2,6,7,3),(3,7,8,4),(4,8,9,5),(1,6,2),(0,5,9)]:
                    faces.append(tuple(index+j for j in (face[::-1] if sign>0 else face)))
        line((-edge,-.045,sign*half),(edge,-.045,sign*half),gauge*1.25,DARK)
        if not small:
            for i in range(count):
                s = -edge + (i+.5)*length/count
                box("Visible rafter tail", at(s,-.14,sign*(half-.13)),
                    (.41,.135,.123) if across else (.123,.135,.41), OAK, .01)
        for end in (-edge,edge):
            for i in range(4):
                a,b = i/4,(i+1)/4
                line((end,height(a)-.02,sign*half*a),(end,height(b)-.02,sign*half*b),gauge,DARK)
                line((end,height(a)+.064,sign*half*a),(end,height(b)+.064,sign*half*b),gauge*.64,cap[1])
        if infill:
            u = sign*(edge-.065)
            outline = [point(*at(u,0,-half)),point(*at(u,0,half))]
            outline += [point(*at(u,height(abs(i)/4),half*i/4)) for i in range(3,-4,-1)]
            mesh("Lime tympanum",outline,[tuple(range(9)),tuple(reversed(range(9)))],infill)
            line((sign*edge,.04,-half),(sign*edge,.04,half),gauge,DARK)
            line((sign*edge,0,0),(sign*edge,rise,0),gauge,DARK)
    for paint,(vertices,faces) in batches.items():
        if faces:
            mesh("Split shakes",vertices,faces,paint)
    line((-edge-.09,rise+.06,0),(edge+.09,rise+.06,0),gauge*1.42,cap[0])
    n = math.ceil(length/.65)
    for i in range(n+1):
        u = i*length/n-edge
        line((u-.032,rise+.065,0),(u+.032,rise+.065,0),gauge*1.65,cap[2])


def dormer(x,y,z,w,depth,tiles):
    """Small gabled, glazed roof window. Base height meets the main roof."""
    h = w*.55
    roof(x,y,z-depth*.5,depth+.22,w*.59,h*1.12,tiles,across=True,infill=DARK)
    for side in (-1,1):
        a=x+side*w*.445
        b=x+side*w*.39
        mesh("Dormer cheeks",[point(a,y,z),point(a,y,z-depth),point(a,y+h*.73,z-depth)],
             [(0,1,2),(0,2,1)], DARK)
        mesh("Glowing triangle",[point(b,y+.07,z+.067),point(x,y+.07,z+.067),point(x,y+h*.87,z+.067)],
             [(0,1,2),(0,2,1)],PANE)
        for j in (1,2):
            box("Leaded lights",(x+side*j*w*.122,y+.23*h,z+.078),(.035,h*(.95-j*.23),.035),OAK,0)
    box("Mullion",(x,y+h*.46,z+.086),(.057,h*.93,.058),DARK,.006)
    box("Transom",(x,y+h*.36,z+.085),(w*.56,.034,.034),DARK,0)
    box("Drip sill",(x,y+.02,z+.07),(w*1.04,.12,.16),OAK,.014)


def planter(x,y,z,w,seed=0):
    box("Window trough",(x,y,z),(w,.19,.32),OAK,.022)
    box("Trough rim",(x,y+.084,z),(w+.06,.055,.36),LIGHT,.009)
    rng = random.Random(seed+round(x*63))
    # Faceted leaves and five-petal rosettes face out and up, no alpha sorting.
    clusters = {m:([],[]) for m in LEAVES+PETALS}
    for i in range(round(w*14)):
        o = point(x+rng.uniform(-.5,.5)*w,y+rng.uniform(.09,.24),z+rng.uniform(.04,.21))
        verts,faces = clusters[rng.choice(LEAVES)]
        for k in range(3):
            d = Vector((rng.uniform(-.15,.15),rng.uniform(-.16,.07),rng.uniform(-.14,.17)))
            a = d.cross(Vector((0,1,1))).normalized()*.052
            j=len(verts)
            verts.extend([o,o+d*.56+a,o+d,o+d*.56-a,o+d*.47+Vector((0,-.028,.027))])
            faces.extend([(j+k,j+(k+1)%4,j+4) for k in range(4)])
        if i%2:
            continue
        o += Vector((0,-.10,.077))
        verts,faces = clusters[rng.choice(PETALS)]
        for k in range(5):
            j=len(verts)
            verts.append(o)
            for a,r in [(k-.37,.058),(k,.074),(k+.37,.058)]:
                t=a*math.tau/5
                verts.append(o+Vector((math.cos(t),math.sin(t)*.5,math.sin(t)*.866))*r)
            faces.append((j,j+1,j+2,j+3))
    for paint,(vertices,faces) in clusters.items():
        if faces:
            mesh("Summer flower box",vertices,faces,paint)


def valance(x,y,z,w,cloth=INDIGO,panels=4):
    beam("Curtain rod",(x-w*.55,y,z),(x+w*.55,y,z),.056,DARK)
    for i in range(panels):
        u=x+w*((i+.5)/panels-.5)
        box("Split curtain",(u,y-.30,z),(w/panels-.02,.58,.05),cloth,.009)
        box("Bound hem",(u,y-.564,z+.03),(w/panels-.022,.027,.011),gold,0)
        for side in (-1,1):
            box("Tie",(u+side*w*.31/panels,y-.01,z),(.045,.13,.074),cloth,.009)


def finial(x,y,z,r=1.):
    beam("Weather vane pin",(x,y-.08,z),(x,y+1.22*r,z),.059*r,gold)
    beam("Compass",(x-.54*r,y+.46*r,z),(x+.54*r,y+.46*r,z),.045*r,gold)
    for a in (0,math.pi*.5):
        pts=[point(x,y+r*.92,z)]
        for j in range(8):
            b=j*math.pi/4
            v=r*(.48 if j%2==0 else .145)
            pts.append(point(x+math.cos(a)*math.sin(b)*v,y+.92*r+math.cos(b)*v,z+math.sin(a)*math.sin(b)*v))
        mesh("Gilt compass rose",pts,[(0,j+1,(j+1)%8+1) for j in range(8)],gold)


def turn_since(before, angle=math.pi):
    bpy.context.view_layer.update()
    for ob in set(bpy.context.scene.objects)-before:
        ob.matrix_world = Matrix.Rotation(angle,4,"Z") @ ob.matrix_world


def pendant(x,y,z):
    """A smaller matching six-sided fixture for covered entrances."""
    honey = pigment("Butter lantern", "ffd984", .35, .02, .48)
    beam("Attachment",(x,y+.29,z-.23),(x,y+.29,z),.041,iron)
    beam("Pendant",(x,y+.29,z),(x,y+.15,z),.028,iron)
    loft("Frosted lantern",[(x,y-.155,z,.111,.111),(x,y+.13,z,.141,.141)],honey,6,False)
    loft("Folded cap",[(x,y+.123,z,.169,.169),(x,y+.144,z,.171,.171),
                        (x,y+.227,z,.039,.039)],DARK,6,False)
    for j in range(6):
        a=j*math.tau/6
        dx,dz=math.cos(a),math.sin(a)
        beam("Bronze rim",(x+.111*dx,y-.16,z+.111*dz),(x+.142*dx,y+.14,z+.142*dz),.019,gold,5)
    loft("Brass shoe",[(x,y-.192,z,.089,.089),(x,y-.161,z,.124,.124),
                        (x,y-.134,z,.126,.126)],gold,6,False)


def armillary(x,y,z,r):
    beam("Astrolabe plinth",(x,y-.07,z),(x,y+.36*r,z),r*.46,gold,12)
    for elevation,tilt in ((.25,0),(1.21,.85),(1.67,-.86)):
        axis = Vector((math.cos(tilt),math.sin(tilt),0))
        vertical = Vector((-math.sin(tilt)*math.cos(elevation),math.cos(tilt)*math.cos(elevation),math.sin(elevation)))
        center = Vector((x,y+1.25*r,z))
        def pos(i):
            t=math.tau*i/24
            return center + (math.cos(t)*axis + math.sin(t)*vertical)*r
        for j in range(24):
            beam("Gilt brass ecliptic",pos(j),pos(j+1),.073*r,gold,5)
    loft("Orrery sun",[(x,y+r*h,z,r*d,r*d) for h,d in ((.97,.02),(1.24,.27),(1.51,.02))],gold,8,False)


def observatory(y):
    box("Observation gallery",(0,y,0),(4.18,.20,2.53),DARK,.04)
    for s in (-1,1):
        box("Observatory rail",(0,y+.64,s*1.24),(4.20,.089,.105),OAK)
        for x in (-2,-.66,.66,2):
            box("Telescope deck post",(x,y+.35,s*1.24),(.12,.75,.12),OAK)
        for i in range(3):
            for d in (-1,1):
                x=(i-1)*1.33
                beam("Cross bracing",(x-.62*d,y+.09,s*1.24),(x+.62*d,y+.62,s*1.24),.075,OAK,5)
    x = -.82
    loft("Blue dome skirt",[(x,y,0,1.01,1.01),(x,y+.89,0,1.01,1.01)],SEA[1],24,False)
    for h in (.68,.9):
        beam("Observatory band",(x,y+h,0),(x,y+h+.073,0),2.15,gold,24)
    steps=[(math.cos(i*math.pi/16)*1.07,math.sin(i*math.pi/16)*.99) for i in range(9)]
    loft("Glazed dome",[(x,y+.93+b,0,max(.023,a),max(.023,a)) for a,b in steps],SEA[3],24)
    for i in range(8):
        angle=math.pi*i*.25
        for (a,b),(c,d) in zip(steps,steps[1:]):
            beam("Gilt meridian",(x+a*math.cos(angle),y+.93+b,a*math.sin(angle)),
                 (x+c*math.cos(angle),y+.93+d,c*math.sin(angle)),.052,gold,5)
    finial(x,y+1.9,0,.38)
    armillary(1.18,y+.115,.23,.82)


def awning(x,y,z,w):
    """Sewn scalloped indigo awning, with a warm narrow binding."""
    count = max(4,round(w/.43))
    for i in range(count):
        u,v = x+w*(i/count-.5), x+w*((i+1)/count-.5)
        panel = [point(x1,h,z1) for x1,h,z1 in
                 ((u,y,z),(v,y,z),(v,y-.28,z+.77),(u,y-.28,z+.77),
                  (u,y-.42,z+.77),((u+v)*.5,y-.51,z+.77),(v,y-.42,z+.77))]
        mesh("Canopy gore",panel,[(0,3,2,1),(3,4,5,6,2)],INDIGO)
        beam("Piping",(u,y,z),(u,y-.28,z+.77),.021,LIGHT,5)
        for edge in (u,v):
            beam("Scallop binding",(edge,y-.42,z+.77),((u+v)*.5,y-.51,z+.77),.029,gold,5)
    for edge in (x-w*.5,x+w*.5):
        beam("Canopy stay",(edge,y-.56,z),(edge,y-.30,z+.76),.052,DARK)
