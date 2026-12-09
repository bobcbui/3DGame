"""Author the manor's stylized field equipment on the shared hand grips."""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import princess_estate as art

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
steel = art.mat("Satin steel", "839ca9", .37, .64)
enamel = art.mat("Lacquer panels", "38756e", .45, .32)
leather = art.mat("Stitched leather", "774a36", .79)


def barrel(z1, z2, y, radius, paint):
    obj = art.loft("Turned metal", [(0,0,0,radius,radius),(0,z1-z2,0,radius,radius)], paint, 16)
    obj.rotation_euler.x = -math.pi / 2
    obj.location = art.point(0,y,z1)


def firearm(name, length, kind):
    compact = kind in ("wheel","slide")
    stock = art.wood_light if kind in ("wheel","sport") else enamel
    art.box("Grip panels",(0,-.045,.012),(.052,.124,.066),leather)
    art.box("Frame",(0,.037,-.05),(.076,.075,.22 if compact else .36),art.iron)
    art.box("Lacquer shoulders",(0,.069,-.077),(.080,.034,.19 if compact else .34),stock)
    barrel(-.10,-length,.054,.024 if compact else .028,steel)
    barrel(-length+.035,-length,.054,.032,art.iron)
    if compact:
        if kind=="wheel":
            barrel(.008,-.084,.05,.053,art.gold)
            for n in range(6):
                a=n*math.tau/6
                art.box("Cylinder inset",(.048*math.cos(a),.05+.048*math.sin(a),-.038),(.010,.010,.065),art.iron,.003)
        else:
            art.box("Slide",(0,.072,-.086),(.066,.058,.236),steel)
            for i in range(5):
                art.box("Groove",(0,.078,.007-i*.013),(.069,.031,.005),art.iron,.001)
    else:
        art.box("Shoulder stock",(0,.032,.206),(.085,.107,.22),stock)
        art.box("Heel",(0,.03,.31),(.088,.116,.025),leather)
        art.box("Fore-end",(0,.037,-.286),(.073,.088,.214),stock)
        for i in range(5):
            art.box("Fore-end band",(0,.044,-.22-i*.031),(.075,.067,.009),art.iron,.003)
        if kind=="optic":
            # Open sights keep the sight line visible in the game camera.
            for side in (-1,1):
                art.box("Optic housing",(side*.034,.135,-.10),(.012,.075,.113),art.iron)
            art.box("Optic bridge",(0,.174,-.1),(.076,.009,.112),art.iron)
        if kind=="sport":
            art.loft("Curved box",[(0,.01,-.135,.04,.046),(0,-.061,-.147,.038,.043),(0,-.115,-.176,.036,.042)],art.iron,8,False)
    for x in (-.021,.021):
        art.box("Rear sight",(x,.112,.004),(.009,.026,.016),art.iron,.002)
    art.box("Sight bead",(0,.114,-length+.04),(.007,.012,.011),art.gold,.002)
    art.finish(name)


def blade(name, profile, guard):
    art.loft("Wrapped hilt",[(0,-.106,0,.022,.018),(0,.071,0,.025,.018)],leather)
    for j in range(5):
        y = -.091+j*.031
        art.loft("Grip binding",[(0,y,0,.024,.02),(0,y+.007,0,.024,.02)],art.gold)
    art.ellipse("Pommel",(0,-.112,0),(.028,.021,.023),art.gold)
    art.box("Quillon",(0,.084,0),(guard,.026,.043),art.gold)
    art.loft("Faceted bevel",profile,steel,4,False)
    art.finish(name)


firearm("estate_ak",.61,"sport")
firearm("estate_m421",.54,"field")
firearm("estate_sniper",.83,"optic")
firearm("estate_revolver",.252,"wheel")
firearm("estate_auto_pistol",.207,"slide")
blade("estate_knife",[(0,.092,0,.028,.007),(.004,.24,0,.025,.005),(.018,.36,0,.001,.001)],.097)
blade("estate_machete",[(0,.09,0,.029,.010),(.014,.32,0,.043,.010),(.045,.59,0,.061,.008),(.082,.68,0,.004,.002)],.12)
blade("estate_greatsword",[(0,.09,0,.070,.019),(0,.22,0,.082,.019),(0,1.05,0,.054,.010),(0,1.34,0,.002,.002)],.30)
print("ESTATE_ARMORY_ART_OK")
