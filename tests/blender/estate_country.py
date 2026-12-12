"""Original rural buildings, orchard and crop assets for the western atlas."""

import bpy
import math
import random
import sys
from pathlib import Path

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import beam, box, ellipse, finish, loft, mat, mesh, point
from estate_riverside import OAK, OAK_CUT, IRON, GLASS, GRANITE, BRASS, ashlar, barrel
from estate_woodland import OAK_BARK, GREEN, bark_tube, foliage

RNG = random.Random(449122)
CLAY = [mat("Baked country tile " + str(i), c, .83) for i,c in enumerate(
    ("9e5944", "ad674b", "c57d57", "b87054", "a66351", "cc8765"))]
PLASTER = mat("Rural oat lime plaster", "dbc5a2", .875)
LAMP = mat("Honey lantern glass", "f1bf72", .36, .16, .22)
PANE = mat("Lake glass", "9fa5a1", .37, .19, .07)
TALLOW = mat("Sealed pine honey crate", "bf8b56", .86)
STRAW = mat("Oat-gold awns", "d6af52", .92)
STALK = mat("Harvest stalk", "a0a75a", .94)
SEED = mat("Wheat amber grain", "eac77d", .87)
PUMPKIN = [mat("Pumpkin rib " + str(i), c, .78) for i,c in enumerate(("da8843","e99842","bd6634","e2ad5b"))]
VINE_LEAF = [mat("Copper leaf vine " + str(i), c, .84) for i,c in enumerate(("4e7447","658347","839d54","95ad66"))]
GRAPE = [mat("Purple bunch bloom " + str(i), c, .69) for i,c in enumerate(("584967","705d84","7e668d"))]
BLOSSOM = [mat("Pear petal " + str(i), c, .75, 0, .021) for i,c in enumerate(("f8f2df","eee0cb","fff9ef","e6c9bd"))]


def clay_roof(cx,cz,length,half,eaves,rise):
    craft.roof(cx,eaves,cz,length,half,rise,craft.TERRA)


def window(x,y,z,wide=1.05,shutter=True):
    box("Deep-oak window case",(x,y,z),(wide,1.14,.22),OAK,.043)
    box("Window inset",(x,y,z+.124),(wide-.15,.93,.044),PANE,.014)
    for j in (-.28,0,.28): box("Window glazing bar",(x+j*wide,y,z+.161),(.045,.93,.053),OAK_CUT[2],.009)
    box("Cross glazing bar",(x,y,z+.162),(wide-.135,.058,.055),OAK_CUT[0],.009)
    box("Window stone sill",(x,y-.58,z+.088),(wide+.29,.15,.409),GRANITE[1],.038)
    if shutter:
        for side in (-1,1):
            xx=x+side*(wide*.5+.23)
            box("Weathered shutter",(xx,y,z+.173),(.410,1.004,.08),OAK_CUT[side%4],.019)
            for i in range(7): box("Overlapping shutter louver",(xx,y+.123*(i-3),z+.221),(.363,.051,.071),OAK,.009)


def door(x,z,base=0.):
    box("Door pocket",(x,base+1.165,z),(1.69,2.38,.19),OAK,.047)
    for i in range(8): box("Oak tongue-and-groove entry",(x+(i-3.5)*.184,base+1.14,z+.123),(.169,2.22,.085),OAK_CUT[i%4],.013)
    for side in (-1,1): box("Carved jamb",(x+side*.85,base+1.20,z+.09),(.163,2.46,.275),OAK,.027)
    box("Projecting door lintel",(x,base+2.36,z+.13),(1.89,.249,.367),OAK,.045)
    for y in (.66,1.74): box("Hand-forged strap hinge",(x-.28,base+y,z+.195),(1.02,.081,.033),IRON,.010)
    loft("Brass latch",[(x+.49,base+1.17,z+.15,.04,.04),(x+.49,base+1.17,z+.27,.068,.071)],BRASS,12)


