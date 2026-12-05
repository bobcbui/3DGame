"""The three teaching relics of Yunling. Blender Z is up, +Y faces forward."""
from pathlib import Path
import math
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, TAU

ROOT = Path(__file__).resolve().parents[2]
GOLD, PALE, WOOD, JADE = "d7a34f", "ffe4a0", "604333", "469e93"


def leaf(s, base, tip, span, color, vein=GOLD):
    a, b = Vector(base), Vector(tip)
    delta = b - a
    side = delta.cross(Vector((0, 1, 0))).normalized() * span
    if side.length_squared < 1e-8:
        side = Vector((span, 0, 0))
    mid = a + delta * .50
    ridge = mid + Vector((0, -.009, .002))
    s.surface([a, mid + side, b, mid - side, ridge],
              [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],color)
    s.curve([a, ridge, b], .0018, vein, 5)


def wrapped_grip(s, bottom, top, radius, leather):
    s.drum(0,0,[(bottom,radius*.86),(bottom+.018,radius),(top-.018,radius),(top,radius*.86)],leather,16)
    path = []
    for i in range(73):
        t = i / 72
        path.append((radius*math.cos(5*TAU*t),radius*math.sin(5*TAU*t),bottom+.012+(top-bottom-.024)*t))
    s.curve(path,.0025,"bf9968",6)
    for h in [bottom,top]:
        s.drum(0,0,[(h-.006,radius+.002),(h+.006,radius+.003)],GOLD,16,finish="metal")


def ginkgo_sword():
    s = Sculpture()
    wrapped_grip(s,-.094,.131,.021,"524642")
    sections = [(.128,.022),(.212,.052),(.274,.046),(.54,.042),(.74,.037),(.91,.027),(1.025,.001)]
    # Four separately painted planes form a raised jade spine and pale cutting edges.
    for (h,w),(j,v) in zip(sections,sections[1:]):
        for face in [-1,1]:
            for hand in [-1,1]:
                plane = (0,1,2,3) if hand * face < 0 else (3,2,1,0)
                s.surface([(0,face*.014,h),(hand*w*.70,face*.008,h),(hand*v*.70,face*.008,j),(0,face*.014,j)],
                          [plane],"8ed2c0" if hand < 0 else "539e9f","metal")
                s.surface([(hand*w*.70,face*.008,h),(hand*w,0,h),(hand*v,0,j),(hand*v*.70,face*.008,j)],
                          [plane],"e4ebce","metal")
    for sign in [-1,1]:
        # The two notched fans read as ginkgo leaves even in silhouette.
        base = Vector((sign*.011,0,.162))
        pts = []
        for k in range(19):
            f = k/18
            t = -.40 + f*1.31
            r = .145*(1-.22*math.exp(-((f-.54)/.068)**2))
            pts.append(base+Vector((sign*r*math.cos(t), .006*math.sin(math.pi*f), r*math.sin(t))))
        for k in range(18):
            front = [base+Vector((0,-.008,0)),pts[k],pts[k+1]]
            rear = base+Vector((0,.008,0))
            faces = [(0,1,2),(3,2,1)] if sign > 0 else [(0,2,1),(3,1,2)]
            s.surface(front + [rear],faces,["d8a947","ecc65e","f4d992"][k%3],"metal")
        s.curve(pts,.0037,PALE,6)
        for k in range(1,18,3):
            s.curve([base,base.lerp(pts[k],.5)+Vector((0,-.006,0)),pts[k]],.0024,"bf8e3f",6)
        for face in [-1,1]:
            s.curve([(0,face*.016,.24),(sign*.020,face*.011,.32),(sign*.014,face*.012,.40),(0,face*.016,.48)],.0025,PALE,6)
    s.bulb(0,-.011,.176,.037,.022,.047,"458d77",14)
    s.bulb(0,0,-.108,.028,.023,.029,GOLD,12,"metal")
    for k in range(6):
        s.curve([(0,0,-.129),(.025,.006,-.148),(.040+.004*k,.010,-.162),(.055+.004*k,.014,-.237+.006*k)],.0038,"449e93",5)
    s.export(ROOT,"cultivation","relic_ginkgo_sword")


