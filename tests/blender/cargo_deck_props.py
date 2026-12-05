"""Build the Northline bridge and reusable timber freight case, in Blender metres."""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture

ROOT = Path(__file__).resolve().parents[2]
CREAM, WHITE, NAVY = "dfd9bf", "f3ead1", "304f60"
TEAL, IRON, BRASS = "427b7c", "424c4e", "c1a274"
FIRE, GLASS, SKY = "c96f47", "314e61", "789b9e"


def freight_case(s):
    woods = ["b99d76", "c9af87", "b29670", "c6ab80", "bfa47d", "c8aa84"]
    s.box(0,0,.73,2.71,2.10,1.34,"655849")
    for side in (-1,1):
        # All four sides carry real, individually edged planks.
        for i in range(6):
            z = .195+i*.197
            s.box(0,side*1.061,z,2.69,.044,.187,woods[i],.013)
            s.box(side*1.366,0,z,.043,2.10,.187,woods[5-i],.013)
        for z in (.14,1.34):
            s.box(0,side*1.071,z,2.73,.060,.144,"936e4d",.018)
            s.box(side*1.373,0,z,.052,2.13,.144,"936e4d",.018)
        for x in (-1.22,1.22):
            s.box(x,side*1.085,.743,.17,.037,1.245,"9b7957",.018)
        # Small off-white handling stamp with two up arrows, readable from either aisle.
        s.box(.25,side*1.089,.87,.53,.023,.32,"e5d8b5",.02)
        for x in (.15,.34):
            face_y = side*1.104
            s.rod((x,face_y,.77),(x,face_y,.945),.013,TEAL,n=5)
            s.curve([(x-.042,face_y,.90),(x,face_y,.953),(x+.042,face_y,.90)],.014,TEAL,n=5)
    for i in range(7):
        s.box(0,-.902+i*.301,1.415,2.72,.291,.118,woods[i%6],.015)
    for x in (-.89,.89):
        s.box(x,0,1.478,.11,2.16,.033,TEAL,.009)
        for side in (-1,1):
            s.box(x,side*1.084,.76,.11,.035,1.41,TEAL,.009)
            s.box(x,side*1.097,.88,.155,.030,.205,IRON,.012)
            s.box(x,side*1.105,.898,.110,.026,.100,BRASS,.008)
        s.box(x,0,.060,.24,2.17,.113,IRON,.018)
    for side in (-1,1):
        for end in (-1,1):
            x,y = side*1.308,end*1.005
            s.box(x,y,1.477,.173,.170,.034,IRON,.010)
            s.box(side*1.389,y,1.361,.020,.167,.210,IRON,.007)
            s.box(x,end*1.093,1.361,.176,.022,.210,IRON,.007)
            s.rod((x,end*1.102,1.39),(x,end*1.111,1.39),.029,BRASS,n=8)
        # Stamped, recessed end handles.
        x=side*1.397
        s.box(x,0,.84,.023,.47,.20,IRON)
        s.rod((x,-.17,.865),(x,.17,.865),.032,BRASS,n=8)


def sill(s, profile, color):
    """A deckhouse course with clipped corners and a projecting front face."""
    corners = [(-1,0.74),(-.91,1),(.91,1),(1,.74),(1,-.79),(.91,-1),(-.91,-1),(-1,-.79)]
    s.rings([[(u*w/2,v*d/2,z) for u,v in reversed(corners)] for z,w,d in profile],color)


def rescue_launch(s, x, y, z):
    # Ring sections along the boat, with a shallow keel and raised bow.
    rings=[]
    for t,r,lift in [(-1,.05,.18),(-.83,.62,.02),(-.57,.95,0),(.31,1,0),(.68,.81,.04),(.9,.39,.15),(1,.035,.25)]:
        rings.append([(x+t*2.70,y+dy*r,z+dz+lift) for dy,dz in
                      [(0,-.47),(.44,-.25),(.68,.05),(.62,.24),(-.62,.24),(-.68,.05),(-.44,-.25)]])
    s.rings(rings,FIRE)
    s.box(x,y,z+.25,4.15,1.24,.11,"794f42",.08)
    s.box(x-.10,y,z+.48,3.55,1.09,.49,"e0a15d",.10)
    for i in range(4):
        s.box(x-1.32+i*.80,y+.548,z+.52,.58,.038,.22,GLASS)
    for nx in (-1.66,1.66):
        s.curve([(x+nx,y-.68,z-.09),(x+nx,y-.75,z-.12),(x+nx,y+.40,z-.41),
                 (x+nx,y+.64,z+.25),(x+nx,y+.64,z+1.08)],.038,CREAM)