def hung_lantern(x,y,z):
    beam("Forged lantern hanger",(x,y+.28,z-.14),(x,y+.212,z+.21),.036,IRON,8)
    loft("Sealed warm lamp glass",[(x,y-.17,z+.18,.064,.067),(x,y-.10,z+.18,.103,.113),(x,y+.135,z+.18,.095,.103)],LAMP,7,False)
    for h in (-.172,.135): box("Brass lantern end plate",(x,y+h,z+.18),(.228,.063,.226),BRASS,.024)


def cottage(tall):
    width=8.7 if tall else 10.5
    h=width*.5
    depth=3.03 if tall else 2.78
    eaves=5.49 if tall else 3.72
    rise=2.46 if tall else 2.05
    box("Plastered timber frame",(0,eaves*.5,0),(width,eaves,2*depth),craft.LIME,.037)
    for side in (-1,1):
        ashlar((-h,side*depth),(h,side*depth),-.30,3,.28,.25,.71)
        ashlar((side*h,-depth),(side*h,depth),-.30,3,.28,.25,.79)
        z=side*(depth+.041)
        for y in (.47,2.91,eaves-.12):
            box("Belt beam",(0,y,z),(width+.24,.166,.23),craft.DARK,.019)
            box("Tie on gable",(side*h,y,0),(.229,.177,2*depth),craft.DARK)
        for x in (-h,-h*.33,h*.33,h):
            box("Bay stud",(x,eaves*.5,z),(.186,eaves,.22),craft.DARK,.022)
        for x in (-h,h):
            beam("Corner knee",(x,1.97,z),(x*.84,2.94,z),.155,craft.DARK)
            if tall:
                beam("Raking brace",(x,4.46,z),(x*.76,5.40,z),.147,craft.DARK)
        for u in (-1,1):
            beam("Gable strut",(side*(h+.052),.54,u*depth),(side*(h+.052),2.88,u*depth*.5),.184,craft.DARK)
        box("Side window frame",(side*(h+.039),1.79,0),(.165,1.43,1.66),craft.OAK)
        box("Glazed end window",(side*(h+.139),1.79,0),(.051,1.24,1.49),PANE)
        for i in (-1,0,1):
            box("End mullion",(side*(h+.17),1.79,i*.37),(.06,1.24,.049),craft.OAK,0)
        box("End transom",(side*(h+.173),1.79,0),(.06,.055,1.55),craft.OAK,0)
        window(side*h*.636,1.79,depth+.093,1.54)
        craft.planter(side*h*.636,1.20,depth+.39,1.65)
        before=set(bpy.context.scene.objects)
        window(side*h*.636,1.79,depth+.12,1.41,False)
        craft.turn_since(before)
        hung_lantern(side*1.18,2.11,depth+.19)
        if tall:
            window(side*h*.636,4.30,depth+.107,1.42)
            craft.planter(side*h*.636,3.73,depth+.41,1.55)
    door(0,depth+.084,.23)
    for i in range(2):
        box("Stepped threshold",(0,.08+.115*i,depth+.95-.434*i),(2.16-.11*i,.17,.49),GRANITE[2+i],.046)
    craft.roof(0,eaves,0,width+1.30,depth+.70,rise,craft.TERRA,infill=craft.LIME)
    for x in ((0,) if tall else (-h*.52,h*.52)):
        craft.dormer(x,eaves+rise*.256,(depth+.70)*.695,2.06 if tall else 1.91,1.97,craft.TERRA)
    if not tall:
        craft.roof(0,2.74,depth+.57,1.34,1.43,.76,craft.TERRA,across=True,infill=craft.DARK)
        for side in (-1,1):
            beam("Porch bracket",(side*1.05,2.25,depth+.17),(side*1.05,2.78,depth+1.09),.136,OAK)
    brick = craft.pigment("Kiln brick", "a35c42")
    for j in range(10):
        box("Hearth course",(h*.55,eaves+rise-1.23+.237*j,-1.05),
            (.73,.238,.72),brick if j%3 else OAK_CUT[0],.012)
    box("Chimney coping",(h*.55,eaves+rise+1.06,-1.05),(.94,.20,.94),GRANITE[3],.03)
    for j in (-1,1):
        beam("Flue",(h*.55+j*.187,eaves+rise+1.12,-1.05),(h*.55+j*.187,eaves+rise+1.48,-1.05),.26,brick,10)
    if tall:
        box("Upper balcony door",(0,4.16,depth+.16),(1.51,2.12,.16),craft.OAK)
        window(0,4.37,depth+.22,1.25,False)
        box("Overhanging gallery",(0,3.10,depth+.69),(7.78,.186,1.40),OAK)
        for j in range(-11,12):
            box("Gallery baluster",(j*.34,3.65,depth+1.33),(.074,1.02,.084),craft.DARK,.008)
        for y in (3.26,4.14):
            box("Gallery rail",(0,y,depth+1.33),(7.82,.115,.127),craft.DARK)
            for side in (-1,1):
                box("Gallery return",(side*3.74,y,depth+.74),(.108,.11,1.21),craft.DARK)
        for x in (-3.72,-1.51,1.51,3.72):
            box("Gallery support",(x,1.53,depth+1.23),(.172,3.07,.192),craft.DARK,.02)
    else:
        for x in (h-.42,h-3.10):
            beam("Open farm porch post",(x,-.1,depth+1.74),(x,2.55,depth+1.74),.239,OAK)
            beam("Open porch knee",(x,1.84,depth+1.74),(x-.51,2.58,depth+1.74),.152,OAK_CUT[1])
        clay_roof(h-1.76,depth+1.08,3.92,1.28,2.56,.67)
        craft.valance(h-1.76,2.48,depth+2.24,2.40)
        for j,(x,r) in enumerate(((-4.69,.29),(-4.08,.38),(-3.55,.225))):
            for k in range(7):
                t=k*math.tau/7
                a=x+math.sin(t)*r*.52
                b=depth+.69+math.cos(t)*r*.52
                loft("Harvest",[(a,r*.12,b,.19*r,.19*r),(a,r*.69,b,r*.52,r*.52),
                     (a,r*1.41,b,r*.24,r*.24)],PUMPKIN[j],6)
            beam("Pumpkin stem",(x,r*1.14,depth+.69),(x+.04,r*1.66,depth+.74),.068,STALK,6)
        barrel(h-1.1,.0,depth+1.17,1.1)
        barrel(h-1.93,.0,depth+1.42,.88)
    finish("atlas_country_tall_cottage" if tall else "atlas_country_farmhouse")


