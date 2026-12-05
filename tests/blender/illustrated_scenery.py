"""Build the illustrated landmarks. Coordinates are Blender metres, with Z up."""
import math
import random
import sys
from functools import lru_cache
from pathlib import Path

import bpy
from mathutils import Vector

TAU = math.tau
CREAM, STONE, SHADE = "f2dfb2", "b5a28e", "7e7180"
BRONZE, GOLD, INK = "945b39", "edb95f", "253e4a"
TILE, JADE, TIMBER = "286771", "62bcab", "915734"
LEAF = ["2f6141", "5a8848", "86a64d", "b1bb58"]


@lru_cache(None)
def rgba(hex_color):
    return tuple(int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (1,)


class Sculpture:
    def __init__(self):
        self.points = []
        self.faces = []
        self.finishes = []
        self.colors = []
        self.smooth = []

    def surface(self, vertices, faces, color, finish="paint", smooth=False):
        base = len(self.points)
        self.points.extend(vertices)
        for face in faces:
            self.faces.append(tuple(base + i for i in face))
            self.colors.append(color)
            self.finishes.append(finish)
            self.smooth.append(smooth)

    def rings(self, rings, color, finish="paint", smooth=False, closed=True):
        n = len(rings[0])
        sides = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)
                 for i in range(len(rings) - 1) for j in range(n)]
        if closed:
            sides += [tuple(reversed(range(n))), tuple(range(n * (len(rings) - 1), n * len(rings)))]
        self.surface([p for row in rings for p in row], sides, color, finish, smooth)

    def drum(self, x, y, profile, color, n=20, aspect=1, finish="paint", smooth=True, phase=0):
        self.rings([[(x + math.cos(TAU * i / n + phase) * r, y + math.sin(TAU * i / n + phase) * r * aspect, z)
                     for i in range(n)] for z, r in profile], color, finish, smooth)

    def box(self, x, y, z, w, d, h, color, bevel=.04, finish="paint"):
        cut = min(bevel, w * .19, d * .19, h * .22)
        def outline(level, inset):
            a, b = w / 2 - inset, d / 2 - inset
            c = min(cut, a * .35, b * .35)
            return [(x + u, y + v, level) for u, v in [
                (-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
                (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]]
        self.rings([outline(z - h/2, cut), outline(z - h/2 + cut, 0),
                    outline(z + h/2 - cut, 0), outline(z + h/2, cut)], color, finish)

    def rod(self, a, b, r, color, end=None, n=8, finish="paint"):
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        u = axis.cross(Vector((0, 0, 1)) if abs(axis.z) < .92 else Vector((0, 1, 0))).normalized()
        v = axis.cross(u)
        ring = [u * math.cos(TAU*i/n) + v * math.sin(TAU*i/n) for i in range(n)]
        self.rings([[p + k * step for step in ring] for p, k in [(a, r), (b, r if end is None else end)]],
                   color, finish, True)

    def curve(self, points, r, color, n=7, finish="paint"):
        # A shared cross section at each bend keeps the outline continuous.
        points = list(map(Vector, points))
        rings = []
        for i, point in enumerate(points):
            axis = (points[min(i+1,len(points)-1)] - points[max(i-1,0)]).normalized()
            u = axis.cross(Vector((0, 1, 0)) if abs(axis.y) < .9 else Vector((0, 0, 1))).normalized()
            v = axis.cross(u)
            rings.append([point + r * (u * math.cos(TAU*j/n) + v * math.sin(TAU*j/n)) for j in range(n)])
        self.rings(rings, color, finish, True)

    def bulb(self, x, y, z, rx, ry, rz, color, n=12, finish="paint"):
        self.drum(x, y, [(z + rz*math.sin(t), max(.002,rx*math.cos(t)))
                         for t in [-1.56,-1.1,-.6,0,.6,1.1,1.56]], color,n,ry/rx,finish)

    def export(self, project, game, name, directory=None):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        finishes = sorted(set(self.finishes))
        for finish in finishes:
            mat = bpy.data.materials.get("Landmark_" + finish)
            if not mat:
                mat = bpy.data.materials.new("Landmark_" + finish)
                mat.use_nodes = True
                shader = mat.node_tree.nodes.get("Principled BSDF")
                shader.inputs["Roughness"].default_value = .42 if finish=="metal" else .81
                shader.inputs["Metallic"].default_value = .4 if finish=="metal" else 0
                colors = mat.node_tree.nodes.new("ShaderNodeVertexColor")
                colors.layer_name = "Pigment"
                mat.node_tree.links.new(colors.outputs["Color"], shader.inputs["Base Color"])
                if finish == "light":
                    shader.inputs["Emission Color"].default_value = (.32,.82,.66,1)
                    shader.inputs["Emission Strength"].default_value = .45
            mesh.materials.append(mat)
        pigment = mesh.color_attributes.new(name="Pigment", type="BYTE_COLOR", domain="CORNER")
        for face, color, finish, smooth in zip(mesh.polygons,self.colors,self.finishes,self.smooth):
            face.material_index = finishes.index(finish)
            face.use_smooth = smooth
            for i in face.loop_indices:
                pigment.data[i].color_srgb = rgba(color)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        directory = directory or project / "games" / game / "assets" / "models"
        target = directory / (name + ".glb")
        target.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(target),use_selection=True,export_yup=True,
                                  export_cameras=False,export_lights=False,export_animations=False)
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(mesh)


def lantern(s, x, y, z):
    s.rod((x,y,z+.25),(x,y,z+.48),.018,BRONZE)
    s.drum(x,y,[(z-.26,.13),(z-.17,.20),(z+.12,.22),(z+.23,.15)],"efb75d",12)
    for h in [-.26,.22]:
        s.drum(x,y,[(z+h-.028,.16),(z+h+.025,.165)],BRONZE)
    for i in range(8):
        a=TAU*i/8
        s.curve([(x+math.cos(a)*r,y+math.sin(a)*r,z+h) for h,r in [(-.24,.15),(-.13,.211),(.12,.225),(.23,.16)]],.009,"a7743b")
    s.rod((x,y,z-.26),(x,y,z-.48),.022,"bd533e",.014)


def tiled_roof(s, x, y, z, width, depth, rise):
    """Swept eaves, a timber underside, ceramic pans and a capped ridge."""
    def point(u,v):
        return (x+u*width*(.5-.065*(1-abs(v))), y+v*depth*.5,
                z+rise*(1-abs(v)**.72) + rise*.44*abs(u)**5*(.25+.75*abs(v)**2))
    cols = max(13, int(width*5) | 1)
    for i in range(cols):
        u, right = -1+2*i/cols,-1+2*(i+1)/cols
        for side in [-1,1]:
            steps = [side*v/6 for v in range(7)]
            a=[point(u,v) for v in steps]
            b=[point(right,v) for v in steps]
            face_color = ["346271","396b75","457482","356573"][i%4]
            for k in range(6):
                quad = [a[k],b[k],b[k+1],a[k+1]]
                s.surface(quad,[(0,1,2,3) if side>0 else (3,2,1,0)],face_color)
            s.curve([(px,py,pz+.018) for px,py,pz in a],.047,"648991",8)
    for side in [-1,1]:
        edge=[point(u/12,side) for u in range(-12,13)]
        s.curve(edge,.115,TIMBER,10)
        s.curve([(a,b,c+.043) for a,b,c in edge],.057,GOLD)
        for sign in [-1,1]:
            tip=Vector(point(sign,side))
            s.curve([tip,tip+Vector((sign*.18,side*.04,.09)),tip+Vector((sign*.30,side*.06,.32))],.065,GOLD)
    s.curve([point(i/12,0) for i in range(-12,13)],.12,"9c9980",10)
    for sign in [-1,1]:
        tip=Vector(point(sign,0))
        s.curve([tip,tip+Vector((sign*.16,0,.04)),tip+Vector((sign*.29,0,.17)),tip+Vector((sign*.32,0,.32))],.079,GOLD)


def mountain_gate(s):
    for x in [-2.3,2.3]:
        s.box(x,0,.51,.83,.81,.72,"a6a592")
        s.box(x,0,.84,.73,.72,.15,CREAM)
        s.drum(x,0,[(.89,.27),(1,.30),(1.09,.24),(3.44,.22),(3.57,.29)],"804b32",20)
        for z in [1.07,3.28]:
            s.drum(x,0,[(z,.245),(z+.06,.248)],GOLD,20,finish="metal")
        for side in [-1,1]:
            s.curve([(x,0,2.97),(x+side*.22,0,3.20),(x+side*.52,0,3.35),(x+side*.66,0,3.67)],.10,TIMBER)
        for j in range(3):
            s.box(x,0,3.52+j*.15,.75+j*.37,.77+j*.15,.15,TIMBER)
    s.box(0,0,3.54,6.5,.56,.29,TIMBER)
    s.box(0,0,3.78,6.95,.69,.22,"556b61")
    for x in [-3,-2.65,-1.65,-1.2,-.78,0,.78,1.2,1.65,2.65,3]:
        s.box(x,0,3.85,.16,1.42,.17,BRONZE)
    for y in [-.37,.37]:
        s.box(0,y,3.45,2.05,.12,.66,GOLD)
        s.box(0,y*1.12,3.45,1.96,.07,.57,"285754")
    for x in [-3.05,3.05]:
        lantern(s,x,-.15,3.11)
    tiled_roof(s,0,0,3.95,7.92,2.45,1.04)


def star(s, x,y,z,r,color,glow=False):
    rim=[]
    for i in range(16):
        angle=math.pi/2+i*TAU/16
        size=r if i%4==0 else (.78*r if i%2==0 else .43*r)
        rim.append((x+size*math.cos(angle),y,z+size*math.sin(angle)))
    verts=rim+[(x,y-r*.36,z),(x,y+r*.36,z)]
    faces=[(16,i,(i+1)%16) for i in range(16)]+[(17,(i+1)%16,i) for i in range(16)]
    s.surface(verts,faces,color,"light" if glow else "paint")


def armillary(s, center, radius):
    x,y,z=center
    for tilt in [0,1.10,-1.10]:
        path=[]
        for i in range(49):
            a=TAU*i/48
            path.append((x+radius*math.cos(a)*math.cos(tilt),y+radius*math.cos(a)*math.sin(tilt),z+radius*math.sin(a)))
        s.curve(path,.045*radius,GOLD,8,"metal")
    for sign in [-1,1]:
        s.bulb(x+sign*radius,y,z,.11*radius,.11*radius,.11*radius,BRONZE)


def bastion(s):
    for z,r,c in [(0,3.1,"665966"),(.32,3.22,"b49778"),(.56,2.95,"736c72")]:
        s.drum(0,0,[(z,r),(z+.38,r*.98)],c,8,phase=math.pi/8,smooth=False)
    s.drum(0,0,[(.85,2.88),(3.95,2.42),(4.1,2.62)],"ba9b80",8,phase=math.pi/8,smooth=False)
    for i in range(8):
        a=i*TAU/8
        x,y=math.cos(a),math.sin(a)
        s.rod((2.56*x,2.56*y,1),(2.34*x,2.34*y,3.85),.19,CREAM,.15)
    for z,r,h,c in [(4,2.72,.21,CREAM),(4.21,2.75,.20,GOLD),(4.4,2.42,.24,TILE)]:
        s.drum(0,0,[(z,r),(z+h,r)],c,8,phase=math.pi/8,smooth=False)
    for i in range(8):
        a=i*TAU/8
        s.box(2.16*math.cos(a),2.16*math.sin(a),4.84,.53,.53,.48,CREAM)
    s.drum(0,0,[(4.55,1.15),(4.87,.95),(4.99,1.04)],BRONZE,12)
    s.drum(0,0,[(5,.80),(5.3,.59),(5.64,.52)],JADE,16,finish="metal")
    armillary(s,(0,0,7.50),1.98)
    star(s,0,0,7.50,1.72,"50e5d2",True)
    for i in range(4):
        a=(i+.5)*TAU/4
        x,y=math.cos(a),math.sin(a)
        s.curve([(x*.76,y*.76,5.0),(x*1.38,y*1.38,5.38),(x*1.61,y*1.61,6.6)],.105,BRONZE)


def watchtower(s):
    s.box(0,0,.22,2.4,2.4,.5,"ac9a7f")
    s.box(0,0,1.63,2.05,2.05,2.45,"d6bd96")
    for x in [-.85,.85]:
        for y in [-.85,.85]:
            s.box(x,y,3.55,.21,.21,1.55,BRONZE)
    s.box(0,0,2.88,2.44,2.44,.27,TILE)
    lantern(s,0,0,3.55)
    tiled_roof(s,0,0,4.09,3.49,3.03,.89)


def cliff(s,x,y,z,rx,ry,height,seed,colors):
    rng=random.Random(seed)
    n=15
    angles=[TAU*(i+rng.uniform(-.19,.19))/n for i in range(n)]
    radii=[rng.uniform(.82,1.12) for _ in angles]
    rings=[]
    for k,(h,scale,drift) in enumerate([(0,.61,-.11),(.19,.91,-.04),(.64,1,0),(.88,.98,.02),(1,.91,.03)]):
        rings.append([(x+rx*(math.cos(a)*r*scale+drift),y+ry*math.sin(a)*r*scale,
                       z+height*(h+(rng.uniform(-.05,.05) if k not in [0,4] else 0)))
                      for a,r in zip(angles,radii)])
    for k in range(4):
        for i in range(n):
            j=(i+1)%n
            s.surface([rings[k][i],rings[k][j],rings[k+1][j],rings[k+1][i]],[(0,1,2),(0,2,3)],rng.choice(colors[:-1]))
    s.surface(rings[-1],[tuple(range(n))],colors[-1])
    s.surface(rings[0],[tuple(reversed(range(n)))],colors[0])


def coastal_headland(s):
    coast(s, True)


def coast(s, beacon):
    rocky=["736e80","918896","b49b9a","c5ada1","718964"]
    cliff(s,0,0,-4.0,13,8,10.0,161,rocky)
    cliff(s,6,-4,-3.8,6,5,7.0,283,rocky)
    cliff(s,-9,1,-3.8,6,5,8.0,321,rocky)
    if beacon:
        x,y=-2,1
        for base,top,r,rt,c in [(6,6.45,2.19,2.16,"b69e87"),(6.45,6.75,1.74,1.75,CREAM),
                                  (6.75,9.9,1.48,1.25,"eee1cb"),(9.9,10.85,1.25,1.17,"d37f69"),
                                  (10.85,14.15,1.17,.99,"eee1cb"),(14.15,14.45,1.38,1.43,INK)]:
            s.drum(x,y,[(base,r),(top,rt)],c,28)
        for i in range(16):
            a=TAU*i/16
            px,py=x+1.32*math.cos(a),y+1.32*math.sin(a)
            s.rod((px,py,14.4),(px,py,15.05),.036,CREAM)
        s.drum(x,y,[(15.0,1.36),(15.08,1.36)],CREAM,28)
        s.drum(x,y,[(14.46,.89),(15.6,.89)],"b6e2d1",12,finish="light")
        for i in range(8):
            a=i*TAU/8
            px,py=x+.90*math.cos(a),y+.90*math.sin(a)
            s.rod((px,py,14.48),(px,py,15.68),.05,INK)
        s.drum(x,y,[(15.63,1.22),(15.8,1.30),(16.49,.22),(16.57,.09)],TILE,24)
        s.rod((x,y,16.5),(x,y,17.2),.06,GOLD,.014)
    for hx,hy in [(2.8,1.2),(5.2,1.8),(-6.5,-.5)]:
        s.box(hx,hy,6.78,2.55,2.29,1.62,CREAM)
        s.surface([(hx+a,hy+b,7.52+c) for a,b,c in [(-1.48,-1.32,0),(1.48,-1.32,0),
            (1.48,1.32,0),(-1.48,1.32,0),(-1.48,0,.76),(1.48,0,.76)]],
            [(0,1,5,4),(4,5,2,3),(3,0,4),(1,2,5)],"ac6f66")
        for offset in [-.66,.66]:
            s.box(hx+offset,hy-1.15,6.94,.43,.04,.65,TILE)
    for i in range(11):
        a=i*2.41
        px,py=math.cos(a)*8,math.sin(a)*4.2
        s.drum(px,py,[(6,.56),(6.45,.66),(7.6+(i%3)*.46,.07)],"496d63",9)


def floating_ledge(s):
    hues=["776681","9a8097","b99caa","bfa0a3","98a675"]
    cliff(s,0,0,-5,3.9,2.9,4.9,59,hues)
    for x,y,z,r,h,seed in [(-1.4,.1,-7.6,1.6,4.1,37),(1.5,.46,-6.1,1.21,3.2,68),
                            (2.9,.63,-5.5,.51,1.12,22),(-3.22,-.88,-6.4,.39,.91,18)]:
        cliff(s,x,y,z,r,r*.81,h,seed,hues)
    for i in range(9):
        a=i*2.4
        x,y=3.24*math.cos(a),2.44*math.sin(a)
        pts=[(x,y,-.04),(x*1.03,y*1.03,-.39),(x*.99,y*1.09,-.77),(x*.93,y*1.11,-1.33-i%3*.39)]
        s.curve(pts,.037,"698354")
        for j in range(3):
            px,py,pz=pts[j+1]
            s.bulb(px+.04,py,pz,.16,.10,.12,LEAF[(i+j)%4],7)


def sky_ruin(s):
    floating_ledge(s)
    s.box(0,0,.09,5.2,2.1,.30,"bea6ac")
    arcade(s)


def ruined_columns(s):
    floating_ledge(s)
    for x,y,h in [(-1.4,-.31,2.67),(1.31,.26,1.46),(.55,1.46,2.25)]:
        s.box(x,y,.02,.97,1.02,.24,"d9baa8")
        s.drum(x,y,[(.13,.44),(.25,.49),(.35,.36),(h-.20,.29),(h,.24)],"d1b4a2",16)
        for i in range(8):
            a=i*TAU/8
            s.rod((x+.36*math.cos(a),y+.36*math.sin(a),.37),
                  (x+.28*math.cos(a),y+.28*math.sin(a),h-.2),.027,"baa094",.022)


def arcade(s, span=1.75):
    for x in [-span,span]:
        s.box(x,0,.34,1.28,1.25,.28,CREAM)
        s.drum(x,0,[(.49,.55),(.62,.61),(.79,.44),(.95,.46),(3.46,.37),(3.54,.44)],"e2c6ae",20)
        for i in range(12):
            a=TAU*i/12
            s.rod((x+.436*math.cos(a),.436*math.sin(a),.96),
                  (x+.363*math.cos(a),.363*math.sin(a),3.44),.031,"c3a995",.026)
        for h,r in [(3.45,.47),(3.60,.55)]:
            s.drum(x,0,[(h,r),(h+.13,r*1.05)],CREAM,20)
        s.box(x,0,3.83,1.23,1.2,.26,"dbbba5")
    s.box(0,0,4.09,2*span+1.61,1.23,.34,CREAM)
    s.box(0,0,4.29,2*span+1.80,1.36,.13,"ad8a88")
    for y in [-.62,.62]:
        s.surface([(-span-.78,y,4.36),(span+.78,y,4.36),(0,y,5.38)],[(0,1,2)],"e3c8ae")
        s.curve([(-span-.85,y,4.38),(0,y,5.43),(span+.85,y,4.38)],.105,CREAM)
    for i in range(8):
        x=-span-.63+i*.18
        ends=[(x,-.68,4.38),(x+.15,-.72,4.0),(x+.04,-.69,3.72),(x+.17,-.54,3.19-(i%4)*.20)]
        s.curve(ends,.034,"657842")
        for j in range(3):
            px,py,pz=ends[j+1]
            s.bulb(px+.035,py,pz,.14,.09,.095,LEAF[(i+j)%4],7)



def shade_tree(s, fruitful=False):
    rng=random.Random(92)
    bark=["65563c","766341","877547"]
    trunk=[(0,0,-.40),(-.12,.09,1.1),(.18,.04,2.55),(.63,-.04,3.64)]
    for i in range(3):
        s.rod(trunk[i],trunk[i+1],.66-i*.125,bark[i],.54-i*.10,13)
    for i in range(8):
        a=i*TAU/8
        s.rod((0,0,.35),(math.cos(a)*1.2,math.sin(a)*.96,-.05),.24,bark[i%3],.05,9)
    for i in range(12):
        a=i*2.399
        extent=rng.uniform(2.15,3.65)
        start=Vector(trunk[2 if i%3==0 else 3])
        tip=Vector((.5+extent*math.cos(a),extent*.77*math.sin(a),rng.uniform(4.8,6.32)))
        elbow=start.lerp(tip,.48)+Vector((0,0,-.22))
        s.rod(start,elbow,.26,bark[i%3],.17,10)
        s.rod(elbow,tip,.17,bark[i%3],.045,9)
        # Leaf sprays share branch tips. The folded blades break up the crown silhouette.
        for j in range(11):
            az=a+rng.uniform(-1.4,1.4)
            twig=Vector((math.cos(az),math.sin(az),rng.uniform(-.4,.48)))
            base=tip+Vector((rng.uniform(-.48,.48),rng.uniform(-.36,.36),rng.uniform(-.28,.27)))
            end=base+twig*rng.uniform(.72,1.19)
            s.rod(tip,base,.038,bark[i%3],.023,6)
            s.rod(base,end,.024,"8d8451",.009,6)
            if fruitful and (i+j)%3!=0:
                fruit=end-Vector((0,0,.13))
                s.bulb(*fruit,.13,.13,.14,["e8aa40","eca03a","f6bd50"][j%3],9)
            for k in range(7):
                for side in [-1,1]:
                    joint=base.lerp(end,(k+.6)/8)
                    bearing=az+side*rng.uniform(.39,1.12)
                    length=rng.uniform(.24,.42)
                    axis=Vector((math.cos(bearing),math.sin(bearing),rng.uniform(-.54,.41)))*length
                    wing=Vector((-math.sin(bearing),math.cos(bearing),rng.uniform(-.43,.50)))*length*.39
                    middle=joint+axis*.53
                    ridge=middle+Vector((0,0,length*.13))
                    hue=(i+j+k)%4
                    s.surface([joint,middle-wing,joint+axis,ridge],[(0,1,3),(1,2,3)],LEAF[hue])
                    s.surface([joint,ridge,joint+axis,middle+wing],[(0,1,3),(1,2,3)],
                              ["749342","9ab858","b0bf5f","d2c777"][hue])


def maple(s):
    shade_tree(s)
    autumn=dict(zip(LEAF+["749342","9ab858","b0bf5f","d2c777"],
                    ["8b573f","b45742","cf6747","e19755","c77c45","bb6749","e4a363","a9523e"]))
    s.colors=[autumn.get(c,c) for c in s.colors]


def seaside_lamp(s):
    s.drum(0,0,[(0,.28),(.09,.32),(.17,.24),(.37,.20),(.54,.145),(.68,.12),(3.82,.079),
                (3.92,.14),(4.03,.09)],"31635d",24)
    for z,r in [(.26,.23),(.54,.16),(3.55,.12),(3.91,.15)]:
        s.drum(0,0,[(z,r),(z+.043,r)],GOLD,20,finish="metal")
    s.curve([(0,0,3.66),(0,.14,4),(0,.46,4.22),(0,.85,4.26),(0,1.15,4.07),(0,1.22,3.89)],.066,"386d65",10)
    s.curve([(0,.12,3.81),(0,.36,3.77),(0,.51,3.85),(0,.52,3.97),(0,.44,4.01)],.036,GOLD)
    s.drum(0,1.22,[(3.68,.31),(3.72,.32),(3.83,.20),(3.91,.066)],"547f67",24)
    s.bulb(0,1.22,3.69,.22,.22,.115,"ffe6ac",16)
    for i in range(9):
        y=.17+i*.077
        z=3.92+math.sin(i*.45)*.17
        s.bulb(.03*(i%2),y,z,.069,.105,.06,LEAF[i%4],7)


def flower(s,x,y,z,r,color):
    for i in range(5):
        a=i*TAU/5
        s.bulb(x+math.cos(a)*r*.5,y+math.sin(a)*r*.50,z+.01,r*.52,r*.48,r*.29,color,6)
    s.bulb(x,y,z+.03,r*.32,r*.32,r*.32,GOLD,6)


def promenade(s):
    s.box(0,0,.08,3.45,.56,.16,CREAM)
    for x in [-1.56,1.56]:
        s.box(x,0,.52,.51,.51,.98,"dacbaa")
        s.box(x,0,1.04,.64,.61,.13,CREAM)
    for i in range(6):
        x=(i-2.5)*.42
        s.drum(x,0,[(.15,.15),(.23,.166),(.31,.10),(.47,.079),(.64,.134),(.75,.14),(.83,.11)],
               "e1d6be",12)
    s.box(0,0,.92,2.78,.35,.18,CREAM)
    s.drum(-1.56,0,[(1.12,.14),(1.18,.22),(1.45,.31),(1.49,.32)],"b9a47e",16)
    for i in range(11):
        a=i*2.399
        x=-1.56+math.cos(a)*.25
        y=math.sin(a)*.24
        z=1.49+(i%4)*.054
        s.bulb(x,y,z,.12,.12,.1,LEAF[i%4],7)
        if i%2==0:
            flower(s,x,y,z+.08,.095,"e4c4df" if i%3 else "fff0ca")


def sailboat(s):
    # The hull narrows towards both the bow and stern, unlike an extruded ellipse.
    sections=[(-2.9,.07,.34),(-2.35,.65,.43),(-.72,.94,.49),(1.07,.85,.48),(2.4,.49,.51),(3.05,.04,.63)]
    rows=[]
    for y,r,z in sections:
        rows.append([(x*r,y,h) for x,h in [(-1,z),(-.93,.12),(-.41,-.30),(.41,-.30),(.93,.12),(1,z)]])
    s.rings(rows,"506e79")
    for side in [-1,1]:
        s.curve([(side*r,y,z+.03) for y,r,z in sections],.055,CREAM)
    s.box(0,-.36,.48,1.38,2.48,.17,TIMBER)
    s.rod((0,.23,.50),(0,.23,5.55),.061,CREAM,.028)
    s.rod((0,.23,1.06),(0,-2.43,1.06),.043,TIMBER)
    for i in range(8):
        low=i/8
        high=(i+1)/8
        def reef(t,v):
            return (math.sin(v*math.pi)*.32*(1-t),.15-v*2.55*(1-t),1.13+4.12*t)
        for j in range(5):
            s.surface([reef(low,j/5),reef(low,(j+1)/5),reef(high,(j+1)/5),reef(high,j/5)],
                      [(0,1,2,3)],"da815f" if i in [2,3] else "fff0cd")
    s.surface([(0,.33,1.07),(0,2.72,.81),(.21,1.33,2.0),(0,.33,5.19)],[(0,1,2),(0,2,3),(2,1,3)],"f3d1a2")
    for y in [-2.62,2.81]:
        s.rod((0,y,.49),(0,.23,5.32),.015,"8b8170")


def market_awning(s, stripe):
    # Width is six metres; individual shop instances stretch along X only.
    rows=15
    def edge(u,t,drop=0):
        return (u, -.08-1.06*t,2.53-.12*t-.17*t*t-drop)
    for i in range(rows):
        left=-3+6*i/rows
        right=-3+6*(i+1)/rows
        color=stripe if i%2==0 else "fff1cc"
        for j in range(6):
            a,b=j/6,(j+1)/6
            s.surface([edge(left,a),edge(left,b),edge(right,b),edge(right,a)],[(0,1,2,3)],color)
        for j in range(6):
            a,b=j/6,(j+1)/6
            def hem(q,d):
                return edge(left+(right-left)*q,1,d)
            s.surface([hem(a,0),hem(b,0),hem(b,.11+.12*math.sin(math.pi*b)),hem(a,.11+.12*math.sin(math.pi*a))],
                      [(3,2,1,0)],color)
    for x in [-2.7,0,2.7]:
        s.rod((x,-.12,1.82),(x,-1.1,2.22),.023,BRONZE)
    s.rod((-3,-1.12,2.25),(3,-1.12,2.25),.029,TIMBER)


def market_display(s):
    rng=random.Random(41)
    for x,c in [(-.49,"e99c3e"),(.49,"d56640")]:
        for side in [-1,1]:
            for h in [.43,.57,.71]:
                s.box(x,side*.31,h,.90,.066,.10,"b68753")
                s.box(x+side*.42,0,h,.062,.66,.10,"a17045")
            for y in [-.24,.24]:
                s.box(x+side*.37,y,.39,.07,.07,.69,BRONZE)
        for i in range(4):
            for j in range(3):
                z=.74+rng.uniform(-.035,.055)
                px=x+(i-1.5)*.199+rng.uniform(-.019,.019)
                py=(j-1)*.20
                s.bulb(px,py,z,.113,.109,.106,c,9)
                if (i+j)%3==0:
                    s.bulb(px+.034,py,z+.1,.063,.033,.021,LEAF[1],7)
        s.box(x,-.355,.58,.27,.024,.15,"eedab3")
    for side in [-1,1]:
        x=side*1.15
        s.drum(x,0,[(0,.16),(.08,.18),(.42,.26),(.46,.27)],"ad6d50",14)
        for j in range(11):
            a=j*2.399
            dx,dy=math.cos(a)*.23,math.sin(a)*.23
            z=.54+(j%4)*.11
            s.rod((x,0,.40),(x+dx,dy,z),.015,LEAF[0])
            s.bulb(x+dx*.81,dy*.81,z-.06,.1,.08,.06,LEAF[j%4],7)
            if j%2:
                flower(s,x+dx,dy,z,.112,"e18b94" if side<0 else "f4c97d")


def cargo_crane(s):
    ochre,lit="d99131","f3b349"
    s.box(0,0,.23,1.55,1.50,.47,"685e56")
    for side in [-1,1]:
        for depth in [-1,1]:
            s.rod((side*.43,depth*.43,.4),(side*.35,depth*.35,7.28),.13,ochre,.105)
    for i in range(9):
        h=.44+i*.73
        for side in [-1,1]:
            s.rod((side*.39,-.4,h),(side*.39,.4,h+.71),.052,lit)
            s.rod((-.4,side*.39,h),(.4,side*.39,h+.71),.052,ochre)
    s.drum(0,0,[(7.12,.84),(7.38,.88),(7.52,.66)],"695f56",24)
    s.box(0,0,7.69,2.42,2.07,.35,ochre)
    s.box(-.24,-.07,8.51,1.91,1.74,1.46,lit,.10)
    for i in range(3):
        s.box(-.81+.54*i,-.947,8.69,.44,.035,.73,"39586a")
    for sign in [-1,1]:
        s.box(-.24+sign*.956,-.10,8.69,.034,1.21,.69,"486775")
    s.box(-.24,-.07,9.27,2.13,1.92,.17,ochre)
    s.box(-1.37,.14,8.1,.72,1.46,.69,"877970")
    start,end=Vector((.44,.04,8.86)),Vector((8.32,2.19,11.68))
    width=Vector((-.25,.97,0))
    def spar(t,side,top):
        return start.lerp(end,t)+width*(.59-.37*t)*side+Vector((0,0,(1-.43*t)*top))
    for side in [-1,1]:
        for top in [0,1]:
            s.rod(spar(0,side,top),spar(1,side,top),.10,ochre,.069)
        for i in range(10):
            a,b=i/10,(i+1)/10
            s.rod(spar(a,side,i%2),spar(b,side,1-i%2),.065,lit)
            s.rod(spar(a,side,0),spar(a,side,1),.042,ochre)
            if side==1:
                s.rod(spar(a,-1,1),spar(a,1,1),.051,lit)
    for side in [-1,1]:
        anchor=(-.74,side*.68,10.23)
        s.rod((-.79,side*.68,8.65),anchor,.076,ochre)
        s.rod(anchor,spar(.79,side,1),.031,"685d56")
        p=spar(1,side,0)
        s.rod(p,(p.x,p.y,7.72),.025,"4d5154")
    s.box(end.x,end.y,7.65,.55,.59,.38,ochre)
    s.curve([(end.x,end.y,7.55),(end.x,end.y,7.22),(end.x+.13,end.y,7.07),
             (end.x+.28,end.y,7.12),(end.x+.33,end.y,7.26)],.058,"5e5852")
    for i in range(17):
        z=.54+i*.39
        s.rod((-.25,-.51,z),(.25,-.51,z),.032,lit)
    for x in [-.26,.26]:
        s.rod((x,-.51,.44),(x,-.51,7.24),.033,"967649")


def meadow_flowers(s):
    rng=random.Random(774)
    for i in range(76):
        x,y=rng.uniform(-1.16,1.16),rng.uniform(-.75,.75)
        height=rng.uniform(.13,.39)
        for j in range(3):
            a=rng.uniform(0,TAU)
            reach=rng.uniform(.06,.21)
            tip=(x+reach*math.cos(a),y+reach*math.sin(a),height*rng.uniform(.65,1.22))
            width=.021
            s.surface([(x-width,y,-.035),(x+width,y,-.035),tip],[(0,1,2)],LEAF[(j+i)%4])
        if i%3==0:
            continue
        px,py=x+rng.uniform(-.08,.08),y+rng.uniform(-.06,.06)
        s.rod((x,y,-.045),(px,py,height),.006,"73834c",.004,5)
        petals=7 if i%3==1 else 5
        tint="fff2c4" if i%4 else "edc55d"
        for j in range(petals):
            a=j*TAU/petals+i
            along=Vector((math.cos(a),math.sin(a),0))
            across=Vector((-math.sin(a),math.cos(a),0))*.015
            c=Vector((px,py,height))
            p=c+along*.036+Vector((0,0,.012))
            end=c+along*.064+Vector((0,0,.018))
            s.surface([c,p-across,end-across*.55,end+across*.55,p+across],[(0,1,2,3,4)],tint)
        s.bulb(px,py,height+.008,.017,.017,.012,"c18d35",6)


def relay_jewel(s):
    # Paired facets give the crystal a readable front and reverse as it rotates.
    rim = []
    for i in range(16):
        a = math.pi/2 + i*TAU/16
        r = .56 if i%4==0 else (.437 if i%2==0 else .241)
        rim.append(Vector((r*math.cos(a),0,r*math.sin(a))))
    for side in (-1,1):
        inner = [p*.40 + Vector((0,side*.14,0)) for p in rim]
        cap = Vector((0,side*.205,0))
        for i in range(16):
            j = (i+1)%16
            corners = [rim[i],rim[j],inner[j],inner[i]]
            tone = ["97cfce","badfd7","7eb8c0","accac7"][i%4]
            s.surface(corners,[(0,1,2,3) if side<0 else (3,2,1,0)],tone)
            s.surface([inner[i],inner[j],cap],[(0,1,2) if side<0 else (2,1,0)],"e4d89e" if i%2 else "fff0b8")


def relay_setting(s):
    s.drum(0,0,[(0,.76),(.10,.80),(.18,.66),(.29,.54)],BRONZE,16)
    for i in range(4):
        angle=(i+.5)*TAU/4
        x,y=math.cos(angle),math.sin(angle)
        s.curve([(x*.55,y*.55,.20),(x*.75,y*.75,.34),(x*.79,y*.79,.71)],.052,GOLD)
    armillary(s,(0,0,.82),.66)


def build(project):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    models = [
        ("cultivation","qinglan_gate",mountain_gate), ("cultivation","meadow_elm",shade_tree),
        ("cultivation","path_daisies",meadow_flowers),
        ("shooter","deck_lattice_crane",cargo_crane), ("harbor","promenade_lamp",seaside_lamp),
        ("harbor","flower_balustrade",promenade), ("harbor","lateen_boat",sailboat),
        ("runner","ruined_columns",ruined_columns), ("runner","hanging_arcade",sky_ruin), ("runner","processional_arch",lambda s: arcade(s, 3.86)),
        ("defense","relay_setting",relay_setting), ("defense","relay_jewel",relay_jewel), ("racing","beacon_headland",coastal_headland),
        ("racing","villages_cliff",lambda s: coast(s, False)),
        ("defense","maple",maple), ("defense","astral_bastion",bastion), ("defense","glazed_watchtower",watchtower),
        ("courier","awning_coral",lambda s: market_awning(s,"c75743")),
        ("courier","awning_mint",lambda s: market_awning(s,"529889")),
        ("courier","market_crates",market_display), ("courier","market_citrus",lambda s: shade_tree(s, True)),
    ]
    for game,name,make in models:
        s=Sculpture()
        make(s)
        s.export(project,game,name)


if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--")+1]))