def deckhouse(s):
    # Accommodation decks project from the hull just beyond the stern safety rail.
    sill(s,[(0,24,8.65),(.32,24.20,8.78),(3.44,23.66,8.49)],CREAM)
    sill(s,[(.22,24.15,8.80),(.41,24.15,8.80)],NAVY)
    sill(s,[(2.37,23.92,8.69),(2.54,23.92,8.69)],TEAL)
    for x in (-8.85,8.85):
        s.box(x,4.257,1.29,1.00,.13,2.15,NAVY,.08)
        s.box(x,4.35,1.30,.84,.09,1.97,WHITE,.07)
        s.rod((x,4.407,1.73),(x,4.433,1.73),.221,IRON,n=28)
        s.rod((x,4.436,1.73),(x,4.452,1.73),.155,SKY,n=24)
        s.box(x+.24,4.421,1.18,.20,.06,.047,BRASS)
    for x in (-6.9,-5.80,5.8,6.9):
        s.rod((x,4.29,1.56),(x,4.39,1.56),.26,NAVY,n=24)
        s.rod((x,4.398,1.56),(x,4.414,1.56),.19,SKY,n=24)
    s.box(0,4.35,1.46,8.02,.08,1.03,NAVY,.08)
    sill(s,[(3.39,24.06,8.62),(3.57,24.57,9.94),(3.70,24.57,9.94)],WHITE)
    sill(s,[(3.70,19.3,6.61),(5.78,19.00,6.51)],CREAM)
    for x in range(-8,9,2):
        s.box(x,3.32,4.80,1.16,.10,.78,NAVY)
        s.box(x,3.383,4.81,.95,.05,.57,SKY)
    for end in (-1,1):
        for side in (-1,1):
            for z in (4.10,4.49):
                s.rod((side*.2,end*4.70,z),(side*10.5,end*4.70,z),.031,WHITE,n=8)
                s.rod((side*10.5,end*4.70,z),(side*12.05,end*3.81,z),.031,WHITE,n=8)
            for i in range(9):
                s.rod((side*(.35+i*1.25),end*4.70,3.72),(side*(.35+i*1.25),end*4.70,4.52),.034,CREAM)
    # Sloping bridge glass, separated by mullions and shaded by an overhanging cap.
    for z,w,d,h,c in [(5.81,21.25,7.76,.28,NAVY),(6.09,20.54,7.28,.27,CREAM)]:
        sill(s,[(z,w,d),(z+h,w,d)],c)
    sill(s,[(6.35,20.5,7.28),(7.72,21.92,8.02)],WHITE)
    for sign in (-1,1):
        for i in range(10):
            x0,x1 = -9.12 + i*1.84, -9.12+i*1.84+1.68
            def pane(u, h):
                x = (x0 + (x1-x0)*u) * (1 + .056*h)
                return (x,sign*(3.720 + .322*h),6.48+1.11*h)
            # A single reflected horizon carries across the separately framed panes.
            left = .38 + .19*math.sin(.61*i)
            right = .38 + .19*math.sin(.61*(i+1))
            for low_l,low_r,high_l,high_r,tint in [
                    (0,0,left,right,"526f78"),
                    (left,right,left+.105,right+.105,"93aea9"),
                    (left+.105,right+.105,1,1,"7397a3")]:
                s.surface([pane(0,low_l),pane(1,low_r),pane(1,high_r),pane(0,high_l)],
                          [(3,2,1,0) if sign>0 else (0,1,2,3)],tint)
        for i in range(4):
            y=-2.42+i*1.31
            s.surface([(sign*10.37,y,6.49),(sign*10.37,y+1.15,6.49),
                       (sign*10.92,(y+1.15)*1.07,7.59),(sign*10.92,y*1.07,7.59)],
                      [(0,1,2,3) if sign>0 else (3,2,1,0)],GLASS)
    sill(s,[(7.68,21.99,8.17),(7.83,22.37,8.58),(7.94,22.37,8.58)],NAVY)
    sill(s,[(7.94,22.31,8.54),(8.04,22.24,8.49)],WHITE)
    for x in (-6.35,-2.5):
        s.rod((x,3.27,3.78),(x,4.58,5.49),.095,IRON)
        s.rod((x,4.58,5.49),(x,4.58,4.73),.035,CREAM)
    rescue_launch(s,-4.43,4.09,4.21)
    s.drum(4.65,-1.24,[(8.0,1.39),(8.28,1.61),(10.84,1.39)],FIRE,24,aspect=.77)
    s.drum(4.65,-1.24,[(10.80,1.40),(11.20,1.41),(11.28,1.32)],NAVY,24,aspect=.77)
    for x in (4.13,5.17):
        s.drum(x,-1.24,[(11.23,.42),(11.48,.42)],IRON,20)
    for y in (-1.16,1.03):
        s.rod((-3.62,y,8.0),(-3.62,0,11.93),.12,CREAM,.065)
    s.rod((-3.62,0,11.76),(-3.62,0,13.51),.082,CREAM,.035)
    s.rod((-6.37,0,11.92),(-.87,0,11.92),.085,NAVY)
    for x in (-6.12,-1.12):
        s.rod((x,0,11.88),(-3.62,0,10.47),.042,CREAM,n=7)
    s.box(-3.62,0,12.84,2.63,.22,.20,WHITE)
    s.bulb(.72,-.81,8.61,.54,.54,.63,WHITE)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, build in [("northline_bridge",deckhouse),("timber_freight_case",freight_case)]:
        model = Sculpture()
        build(model)
        model.export(ROOT,"shooter",name)