def shed():
    for a,b in [((-3.6,-2.16),(3.6,-2.16)),((-3.59,-2.19),(-3.59,2.15))]:
        ashlar(a,b,-.18,9,.34,.292,.82)
    for x in [-3.59,-1.14,1.26,3.56]:
        box("Quarried shed foot",(x,.19,2.14),(.55,.43,.55),GRANITE[3],.05)
        beam("Hand-hewn shed columns",(x,.28,2.15),(x,2.97,2.15),.23,OAK)
        beam("Shed pegged knee",(x,2.25,2.17),(x+.39,2.92,2.17),.139,OAK_CUT[1])
    beam("Open lean-to sill beam",(-3.81,2.83,2.17),(3.80,2.83,2.17),.22,OAK)
    # Tie the two stone walls into the eaves. Keep the other two sides open.
    for side in (-1,1):
        box("Plated wall head",(side*3.59,2.75,0),(.24,.47,4.56),OAK,.028)
        beam("Carved knee",(side*3.59,2.03,2.15),(side*3.59,2.62,1.47),.121,OAK_CUT[0])
    box("Rear plate",(0,2.75,-2.17),(7.41,.47,.31),OAK,.028)
    for angle, face, panes in ((-math.pi*.5,3.81,(0.,)),(math.pi,2.38,(-1.72,1.72))):
        before = set(bpy.context.scene.objects)
        for x in panes:
            window(x,1.45,face,1.32)
            craft.planter(x,.77,face+.31,1.55)
            craft.awning(x,2.57,face+.08,2.36)
        craft.turn_since(before,angle)
    craft.roof(0,2.97,0,8.04,2.65,1.67,craft.TERRA,infill=craft.LIME)
    craft.dormer(0,3.38,1.90,2.12,1.60,craft.TERRA)
    craft.valance(-.02,2.81,2.32,2.06)
    craft.finial(-3.20,4.72,0,.66)
    for j in range(3): barrel(-2.92+j*.93,.0,-.67,.91+RNG.random()*.18)
    box("Chunky limewood table top",(1.91,.84,-.57),(2.42,.111,.81),OAK_CUT[1],.04)
    for x in [.98,2.86]:
        for z in [-.84,-.27]: beam("Farm table pegged foot",(x,.0,z),(x,.85,z),.123,OAK)
    hung_lantern(1.26,2.34,2.23)
    finish("atlas_country_open_shed")


