"""Connected limestone shelves and weathered openings above the Moon Bridge."""

import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))

from estate_moon_streets import crest_leaves, crest_section, moss, rock
from estate_woodland import foliage
from princess_estate import finish, mesh, point


def limestone(label, vertices, faces, slots):
    body = mesh(label, vertices, faces, rock[0], True)
    for paint in rock[1:] + moss:
        body.data.materials.append(paint)
    for face, slot in zip(body.data.polygons, slots):
        face.material_index = slot
    data = bmesh.new()
    data.from_mesh(body.data)
    bmesh.ops.recalc_face_normals(data, faces=list(data.faces))
    data.to_mesh(body.data)
    data.free()


def lower_spur():
    outline = [(-13.64,.32,5.95,8.72),(-10.12,.48,5.78,7.83),(-6.58,.20,4.93,6.83),
               (-2.85,-.45,3.92,5.79),(1.42,-.59,3.13,4.54),(5.25,-.40,2.26,3.38),
               (8.26,.37,1.73,2.46),(10.62,1.11,1.15,1.64),(12.48,2.12,.67,.93),(13.65,3.04,.11,.23)]
    rng = random.Random(14731)
    vertices, faces, slots = [], [], []
    sides = 30
    steps = (len(outline)-1)*5
    for index in range(steps+1):
        x,y,rise,depth = crest_section(outline,index/5)
        for side in range(sides):
            angle = math.tau * side / sides
            ridge = .18*math.sin(angle*7.0+index*.26)+.17*math.cos(angle*11.0-index*.34)
            chipped = (ridge+.15*math.sin(index*.83+angle*2.7))*min(depth,1.0)
            front = depth*math.cos(angle)+.66*math.sin(index*.12)+chipped*.69
            vertices.append(point(x+chipped*.72,y+(rise+chipped)*math.sin(angle),front))
    for index in range(steps):
        for side in range(sides):
            start = index*sides
            nxt = (side+1) % sides
            faces.append((start+side,start+nxt,start+sides+nxt,start+sides+side))
            turf_edge = .72+.12*math.sin(index*.53)+.08*math.sin(side*1.12)
            grass = index<steps-3 and turf_edge<math.sin(math.tau*(side+.5)/sides)
            slots.append(len(rock)+rng.randrange(len(moss)) if grass else (index//7+side//6)%len(rock))
    end = steps*sides
    faces.extend((tuple(reversed(range(sides))),tuple(range(end,end+sides))))
    slots.extend((0,3))
    limestone("Rooted lower crescent with thick bedding and an upturned tip",vertices,faces,slots)
    shrubs = []
    for i in range(23):
        along = .65+i*.35
        x,y,rise,depth = crest_section(outline,along)
        shrub = min(1.0,depth*.55)
        for side in (-1,1):
            if side==1 and i%3==0: continue
            shrubs.append((x+rng.uniform(-.32,.39),y+rise+rng.uniform(.03,.48)*shrub,
                           depth*side*rng.uniform(.10,.42)+.60*math.sin(along*.60),
                           rng.uniform(.62,1.15)*shrub,rng.uniform(.46,.98)*shrub,
                           rng.uniform(.58,1.14)*shrub,38))
    foliage(shrubs,crest_leaves,leaf_scale=.49,rng=rng)
    finish("atlas_moon_lower_spur",combine=False)


def window_outline(center, radius, spring, rise):
    left,right = center-radius,center+radius
    outline = [(left-.66,-6.72),(left-.36,-2.94),(left-.21,.31)]
    for i in range(21):
        angle = math.pi*(1-i/20)
        wave = math.sin(angle)
        x = center+radius*math.cos(angle)+.16*math.sin(angle*6.0)*wave
        y = spring+rise*wave+.22*math.sin(angle*3.0)*wave+.16*math.sin(angle*8.0)
        outline.append((x,y))
    outline.extend(((right+.21,.36),(right+.43,-3.23),(right+.67,-6.83)))
    return outline


def window_ridge(x):
    grades = [(-14.6,4.40),(-11.8,5.62),(-9.20,7.82),(-7.35,9.12),(-5.40,10.38),
              (-3.42,11.02),(-1.18,10.34),(1.08,8.98),(3.28,9.28),(5.27,8.80),
              (7.61,7.33),(10.12,5.92),(12.90,4.82),(15.1,3.45)]
    for (a,ya),(b,yb) in zip(grades,grades[1:]):
        if x<=b:
            return ya+(yb-ya)*(x-a)/(b-a)+.27*math.sin(x*2.20)
    return grades[-1][1]


def rock_windows():
    plan_path = Path(__file__).resolve().parents[2]/"content/tables/source/estate_harbor_plan.json"
    openings = json.loads(plan_path.read_text(encoding="utf-8"))["moon_street"]["window_openings"]
    outline = [(-14.6,-6.45),(-12.85,-8.11),(-11.37,-8.45),(-9.14,-7.91)]
    outline.extend(window_outline(*openings[0]))
    outline.extend(((-.08,-7.63),(.31,-7.91),(.77,-7.65)))
    outline.extend(window_outline(*openings[1]))
    outline.extend(((7.94,-8.20),(9.33,-8.45),(12.07,-7.86),(14.2,-6.91),(15.1,-6.65)))
    rng = random.Random(4832)
    vertices, faces, slots = [], [], []
    # The wall folds close over a shared ridge and continue underneath both openings.
    wall_folds = ((0.0,0.0),(.19,.25),(.46,.43),(.72,.16),(1.0,-.23))
    ridge_folds = (.64,.19,-.19,-.64)
    bottom_folds = (-.65,-.19,.19,.65)
    ring_count = len(wall_folds)*2+len(ridge_folds)+len(bottom_folds)
    for x,low in outline:
        crown = max(low+1.06,window_ridge(x))
        width = 3.72+.69*math.cos(x*.33)+.29*math.sin(x*.74)
        drift = .45*math.sin(x*.17)+.26*math.cos(x*.26)
        body = [(low+(crown-low)*v,width+.56*ledge,0.0) for v,ledge in wall_folds]
        body.extend((crown+.24*(1.0-abs(z)),width*z,.31*math.cos(x*.54+z)) for z in ridge_folds)
        body.extend((low+(crown-low)*v,-width-.49*ledge,.16*math.sin(v*4.1)) for v,ledge in reversed(wall_folds))
        body.extend((low+.19*(1.0-abs(z)),width*z,.09*math.cos(x*.91+z)) for z in bottom_folds)
        for side,(y,z,shift) in enumerate(body):
            chip = .094*math.sin(x*2.87+side*.53)+.076*math.sin(x*1.01-side*2.15)
            vertices.append(point(x+shift+chip*.65,y+chip*.66,z+drift+chip))
    for i in range(len(outline)-1):
        for face in range(ring_count):
            a = i*ring_count+face
            b = i*ring_count+(face+1)%ring_count
            faces.append((a,b,b+ring_count,a+ring_count))
            mossy = 4<=face<=8 and math.sin(outline[i][0]*.61+face*.53)>.12
            slots.append(len(rock)+(i+face)%len(moss) if mossy else (i//5+face//4)%len(rock))
    final = (len(outline)-1)*ring_count
    faces.extend((tuple(reversed(range(ring_count))),tuple(range(final,final+ring_count))))
    slots.extend((0,2))
    limestone("Continuous weathered limestone buttress with twin open vaults",vertices,faces,slots)
    canopy = []
    for x in (-12.25,-10.91,-9.12,-8.02,-6.79,-5.03,-4.19,-2.52,-1.25,.94,2.10,3.78,4.88,6.68,8.68,9.14,11.18,13.10):
        for _ in range(3):
            canopy.append((x+rng.uniform(-.52,.68),window_ridge(x)+rng.uniform(.02,.45),rng.uniform(-1.62,1.64),
                           rng.uniform(.65,1.20),rng.uniform(.46,.98),rng.uniform(.61,1.28),39))
    foliage(canopy,crest_leaves,leaf_scale=.51,rng=rng)
    finish("atlas_moon_rock_windows",combine=False)


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    lower_spur()
    rock_windows()

