"""Build the reserve's trail signs, specimen mounts and timber crossing in metres."""
import math
from pathlib import Path
import sys
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import beam, box, ellipse, finish, gold, iron, loft, mat, mesh, point, wood, wood_light

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
soil = mat("Dark pressed loam", "674b3a", .97)
rim = mat("Raised clay rim", "a18559", .93)
leaves = mat("Bramble leaves", "70844a", .90)
pith = mat("Browsed pale shoots", "dfce8d", .92)
scale = mat("Pearl blue scute", "77b6ad", .35, .20)
edge = mat("Shed membrane", "e6d8ad", .64)
garnet = mat("Ironstone quartz", "bf623d", .32, .12)
facet = mat("Sunlit jasper", "eaa45c", .37)
flag = mat("Saffron sailcloth", "e19d42", .92)
jade = mat("Enamelled stable green", "28756c", .42)

def footprint(wolf):
    if wolf:
        pads = [(0, .055, .09, .067)] + [(x, z, .035, .049) for x,z in [(-.084,-.024),(-.033,-.077),(.033,-.077),(.084,-.024)]]
    else:
        pads = [(-.042,0,.033,.094),(.042,0,.033,.094)]
    for x,z,w,d in pads:
        ellipse("Rolled mud lip",(x,.011,z),(w*1.24,.012,d*1.10),rim,14)
        ellipse("Depressed print",(x,.019,z),(w,.006,d),soil,16)
        if wolf and z<0: beam("Claw slit",(x,.019,z-d),(x*.95,.018,z-d-.027),.010,soil)
    finish("field_paw" if wolf else "field_hoof")

def bramble_leaf(x, y, z, angle, length, width, surface):
    along=(math.cos(angle),math.sin(angle))
    across=(-along[1],along[0])
    points=[]
    for t, side, rise in [(0,0,0),(.34,-.76,.04),(.62,-1,.055),(1,0,.10),(.62,1,.055),(.34,.76,.04),(.53,0,.092)]:
        distance = length*t
        points.append(point(x+along[0]*distance+across[0]*width*side,y+rise,z+along[1]*distance+across[1]*width*side))
    mesh("Folded serrated leaf",points,[(i,(i+1)%6,6) for i in range(6)],surface)

def browse():
    young=mat("Young bramble shoots","a9be60",.78)
    green=mat("Bramble midsummer leaf","54783e",.86)
    for surface in (leaves,young,green): surface.use_backface_culling=False
    for i in range(9):
        angle=i*2.4
        x,z=math.cos(angle)*.46,math.sin(angle)*.42
        h=.46+(.10*(i%3))
        beam("Chewed stem",(x*.27,.015,z*.27),(x,h,z),.040,wood)
        ellipse("Fresh bite",(x,h,z),(.032,.016,.029),pith,10)
        for j in range(6 if i%3==0 else 9):
            t=.29+(j//2)*.12
            direction=angle+(-1 if j%2==0 else 1)*(.9+.18*(i%3))
            px,pz=x*(.27+.73*t),z*(.27+.73*t)
            length=.18+.045*((i+j)%3)
            bramble_leaf(px,h*t,pz,direction,length,.069,(green,leaves,young)[(i+j)%3])
        if i%3:
            bramble_leaf(x,h-.08,z,angle+.42,.15,.055,young)
    finish("field_browsed_bush")

def serpent():
    ellipse("Polished river slab",(0,.048,0),(.33,.055,.24),wood,18)
    for i in range(19):
        t=i/18
        x=.34*math.sin(t*math.pi*1.7)
        y=.12+t*.36
        z=-.19+t*.38
        r=.065+.065*math.sin(t*math.pi)
        ellipse("Folded translucent scale",(x,y,z),(r,.033,r*.83),edge,14)
        ellipse("Iridescent scute",(x,y+.027,z),(r*.76,.018,r*.65),scale,14)
    finish("field_serpent_shed")

def quartz():
    ellipse("Rust-coloured matrix",(0,.075,0),(.33,.105,.24),soil,16)
    for x,z,h,r in [(-.18,.04,.42,.10),(.03,0,.68,.125),(.18,.03,.49,.095),(.03,.15,.26,.07),(-.07,-.12,.36,.08)]:
        loft("Split quartz",[(x,.08,z,r*.6,r*.8),(x,.14,z,r,r),(x*1.2,h*.81,z,r*.88,r*.8),(x*1.4,h,z+.018,.008,.008)],garnet,6,False)
        beam("Ochre vein",(x-r,.2,z),(x*1.2-r*.72,h*.74,z+.018),.016,facet,5)
    finish("field_red_quartz")

def bridge():
    for i in range(67):
        x=(i-33)*.52
        box("Chamfered crossing plank",(x,-.09,0),(.505,.18,5.52),wood_light if i%4 else wood,.023)
    for side in (-1,1):
        z=side*2.59
        box("Outer stringer",(0,-.45,z),(35,.54,.28),wood,.038)
        for i in range(9):
            x=-16.8+i*4.2
            box("Mortised oak post",(x,-.47,z),(.28,3.25,.29),wood,.04)
            box("Bronze end cap",(x,1.16,z),(.33,.11,.33),gold,.018)
            if i<8:
                beam("Cross brace",(x,-1.40,z),(x+4.2,-.30,z),.19,wood_light)
                beam("Guard rail",(x,1.03,z),(x+4.2,1.03,z),.14,wood_light)
                beam("Lower rail",(x,.55,z),(x+4.2,.55,z),.085,wood_light)
    finish("field_timber_bridge")

def signs():
    loft("Weather vane mast",[(0,y,0,r,r) for y,r in [(0,.17),(.20,.16),(6,.085),(7.3,.045)]],wood_light,14)
    verts=[point(x,y,z) for x,y,z in [(0,7,0),(2.0,6.91,.18),(2.7,6.62,-.05),(2.05,6.37,.18),(0,6.45,0)]]
    flag.use_backface_culling = False
    mesh("Forked silk pennant",verts,[(0,1,4),(1,3,4),(1,2,3)],flag)
    beam("Cardinal arrow",(-1.25,6.13,0),(1.25,6.13,0),.085,gold)
    ellipse("Finial",(0,7.32,0),(.13,.14,.13),gold)
    finish("field_stable_pennant")
    for x in [-3.65,3.65]:
        box("Coachway pier",(x,1.76,0),(.39,3.5,.50),wood_light,.04)
        box("Pier shoe",(x,.26,0),(.53,.51,.60),iron,.04)
    for i in range(19):
        t0=math.pi*i/19;t1=math.pi*(i+1)/19
        beam("Laminated coach arch",(3.65*math.cos(t0),3.45+1.35*math.sin(t0),0),(3.65*math.cos(t1),3.45+1.35*math.sin(t1),0),.25,jade,10)
    for i in range(12):
        a=i*math.tau/12;b=(i+1)*math.tau/12
        beam("Wheel crest",(.49*math.cos(a),4.93+.49*math.sin(a),0),(.49*math.cos(b),4.93+.49*math.sin(b),0),.07,gold)
        if i%2==0:beam("Wheel spoke",(0,4.93,0),(.49*math.cos(a),4.93+.49*math.sin(a),0),.045,gold)
    finish("field_coach_arch")

footprint(False)
footprint(True)
browse()
serpent()
quartz()
bridge()
signs()
print("ESTATE_FIELDWORK_MODELS_OK")