def wheat():
    for stalk in range(7):
        angle=stalk*2.399963
        x=math.cos(angle)*RNG.uniform(.06,.19)
        z=math.sin(angle)*RNG.uniform(.06,.19)
        h=RNG.uniform(.67,1.08)
        top=(x+math.cos(angle)*.105,h,z+math.sin(angle)*.105)
        beam("Bent wheat stem",(x,-.01,z),top,.019,STALK,5)
        loft("Beaded wheat ear",[(top[0],h*y,top[2],radius,radius*.84) for y,radius in
                                 [(.60,.026),(.68,.047),(.81,.043),(.94,.024),(1.0,.013)]],SEED,6,False)
        for i in range(4):
            for flip in [-1,1]:
                t=angle+i*1.1
                dx,dz=math.cos(t)*flip,math.sin(t)*flip
                y=h*.63+i*h*.084
                verts=[point(top[0]+r*dx,y+dy,top[2]+r*dz) for r,dy in
                       [(.021,0),(.052,.019),(.060,.072),(.024,.054)]]
                mesh("Raised overlapping grains",verts,[(0,1,2,3),(3,2,1,0)],STRAW)
        for branch in [-1.,1.]:
            tip=(x+branch*.197,h*.41,z+.078)
            mesh("Tapering cereal leaf",[point(x,h*.23,z),point(x+branch*.097,h*.43,z-.037),point(*tip),
                                         point(x+branch*.089,h*.34,z+.038)],[(0,1,2,3),(3,2,1,0)],STALK)
        beam("Yellow wheat awn",top,(top[0]+.021,h+.17,top[2]+.028),.010,STRAW,5)
    finish("atlas_country_wheat")


def cabbage():
    for j in range(10):
        t=j*2.399963
        reach=RNG.uniform(.27,.42)
        v=Vector((math.cos(t),0,math.sin(t)))
        w=Vector((-v.z,0,v.x))
        centers=[Vector((0,.045,0)),v*reach*.43+Vector((0,.127,0)),v*reach*.80+Vector((0,.17,0)),v*reach+Vector((0,.073,0))]
        verts=[]
        for center,width in zip(centers,[.054,.138,.074,0.]):
            verts.extend(point(*(center+w*l+Vector((0, -.028 if l else .018,0)))) for l in (-width,0.,width))
        mesh("Cupped blue-green cabbage leaves",verts,[(i,i+1,i+4,i+3) for i in [0,1,3,4,6,7]],VINE_LEAF[j%4],True)
    ellipse("New cabbage heart",(0,.155,0),(.146,.129,.142),VINE_LEAF[3],10)
    finish("atlas_country_cabbage")