def firefly_staff():
    s = Sculpture()
    s.curve([(0,0,-.28),(.001,0,.16),(0,0,.40),(-.018,.007,.63),(.016,0,.83),(.030,0,.90)],.027,WOOD,13)
    wrapped_grip(s,.194,.375,.030,"56635a")
    for side in [-1,1]:
        path = [(side*.016,0,.67),(side*.056,0,.77),(side*.126,.005,.85),(side*.135,0,.97),
                (side*.094,0,1.085),(side*.043,0,1.143),(0,0,1.135)]
        s.curve(path,.015,"89643b",9)
        s.curve([(x,y-.013,z+.004) for x,y,z in path],.0039,GOLD,6)
        for k in range(3):
            z = .73+k*.13
            x = side*(.044 if k==0 else .115)
            leaf(s,(x,0,z),(x+side*(.066 if k!=1 else .083),.008,z+.056+.011*k),.018,["7ba772","68a67a","9bb981"][k])
    # A little hexagonal travelling lantern hangs freely inside two curving branches.
    s.rod((0,0,1.134),(0,0,1.059),.005,GOLD,n=8)
    s.drum(0,0,[(.858,.042),(.884,.077),(.984,.081),(1.027,.053)],"ffd37c",8,finish="paper_glow")
    for h, r in [(.863,.055),(.887,.083),(1.008,.086),(1.035,.055)]:
        s.drum(0,0,[(h-.004,r*.94),(h+.004,r)],GOLD,8,finish="metal")
    for i in range(8):
        t=TAU*i/8
        s.curve([(r*math.cos(t),r*math.sin(t),z) for z,r in [(.865,.049),(.887,.080),(.983,.083),(1.014,.076)]],.0048,"91643c",6)
    s.drum(0,0,[(1.008,.089),(1.018,.100),(1.038,.063),(1.054,.031)],"4b8279",8)
    s.bulb(0,0,.836,.018,.018,.024,JADE)
    s.export(ROOT,"cultivation","relic_firefly_staff")


def ember_finch():
    s = Sculpture()
    wrapped_grip(s,-.070,.098,.032,"623f3e")
    # A porcelain messenger bird carries a luminous seed in an open gold halo.
    s.bulb(0,.048,.143,.064,.119,.071,"40877e",20)
    s.bulb(0,.113,.168,.047,.064,.055,"89b6a0",16)
    for side in [-1,1]:
        s.bulb(side*.042,.135,.181,.009,.011,.009,"392f38")
        s.bulb(side*.049,.136,.184,.003,.004,.003,PALE)
        for k in range(4):
            root=Vector((side*.043,.076-k*.012,.152-k*.008))
            tip=Vector((side*(.102-k*.009),-.041-k*.023,.241-k*.032))
            leaf(s,root,tip,.018,["d8ad62","73ada3","eac17a","527f86"][k])
        s.curve([(side*.013,.136,.153),(side*.036,.197,.146),(side*.034,.237,.150),(side*.015,.271,.160)],.008,GOLD,8)
    s.bulb(0,.211,.154,.024,.032,.024,"ffbd65",14,"paper_glow")
    for k in range(3):
        s.curve([(0,-.045,.15),((k-1)*.022,-.105,.165),((k-1)*.032,-.146,.205+.010*k)],.009,["5b9a86",GOLD,"4b8180"][k],8)
    s.bulb(0,0,-.082,.025,.025,.021,GOLD)
    s.export(ROOT,"cultivation","relic_ember_finch")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    paper = bpy.data.materials.new("Landmark_paper_glow")
    paper.use_nodes = True
    shader = paper.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.88,.52,.12,1)
    shader.inputs["Emission Color"].default_value = (1,.51,.085,1)
    shader.inputs["Emission Strength"].default_value = .72
    ginkgo_sword()
    firefly_staff()
    ember_finch()