def pumpkin():
    for k,(x,z,scale) in enumerate([(-.52,-.23,.84),(.21,.13,1.10),(.48,-.53,.62)]):
        sides=30
        body=[]
        for j in range(9):
            t=-1.46+j*2.92/8
            for i in range(sides):
                a=i*math.tau/sides
                lobes=1.+.107*math.cos(a*10+k)
                radius=math.cos(t)*.347*scale*lobes
                body.append(point(x+radius*math.cos(a),.289*scale+math.sin(t)*.278*scale,z+radius*math.sin(a)))
        faces=[]
        for row in range(8):
            for i in range(sides):
                n=(i+1)%sides
                faces.append((row*sides+i,row*sides+n,(row+1)*sides+n,(row+1)*sides+i))
        faces.append(tuple(8*sides+i for i in range(sides)))
        fruit=mesh("Ribbed winter pumpkin",body,faces,PUMPKIN[k],True)
        for m in PUMPKIN[1:]: fruit.data.materials.append(m)
        for poly in fruit.data.polygons: poly.material_index=poly.index//3%3
        loft("Dry pumpkin stem",[(x,scale*.549,z,.045,.047),(x+.02,scale*.62,z-.05,.033,.038),(x+.06,scale*.67,z-.07,.021,.025)],STALK,9,False)
    foliage([(.0,.12,.0,.95,.083,.70,17)],VINE_LEAF)
    finish("atlas_country_pumpkins")


def vineyard():
    for x in [-1.58,1.58]:
        box("Split slate vine post footing",(x,.09,0),(.37,.21,.38),GRANITE[1],.036)
        beam("Tall pegged vine standard",(x,.02,0),(x,1.73,0),.134,OAK)
    for y in (.75,1.48): beam("Mortised vineyard rail",(-1.67,y,0),(1.67,y,0),.078,OAK_CUT[0])
    tufts=[]
    for i in range(5):
        x=-1.26+i*.62
        z=RNG.uniform(-.10,.12)
        loft("Cordoned vineyard vine",[(x,.01,z,.043,.041),(x+.14,.58,z,.059,.058),(x-.003,.99,z,.055,.056),
                                     (x-.07,1.55,z+.13,.038,.032)],OAK_BARK[i],8,True)
        for dx in (-.21,.12): tufts.append((x+dx,1.43+RNG.uniform(-.03,.22),.15,.44,.32,.48,31))
        for side in (-1,1):
            z0=z+side*.21
            for k in range(10):
                t=k*2.399963
                ring=(1.-k/11.)*.111
                at=(x+ring*math.cos(t),1.305-.023*k,z0+ring*math.sin(t))
                ellipse("Dust-bloom wine grapes",at,(.045,.051,.046),GRAPE[(i+k)%3],6)
    foliage(tufts,VINE_LEAF,True)
    finish("atlas_country_vine_row")


def pear():
    bark_tube("Pear trunk",[(0,-.19,0,.30),(.02,.61,.03,.258),(-.087,1.67,.07,.213),(-.22,2.81,.116,.114),
                           (-.099,4.03,.05,.048),(.02,4.70,.10,.013)],OAK_BARK,2.35,14)
    tufts=[]
    for i in range(11):
        t=i*2.399963
        dx,dz=math.cos(t),math.sin(t)
        start=1.46+i*.226
        spread=RNG.uniform(1.09,1.98)*(1.-i*.044)
        top=(dx*spread,start+RNG.uniform(.84,1.37),dz*spread)
        bark_tube("Pear flowering spur",[(-.084,start,.024,.117),(top[0]*.46,start+.49,top[2]*.44,.063),(*top,.011)],OAK_BARK,i,8)
        for j in range(4):
            xx=top[0]+RNG.uniform(-.46,.52); yy=top[1]+RNG.uniform(-.25,.59); zz=top[2]+RNG.uniform(-.49,.49)
            tufts.append((xx,yy,zz,.68,.46,.645,4))
    foliage(tufts,GREEN,True)
    for x,y,z,rx,ry,rz,_ in tufts:
        for i in range(18):
            angle=i*2.399963
            spread=RNG.uniform(.34,1.02)
            origin=Vector((x+math.cos(angle)*rx*spread,y+RNG.uniform(-ry,ry),z+math.sin(angle)*rz*spread))
            normal=Vector((RNG.uniform(-.76,.76),.72,RNG.uniform(-.72,.72))).normalized()
            tangent=normal.cross(Vector((0,0,1))).normalized()
            bitangent=normal.cross(tangent)
            verts=[point(*origin)]
            for j in range(10):
                t=j*math.tau/10
                radius=RNG.uniform(.079,.112)*(.64 if j%2 else 1.)
                verts.append(point(*(origin+(tangent*math.cos(t)+bitangent*math.sin(t))*radius+normal*.034)))
            mesh("Five rounded pear petals",verts,[(0,j+1,(j+1)%10+1) for j in range(10)],BLOSSOM[i%4],True)
    finish("atlas_country_pear_blossom")


def hive():
    for i,(x,z,height) in enumerate([(-1.6,.03,.92),(.03,-.14,1.05),(1.66,.12,.86)]):
        for foot in (-.29,.29): box("Four isolated dry stone hive feet",(x+foot,.145,z),(.244,.293,.64),GRANITE[i],.042)
        for row in range(4):
            y=.32+(row+.5)*height*.18
            box("Tongued pine hive brood box",(x,y,z),(.719,height*.177,.571),TALLOW if row%2==0 else OAK_CUT[2],.023)
            box("Inset doweled handle",(x,y+.015,z+.298),(.182,.055,.035),OAK,.010)
        box("Raised landing board",(x,.351,z+.24),(.647,.056,.41),OAK_CUT[1],.014)
        box("Entrance reducer slot",(x,.411,z+.301),(.245,.046,.044),OAK,.010)
        box("Weather capped apiary lid",(x,.35+height*.72,z),(.816,.12,.657),GRANITE[(i+2)%4],.049)
    finish("atlas_country_hives")


def skiff():
    rows=[(-3.10,.075),(-2.76,.43),(-1.84,.93),(-.9,1.12),(.07,1.15),(1.14,1.01),(2.08,.68),(2.93,.13)]
    for side in (-1,1):
        for layer in range(5):
            h=.105+layer*.125
            vertices=[]
            for z,x in rows:
                up=.185*(abs(z)/3.1)**2.3
                for u in (0.,1.):
                    offset=side*x*(.51+.46*(layer+u)/5.)
                    vertices.append(point(offset,h+.136*u+up,z))
            quads=[(j,j+1,j+3,j+2) for j in range(0,len(vertices)-2,2)]
            mesh("Clinker-built hull strakes",vertices,quads+list(reversed([tuple(reversed(q)) for q in quads])),OAK_CUT[layer%4])
        for (a,wa),(b,wb) in zip(rows,rows[1:]):
            beam("Oak gunwale",(wa*side,.774+.185*(abs(a)/3.1)**2.3,a),(wb*side,.774+.185*(abs(b)/3.1)**2.3,b),.117,OAK)
    for z in [-1.90,-.77,1.37]: box("Cross braced skiff bench",(0,.557,z),(1.30,.144,.465),OAK_CUT[2],.034)
    for i in range(7): box("Removable floor slats",((i-3)*.145,.175,0),(.131,.094,4.25),OAK_CUT[i%4],.010)
    beam("Spare long oar",(-.39,.66,-1.71),(-.52,.61,1.98),.065,OAK_CUT[3],8)
    blade=box("Broad river oar paddle",(-.52,.61,1.76),(.246,.048,.63),OAK_CUT[1],.034)
    blade.rotation_euler.z=.055
    finish("atlas_country_river_skiff")


if __name__ == "__main__":
    import bpy
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    cottage(False)
    cottage(True)
    shed()
    wheat()
    cabbage()
    pumpkin()
    vineyard()
    pear()
    hive()
    skiff()
    print("ESTATE_COUNTRY_ASSETS_OK")
