"""Original lakeside architecture, garden furnishings and hunting trophies, in metres."""
from pathlib import Path
import sys
import math
import json
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import princess_estate as art
from princess_estate import box, beam, ellipse, loft, arched, gable, mat, finish, point, mesh
from castle_court import courtyard

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
cream = mat("Warm travertine", "eedbc2")
trim = mat("Pale limestone trim", "fff0d6")
base = mat("Honey limestone", "c3a486")
panel = mat("Shell plaster", "f1dacc")
tile = mat("Baked red clay pantiles", "ae5844", .78)
ashlar = mat("Blue castle ashlar", "a8b3bd", .90)
slate_cap = mat("Dressed blue slate", "76889e", .83)
deep_jade = mat("Deep teal wool", "2d575d", .93)
banner_gold = mat("Heraldic woven gold", "cfab64", .90)
castle_oak = mat("Dark castle oak", "6e5344", .70)
runner = mat("Deep petrol woven carpet", "345764", .94)
runner_band = mat("Golden rug thread", "bb9063", .88)
fixture_glow = mat("Library amber globes", "f8cb8e", .57, .12, .85)
cedar = mat("Varnished cedar", "ab7554", .56)
cloth = mat("Woven sage linen", "96ada0", .93)
teal = mat("Lake glass", "76adbd", .26, .16)
brass = art.gold
art.slate[:] = [tile, mat("Terracotta pantiles","c36a4f",.82),mat("Sunlit warm clay","bd6244",.81),
	mat("Weathered clay tiles","a44f43",.87)]

def post(x,z,h):
    loft("Turned veranda column",[(x,y,z,r,r) for y,r in
         [(0,.42),(.19,.42),(.23,.33),(.38,.31),(.45,.24),(h-.55,.21),(h-.4,.28),(h-.22,.36),(h,.39)]],trim,16)

def wall(name,x,z,w,d,h=4.1):
    box(name,(x,h*.5,z),(w,h,d),panel,.04)
    box("Skirting",(x,.19,z),(w+.04,.32,d+.04),base,.026)
    box("Cornice",(x,h-.13,z),(w+.11,.18,d+.11),trim,.035)

def window_bay(x,z,w,h=4.1,castle=False):
    if castle:
        box("Dressed stone window wall",(x,h*.5,z),(w,h,.34),ashlar,.036)
    else:
        wall("Window bay",x,z,w,.28,h)
    arched("Leadlight",x,.86,z+.17,min(w*.58,2.3),1.13,.12,teal)
    box("Window ledge",(x,.78,z+.27),(min(w*.66,2.55),.15,.40),trim,.035)

def floor(name,x,z,w,d):
    box(name,(x,-.13,z),(w,.26,d),art.wood_light,.04)
    for k in range(1, int(d/.55)):
        box("Plank joint",(x,.006,z-d/2+k*.55),(w-.12,.012,.018),cedar,0)

def roomwing(x):
    floor("Oak floor",x,0,7.8,11.9)
    window_bay(x,6,7.8,castle=True)
    wall("Rear wing",x,-6,7.8,.28)
    wall("Garden flank",x+math.copysign(3.88,x),0,.26,12)
    for z in (-4.1,3.1):
        wall("Inner partition",math.copysign(7.75,x),z,.26,3.8 if z<0 else 5.8)


def castle_banner(x, height, z, width, length):
    beam("Iron banner crossbar",(x-width*.66,height,z),(x+width*.66,height,z),.102,art.iron,12)
    for side in (-1,1):
        ellipse("Brass pole tip",(x+side*width*.68,height,z),(.09,.10,.08),brass,12)
    verts = []
    for row in range(12):
        amount = row/11
        for column in range(9):
            across = column/8-.5
            sweep = .15 * amount * math.cos(amount*6.5+.4)
            tail = 0.23*(1-2*abs(across))*amount**8
            verts.append(point(x+across*width+sweep,height-.12-amount*length-tail,
                z+.075*math.sin(across*15+amount*2.8)+.052*amount))
    faces=[(i,i+1,i+10,i+9) for i in range(98) if i%9<8]
    deep_jade.use_backface_culling = False
    banner_gold.use_backface_culling = False
    ob=mesh("Woven castle banner",verts,faces,deep_jade,True)
    ob.data.materials.append(banner_gold)
    for polygon in ob.data.polygons:
        row,column=divmod(polygon.index,8)
        if column in (0,7) or abs(column-3.5)+abs(row-5)*.75<1.75:
            polygon.material_index=1


def round_tower(x, z, r, height, crowned, bottom=-.47):
    loft("Tapered castle tower", [(x,bottom,z,r,r),(x,bottom+1.71,z,r,r),(x,bottom+2.22,z,r*.92,r*.92),
         (x,height-1.4,z,r*.89,r*.89),(x,height-.98,z,r*.88,r*.88),
         (x,height-.55,z,r*.99,r*.99),(x,height,z,r*.99,r*.99)],ashlar,28)
    for y, radius in ((1.32,1.01),(4.11,.94),(height-1.52,.91),(height-.46,1.014)):
        if y <= bottom:
            continue
        loft("Tower string course",[(x,y-.11,z,r*radius,r*radius),(x,y+.095,z,r*radius,r*radius)],
             slate_cap,28)
    for index in range(14):
        angle=index*math.tau/14
        dx,dz=math.cos(angle),math.sin(angle)
        anchor=(x+dx*r*.88,height-.82,z+dz*r*.88)
        beam("Stone corbel",(anchor[0],anchor[1]-.70,anchor[2]),
             (x+dx*r*1.01,height-.20,z+dz*r*1.01),.36,slate_cap)
        if not crowned:
            merlon=box("Rounded tower battlement",(x+dx*r*.91,height+.36,z+dz*r*.91),
                       (.70,.91,.70),ashlar,.066)
            merlon.rotation_euler.z=-angle
    for y in (4.95,8.45,height-3.70):
        if y > bottom+.8:
            arched("Deep tower lancet",x,y,z+r*.925,.72,1.18,.12,teal)
    if crowned:
        art.tapered_roof("Copper-red keep roof",x,height-.05,z,6.10,r*1.10,14)
    else:
        castle_banner(x,height-3.58,z+r*.93,r*.46,r*1.39)


def castle_keep(plan):
    width,back = plan["keep_width"],plan["keep_back"]
    front=-plan["depth"]/2
    span=front-back
    center_z=(front+back)*.5
    top=plan["ceiling_y"]
    upper=plan["upper_y"]
    for y in (0,upper,top):
        box("Keep structural slab",(0,y-.13,center_z),(width,.26,span),slate_cap,.037)
        if y < top:
            for z in (center_z-4.35,center_z+3.9):
                box("Woven gallery runner",(0,y+.014,z),(4.45,.02,6.08),runner,.014)
                for side in (-1,1):
                    box("Runner side stitching",(side*2.10,y+.024,z),(.039,.007,5.8),runner_band,.003)
                    box("Runner end stitching",(0,y+.025,z+side*2.88),(4.21,.007,.045),runner_band,.003)
            for side in (-1,1):
                box("Stone aisle border",(side*2.72,y+.008,center_z),(.14,.016,span-.30),slate_cap,.003)
            for side in (-1,1):
                for row in range(18):
                    z=back+.47+row*.866
                    box("Waxed reading floor board",(side*(width*.25+1.52),y+.007,z),
                        (width*.5-3.04,.015,.852),castle_oak if row%3==1 else cedar,0)
    for y, floor_y in ((upper,0),(top,upper)):
        box("Oak ceiling lining",(0,y-.286,center_z),(width-.42,.073,span-.24),castle_oak,.018)
        for z in (-7.5,-11.45,-15.42,-19.40):
            box("Main tie beam",(0,y-.39,z),(width-.48,.24,.31),art.wood,.028)
        for x in (-15.2,-8.1,0,8.1,15.2):
            box("Carved long ceiling beam",(x,y-.37,center_z),(.21,.20,span-.40),art.wood,.026)
        for z in (-10.4,-17.6):
            beam("Forged chandelier stem",(0,y-.30,z),(0,y-.92,z),.055,art.iron,10)
            loft("Brass chandelier hub",[(0,y-1.13,z,.21,.21),(0,y-.92,z,.20,.20)],brass,12)
            for i in range(6):
                angle=i*math.tau/6
                x,dz=.61*math.cos(angle),.61*math.sin(angle)
                beam("Curved lamp arm",(0,y-1.08,z),(x,y-1.15,z+dz),.048,brass,10)
                loft("Hanging amber glass",[(x,y-1.30,z+dz,.087,.087),
                    (x,y-1.09,z+dz,.12,.12),(x,y-.96,z+dz,.072,.072)],fixture_glow,8)
        for side in (-1,1):
            for z in (-12.1,-16.2):
                x=side*11.1
                box("Library reading table",(x,floor_y+.90,z),(2.65,.112,.86),cedar,.043)
                for dx in (-.98,.98):
                    for dz in (-.26,.26):
                        box("Carved table leg",(x+dx,floor_y+.425,z+dz),(.13,.85,.13),castle_oak,.018)
    opening=plan["district"]["library_door_width"]
    box("Upper keep rear curtain",(0,(upper+top)*.5,back),(width,top-upper,.43),ashlar,.058)
    for side in (-1,1):
        box("Lower rear courtyard jamb",(side*(width+opening)*.25,upper*.5,back),
            ((width-opening)*.5,upper,.43),ashlar,.058)
    box("Courtyard doorway lintel",(0,3.69,back),(opening,.86,.43),ashlar,.043)
    arched("Inner court archway",0,0,back+.19,opening,1.16,.26,trim,True)
    for side in (-1,1):
        edge=side*width*.5
        box("Keep flank",(edge,top*.5,center_z),(.43,top,span),ashlar,.052)
        shoulder=(width-plan["width"])*.5
        box("Keep recessed shoulder",(side*(width*.5-shoulder*.5),top*.5,front),
            (shoulder,top,.44),ashlar,.05)
        for z in (back,back+5.2,back+10.4,front):
            box("Stepped stone buttress",(edge+side*.21,top*.52,z),(.71,top*1.04,1.14),ashlar,.089)
            box("Buttress block cap",(edge+side*.21,top*1.04,z),(.87,.22,1.30),slate_cap,.055)
        for z in (back+1.25,back+3.80,back+6.35,back+8.9,back+11.45,back+14.0):
            box("Keep flank merlon",(edge,top+.55,z),(.78,1.10,1.10),ashlar,.05)
    for i in range(18):
        x=(i-8.5)*width/18
        box("Keep rear merlon",(x,top+.55,back),(1.02,1.10,.78),ashlar,.05)
    for y in (0,upper):
        windows=(-13.7,-7.3,7.3,13.7) if y==0 else (-13.7,-7.3,0,7.3,13.7)
        for x in windows:
            arched("Glazed reading gallery",x,y+.78,back+.225,2.02,1.24,.16,teal)
        for side in (-1,1):
            for z in (-9.8,-18.9):
                x=side*8.1
                loft("Keep interior stone column",[(x,y,z,.42,.42),(x,y+.21,z,.42,.42),
                    (x,y+.42,z,.26,.26),(x,y+3.60,z,.26,.26),(x,y+3.75,z,.40,.40),
                    (x,y+3.97,z,.42,.42)],ashlar,12)
                box("Hewn capitals",(x,y+3.92,z),(.95,.23,.95),slate_cap,.034)
            for x in (side*5.0,side*11.5,side*15.5):
                box("Carved oak bookcase",(x,y+1.29,back+.62),(2.57,2.52,.65),art.wood,.052)
                for shelf in range(4):
                    floor_y=y+.35+shelf*.53
                    box("Book ledge",(x,floor_y,back+.96),(2.49,.075,.59),cedar,.016)
                    for book in range(9):
                        book_height=.27+.054*((book*3+shelf)%4)
                        book_mat=(deep_jade,art.wine,brass,art.blue,cedar)[(book+shelf)%5]
                        box("Bound volume",(x+(book-4)*.234,floor_y+.048+book_height*.5,back+1.03),
                            (.17+.017*(book%3),book_height,.28),book_mat,.012)
    round_tower(0,back+4.85,4.42,17.15,True,top-.1)


def castle():
    plan = json.loads((art.out / "villa_layout.json").read_text(encoding="utf-8"))
    level, ceiling = plan["upper_y"], plan["ceiling_y"]
    half, front = plan["width"]/2, plan["depth"]/2
    cx, sw = plan["stair_x"], plan["stair_width"]
    foot, landing = plan["stair_front"], plan["stair_back"]
    lip, terrace = plan["balcony_width"]/2, plan["balcony_front"]
    oak = mat("Satin honey oak", "b58860", .59)
    nosing = mat("Waxed oak nosing", "d1a77b", .52)
    enamel = mat("Sage painted joinery", "567870", .57)
    ironwork = mat("Bronzed garden iron", "554b42", .43, .42)
    glazing = mat("Villa clear glazing", "adcbd0", .20, .06)
    glazing.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .20
    glazing.surface_render_method = 'BLENDED'
    floor("Atrium parquet",0,0,15.6,12)
    passage=plan["keep_passage"]
    atrium=15.6
    for side in (-1,1):
        wall("Passage flank",side*(atrium+passage)*.25,-6,(atrium-passage)*.5,.32,level-.02)
        front_wall_x = side*4.62
        window_bay(front_wall_x,6,6.45,level-.02,castle=True)
        roomwing(side*11.7)
    box("Front door head",(0,3.83,6),(2.85,.55,.30),panel,.025)
    arched("Entry keystone",0,0,6.13,2.78,2.44,.20,trim,True)
    floor("Lake porch",0,(front+terrace)*.5,lip*2,terrace-front)
    for x in (-6.8,-3.35,3.35,6.8):
        box("Barbican pilaster",(x,1.94,terrace-.17),(.54,3.88,.70),ashlar,.055)
        box("Barbican footing",(x,.24,terrace-.17),(.80,.48,.89),slate_cap,.052)
    for x in (-5.08,5.08):
        arched("Barbican side arch",x,0,terrace-.17,2.84,2.24,.21,trim,True)
    arched("Main limestone gate arch",0,0,terrace-.17,5.10,1.51,.42,slate_cap,True)
    for floor_y in (0,level):
        arched("Vault to the keep",0,floor_y,-6+.16,passage,1.10,.27,slate_cap,True)

    def deck(x1,x2,z1,z2, outside=False):
        w,d = x2-x1,z2-z1
        box("Limestone fascia" if outside else "Gallery soffit",((x1+x2)/2,level-.16,(z1+z2)/2),
            (w,.20,d),trim if outside else cream,.022)
        box("Terrace flagstones" if outside else "Parquet",((x1+x2)/2,level-.045,(z1+z2)/2),
            (w,.09,d),base if outside else oak,.012)
        pitch=.90 if outside else .48
        for i in range(1, math.ceil(d/pitch)):
            box("Floor seam",((x1+x2)/2,level+.002,z1+i*pitch),(w-.04,.004,.013),cedar,0)
        if outside:
            for i in range(1, int(w/1.25)):
                box("Flagstone joint",(x1+i*1.25,level+.003,(z1+z2)/2),(.013,.006,d-.03),cedar,0)

    l,r = cx-sw/2,cx+sw/2
    for bounds in [(-half,l,-front,front),(r,half,-front,front),(l,r,-front,landing),(l,r,foot,front)]:
        deck(*bounds)
    deck(-lip,lip,front,terrace,True)
    count=plan["treads"]
    for i in range(count):
        depth=(foot-landing)/count
        y=level*(i+1)/count
        z=foot-(i+.5)*depth
        box("Closed stair riser",(cx,y*.5,z),(sw-.12,y,depth+.005),oak,.01)
        box("Rounded tread",(cx,y-.027,z+.012),(sw,.055,depth+.048),nosing,.014)
    for x in (l,r):
        beam("Carved stair stringer",(x,.10,foot),(x,level+.10,landing),.16,cedar)
        beam("Climbing oak handrail",(x,.97,foot),(x,level+.97,landing),.115,cedar,12)
        for j in range(count+1):
            t=j/count
            z=foot+(landing-foot)*t
            y=t*level
            beam("Stair spindle",(x,y+.04,z),(x,y+.93,z),.064 if j%4 else .105,ironwork if j%4 else cedar,10)

    def balustrade(a,b, outdoor=False):
        length=math.dist(a,b)
        n=max(2,round(length/(1.82 if outdoor else 1.4)))
        def at(t,h):
            return (a[0]+(b[0]-a[0])*t,level+h,a[1]+(b[1]-a[1])*t)
        h=1.10 if outdoor else .96
        beam("Capped handrail",at(0,h),at(1,h),.145,trim if outdoor else cedar,12)
        beam("Lower rail",at(0,.18),at(1,.18),.060,ironwork)
        for i in range(n+1):
            x,y,z=at(i/n,0)
            box("Balustrade pier",(x,y+h*.47,z),(.22 if outdoor else .13,h*.95,.22 if outdoor else .13),cream if outdoor else cedar,.025)
            if outdoor:
                box("Pier cap",(x,y+h,z),(.32,.09,.32),trim,.029)
                ellipse("Pier finial",(x,y+h+.12,z),(.09,.12,.09),trim,12)
        for j in range(n*4):
            t=(j+.5)/(n*4)
            beam("Iron picket",at(t,.18),at(t,h),.036,ironwork,8)
            if outdoor and j%2==0:
                ellipse("Gilt collar",at(t,.64),(.041,.042,.041),brass,8)
    for x in (l,r):
        balustrade((x,landing),(x,foot))
    balustrade((l,foot),(r,foot))
    balustrade((-lip,terrace),(lip,terrace),True)
    for side in (-1,1):
        balustrade((side*lip,front),(side*lip,terrace),True)

    def upper_bay(x,z,w,sign):
        h=ceiling-level
        opening=min(2.15,w*.62)
        sill,head=.81,3.30
        for side in (-1,1):
            pier_x=x+side*(w+opening)*.25
            box("Dressed stone pier",(pier_x,level+h*.5,z),((w-opening)*.5,h,.33),ashlar,.036)
        box("Stone window apron",(x,level+sill*.5,z),(opening,sill,.31),ashlar,.026)
        box("Stone window head",(x,level+(h+head)*.5,z),(opening,h-head,.31),ashlar,.025)
        box("Cast sill",(x,level+sill,z+sign*.08),(opening+.22,.11,.43),trim,.022)
        box("Clear lake window",(x,level+(sill+head)*.5,z),(opening,head-sill,.035),glazing,0)
        for dx in (-.5,0,.5):
            box("French window stile",(x+opening*dx,level+(head+sill)*.5,z+sign*.04),(.073,head-sill,.13),enamel,.008)
        for y in (sill,(sill+head)*.5,head-.45,head):
            box("French sash bar",(x,level+y,z+sign*.04),(opening,.060,.14),enamel,.006)
        for side in (-1,1):
            box("Window casing",(x+side*(opening*.5+.065),level+(head+sill)*.5,z+sign*.14),(.11,head-sill+.14,.18),trim,.014)
        box("Window hood",(x,level+head+.06,z+sign*.17),(opening+.38,.17,.35),trim,.026)

    opening=plan["door_width"]
    w=(half-opening/2)/3
    for side in (-1,1):
        for j in range(3):
            upper_bay(side*(opening*.5+(j+.5)*w),front,w,1)
    for side in (-1,1):
        width=(half-passage*.5)/3
        for j in range(3):
            upper_bay(side*(passage*.5+(j+.5)*width),-front,width,-1)
    arch_top=3.62
    box("French door overlight",(0,level+(ceiling-level+arch_top)*.5,front),(opening,ceiling-level-arch_top,.28),panel,.014)
    arched("Balcony door surround",0,level,front+.12,opening,2.29,.15,trim,True)
    for side in (-1,1):
        box("Keep connecting wall",(side*half,(ceiling+level)*.5,0),(.36,ceiling-level,front*2),ashlar,.052)
        for x in (-half+.16,-7.8,7.8,half-.16):
            box("Pilaster",(x,(ceiling+level)*.5,side*(front+.12)),(.29,ceiling-level,.20),trim,.025)
        box("String course",(0,level-.10,side*(front+.07)),(half*2+.18,.23,.45),trim,.034)
        box("Dentilled cornice",(0,ceiling-.12,side*(front+.10)),(half*2+.33,.22,.46),trim,.035)
        box("Exterior oak frieze",(0,ceiling-.46,side*(front+.17)),(half*2-.20,.16,.20),art.wood,.025)
    box("Limewashed upper ceiling",(0,ceiling+.10,0),(half*2,.19,front*2),cream,.018)
    for x in (-10,-4,2,8,14):
        box("Gallery ceiling beam",(x,ceiling-.06,0),(.18,.18,front*2),cedar,.023)
    for side in (-1,1):
        box("Continuous gatehouse parapet",(side*8.45,ceiling+.61,front-.04),
            (16.45,1.22,.75),ashlar,.064)
        box("Parapet coping",(side*8.45,ceiling+1.22,front-.04),(16.65,.19,.93),slate_cap,.067)
        for k in range(8):
            box("Gatehouse battlement",(side*(.61+k*2.18),ceiling+1.66,front-.06),
                (1.0,.80,.80),ashlar,.05)
        castle_banner(side*5.1,ceiling+.62,front+.53,1.26,2.76)
        tower_x=plan["front_tower_x"]
        tower_z=plan["front_tower_z"]
        round_tower(side*tower_x,tower_z,plan["front_tower_radius"],14.2+(-side+1)*.6,False)
    gable("Rear red keep gallery",0,ceiling+.05,-2.1,13.2,7.4,3.1,False,True,ashlar)
    castle_keep(plan)
    finish("lakeside_castle")

def gallery():
    floor("Exhibition oak",0,0,13,12)
    wall("Rear wall",0,-6,13,.28)
    for s in (-1,1):
        wall("Side wall",s*6.4,0,.27,12)
        window_bay(s*4.64,6,3.53)
        post(s*2.8,6.75,3.40)
    arched("Carriage arch",0,0,6.12,5.5,1.1,.22,cream,True)
    gable("Gallery tiled roof",0,4.15,0,13.9,13.45,2.86,False,True,panel)
    finish("lakeside_gallery")

def furniture():
    for x in (-.73,.73):
        for z in (-.28,.28):
            beam("Splayed ash leg",(x*.97,.46,z*.76),(x*1.09,.025,z*1.16),.09,cedar)
    box("Upholstered seat",(0,.51,0),(1.73,.24,.72),cloth,.10)
    box("Piped back",(0,.83,-.30),(1.72,.62,.16),cloth,.12)
    for x in (-.88,.88):
        box("Armrest",(x,.67,0),(.14,.29,.69),cedar,.049)
    finish("lakeside_settee")
    for x in (-.58,.58):
        for z in (-.29,.29):
            beam("Writing table leg",(x,.02,z),(x,.81,z),.10,cedar)
    box("Writing top",(0,.84,0),(1.46,.105,.88),art.wood_light,.036)
    for i in range(3):
        box("Bound volume",(-.32,.925+i*.075,-.12),(.38,.068,.30),[cloth,art.wine,teal][i],.011)
    finish("lakeside_desk")
    loft("Display pedestal",[(0,y,0,r,r) for y,r in [(0,.48),(.08,.51),(.16,.41),(.74,.34),(.87,.47),(.95,.47)]],base,12,False)
    loft("Inlaid cap",[(0,.94,0,.48,.48),(0,.99,0,.46,.46)],brass,24)
    finish("lakeside_plinth")
    box("Mirror backing",(0,1.14,0),(1.28,2.18,.10),art.wood,.07)
    for x in (-.61,.61):
        box("Gilt mirror sides",(x,1.12,.073),(.11,2.22,.115),brass,.032)
        beam("Mirror foot",(x*.76,.01,.26),(x*.76,.22,-.08),.12,cedar)
    for y in (.08,2.19):
        box("Mirror rail",(0,y,.073),(1.31,.13,.115),brass,.033)
    ellipse("Crest shell",(0,2.29,.038),(.23,.14,.05),brass)
    finish("lakeside_mirror")
    for x in (-.21,.21):
        loft("Carved antler",[(x*.54,.01,0,.075,.08),(x,.35,0,.046,.045),(x*1.62,.62,-.07,.017,.02),
             (x*1.84,.74,-.11,.004,.005)],cream,12)
        beam("Antler tine",(x,.31,0),(x*.46,.57,.028),.032,cream,10)
    ellipse("Sculpted mahogany base",(0,.045,0),(.31,.08,.24),art.wood)
    finish("lakeside_trophy")

def sparring_post():
    rope = mat("Hemp whipping","ad8850",.92)
    hide = mat("Hand stitched russet leather","9b5841",.71)
    for d in (-1,1):
        beam("Oak trestle foot",(-.53,.08,.25*d),(.53,.08,-.25*d),.16,cedar)
    loft("Tapered training mast",[(0,y,0,r,r) for y,r in ((.05,.13),(.50,.14),(1.54,.10),(1.90,.06))],art.wood,16)
    for side in (-1,1):
        beam("Practice arm",(0,1.21,0),(side*.66,1.47,-.07),.14,cedar,14)
        ellipse("Padded arm tip",(side*.63,1.46,-.08),(.11,.13,.13),hide)
    for y,r in ((.80,.17),(.91,.23),(1.03,.26),(1.16,.29),(1.29,.29),(1.42,.24)):
        ellipse("Layered straw padding",(0,y,0),(r,.16,r*.86),rope)
    for y in (.91,1.20,1.33):
        loft("Leather belting",[(0,y,0,.254,.232),(0,y+.075,0,.254,.232)],hide,24)
    ellipse("Straw cap",(0,1.70,0),(.195,.21,.19),rope)
    finish("lakeside_sparring_post")

def fountain():
    # One hollow basin avoids coplanar filled cylinders at the water surface.
    rows = [(.04, 2.80, 2.48), (.18, 2.65, 2.36), (.42, 2.49, 2.24), (.49, 2.49, 2.24), (.55, 2.49, 2.24)]
    sides = 64
    vertices = []
    faces = []
    def index(row, edge, side):
        return row * sides * 2 + edge * sides + side % sides
    for y, outer, inner in rows:
        for radius in (outer, inner):
            for side in range(sides):
                angle = math.tau * side / sides
                vertices.append(point(radius * math.cos(angle), y, radius * math.sin(angle)))
    for row in range(len(rows) - 1):
        for side in range(sides):
            nxt = (side + 1) % sides
            faces.append((index(row, 0, side), index(row + 1, 0, side), index(row + 1, 0, nxt), index(row, 0, nxt)))
            faces.append((index(row, 1, side), index(row, 1, nxt), index(row + 1, 1, nxt), index(row + 1, 1, side)))
    for side in range(sides):
        nxt = (side + 1) % sides
        faces.append((index(0, 0, side), index(0, 0, nxt), index(0, 1, nxt), index(0, 1, side)))
        top = len(rows) - 1
        faces.append((index(top, 0, side), index(top, 1, side), index(top, 1, nxt), index(top, 0, nxt)))
    basin = mesh("Hollow carved fountain basin", vertices, faces, cream)
    for polygon in basin.data.polygons:
        polygon.use_smooth = True
    loft("Fountain spindle",[(0,y,0,r,r) for y,r in [(.52,.45),(.68,.60),(.87,.26),(1.42,.23),(1.58,.83),(1.70,.85),(1.77,.22),(2.15,.12),(2.29,.28)]],trim,32)
    ellipse("Finial",(0,2.37,0),(.15,.21,.15),brass)
    finish("lakeside_fountain")

def cherry():
    rng = art.rng
    loft("Silver cherry bark", [(0,0,0,.40,.34),(.08,1.05,-.08,.31,.28),
         (-.17,2.35,0,.23,.20),(.08,3.70,.12,.15,.14),(.25,4.55,.18,.085,.085)], art.wood, 14)
    leaf_paints = [mat("Sakura leaf shadow", "496e4b", .91),
                   mat("Sakura leaf green", "709351", .89),
                   mat("Sakura leaf tips", "a9b96d", .86),
                   mat("Sakura petal rose", "c97691", .88),
                   mat("Sakura petal blush", "e9aebc", .87),
                   mat("Sakura sunlit petal", "f6d1d3", .86),
                   mat("Sakura pollen", "eac16e", .72)]
    for material in leaf_paints:
        material.use_backface_culling = False
    foliage_verts, foliage_faces, foliage_materials = [], [], []

    def folded_leaf(x, y, z, angle, length, width, material_id):
        along = (math.cos(angle), math.sin(angle))
        across = (-along[1], along[0])
        first = len(foliage_verts)
        shape = [(0.0,0.0,0.0),(.46,-1.0,.018),(1.0,0.0,.055),
                 (.46,1.0,.018),(.48,0.0,.075)]
        for t, side, lift in shape:
            px = x + along[0]*length*t + across[0]*width*.42*side
            pz = z + along[1]*length*t + across[1]*width*.42*side
            py = y + length*rng.uniform(-.24,.46)*t + width*.48*side + lift
            foliage_verts.append(point(px, py, pz))
        center = first + 4
        for i in range(4):
            a, b = first+i, first+(i+1)%4
            foliage_faces.append((a,b,center))
            foliage_materials.append(material_id)

    def blossom(x, y, z, phase):
        for petal_index in range(5):
            angle = phase + math.tau*petal_index/5
            folded_leaf(x+math.cos(angle)*.018, y, z+math.sin(angle)*.018, angle,
                        rng.uniform(.13,.17), rng.uniform(.060,.082), rng.choice([4,5,5,5]))
        disk = point(x, y+.019, z)
        first = len(foliage_verts)
        foliage_verts.append(disk)
        for i in range(6):
            angle = math.tau*i/6
            foliage_verts.append(point(x+math.cos(angle)*.025, y+.019, z+math.sin(angle)*.025))
        for i in range(6):
            a, b = first+1+i, first+1+(i+1)%6
            foliage_faces.append((first,a,b))
            foliage_materials.append(6)

    def blossom_cluster(x, y, z, phase):
        for flower in range(4):
            angle = phase + math.tau*flower/4 + rng.uniform(-.22,.22)
            radius = rng.uniform(.015,.12)
            blossom(x+math.cos(angle)*radius, y+rng.uniform(-.035,.055),
                    z+math.sin(angle)*radius, rng.uniform(0.0,math.tau))

    phase = rng.uniform(0.0, math.tau)
    for i in range(18):
        angle = phase + i*2.399 + rng.uniform(-.15,.15)
        radius = rng.uniform(1.42,2.78)
        start_y = rng.uniform(1.95,3.55)
        start = (math.cos(angle)*.14, start_y, math.sin(angle)*.14)
        end_y = 4.62 + (3.0-radius)*.70 + math.sin(angle*2.1)*.28 + rng.uniform(-.35,.35)
        end = (math.cos(angle)*radius, end_y, math.sin(angle)*radius)
        beam("Spreading cherry bough", start, end, rng.uniform(.085,.13), art.wood, 10)
        for spray in range(3):
            split = .38 + spray*.18 + rng.uniform(-.055,.055)
            branch_start = (start[0]+(end[0]-start[0])*split,
                            start[1]+(end[1]-start[1])*split,
                            start[2]+(end[2]-start[2])*split)
            side_sign = -1.0 if spray%2 else 1.0
            branch_angle = angle + side_sign*rng.uniform(.28,.78)
            branch_length = rng.uniform(.42,.78)
            branch_end = (end[0]+math.cos(branch_angle)*branch_length,
                          end_y+rng.uniform(-.20,.34),
                          end[2]+math.sin(branch_angle)*branch_length)
            beam("Fine flowering twig", branch_start, branch_end, .027, art.wood, 7)
            for leaf_index in range(14):
                t = rng.uniform(.08,1.0)
                x = branch_start[0]+(branch_end[0]-branch_start[0])*t
                y = branch_start[1]+(branch_end[1]-branch_start[1])*t
                z = branch_start[2]+(branch_end[2]-branch_start[2])*t
                direction = branch_angle + rng.choice([-1.0,1.0])*rng.uniform(.60,1.42)
                folded_leaf(x,y,z,direction,rng.uniform(.25,.38),rng.uniform(.085,.135),
                            rng.choices([0,1,2],[2,4,2])[0])
            for leaf_index in range(7):
                direction = branch_angle + rng.uniform(-1.65,1.65)
                x = branch_end[0] + rng.uniform(-.16,.16)
                y = branch_end[1] + rng.uniform(-.10,.14)
                z = branch_end[2] + rng.uniform(-.16,.16)
                folded_leaf(x,y,z,direction,rng.uniform(.27,.39),rng.uniform(.09,.14),
                            rng.choices([0,1,2],[2,4,2])[0])
            t = rng.uniform(.76,1.0)
            x = branch_start[0]+(branch_end[0]-branch_start[0])*t
            y = branch_start[1]+(branch_end[1]-branch_start[1])*t+.045
            z = branch_start[2]+(branch_end[2]-branch_start[2])*t
            blossom(x,y,z,rng.uniform(0.0,math.tau))
        for leaf_index in range(14):
            cluster_angle = rng.uniform(0.0,math.tau)
            cluster_radius = rng.uniform(.08,.54)
            x = end[0] + math.cos(cluster_angle)*cluster_radius
            y = end_y + rng.uniform(-.42,.42)
            z = end[2] + math.sin(cluster_angle)*cluster_radius
            direction = rng.uniform(0.0,math.tau)
            folded_leaf(x,y,z,direction,rng.uniform(.27,.40),rng.uniform(.09,.15),
                        rng.choices([0,1,2],[2,4,2])[0])

    canopy_centers = [(0.0,4.92,0.0,52,.70)]
    for cluster in range(8):
        cluster_angle = phase + math.tau*cluster/8
        canopy_centers.append((math.cos(cluster_angle)*1.82,
                               4.78 + math.sin(cluster_angle*2.0)*.24,
                               math.sin(cluster_angle)*1.82,40,.62))
        inner_angle = phase + math.tau*cluster/8 + .22
        inner_radius = 1.02 + math.sin(inner_angle*3.0)*.11
        canopy_centers.append((math.cos(inner_angle)*inner_radius,
                               4.96 + math.sin(inner_angle*2.0)*.18,
                               math.sin(inner_angle)*inner_radius,40,.54))
    for center_x, center_y, center_z, leaf_count, spread in canopy_centers:
        for leaf_index in range(leaf_count):
            direction = rng.uniform(0.0,math.tau)
            offset_angle = rng.uniform(0.0,math.tau)
            offset_radius = math.sqrt(rng.random())*spread
            x = center_x + math.cos(offset_angle)*offset_radius
            y = center_y + rng.uniform(-spread*.86,spread*.86)
            z = center_z + math.sin(offset_angle)*offset_radius
            folded_leaf(x,y,z,direction,rng.uniform(.27,.41),rng.uniform(.09,.15),
                        rng.choices([0,1,2],[2,4,2])[0])

    # Place visible blossom clusters beyond the outer leaf fringe so the
    # green canopy does not cover the pink accents when viewed from below.
    for canopy_index in range(1,9):
        center_x, center_y, center_z, leaf_count, spread = canopy_centers[canopy_index]
        for cluster in range(2):
            angle = phase + canopy_index*1.73 + cluster*math.pi + rng.uniform(-.28,.28)
            radius = spread*1.10
            blossom_cluster(center_x+math.cos(angle)*radius,
                            center_y+rng.uniform(.02,.20),
                            center_z+math.sin(angle)*radius,
                            rng.uniform(0.0,math.tau))

    crown = mesh("Layered sakura foliage", foliage_verts, foliage_faces, leaf_paints[0], False)
    for material in leaf_paints[1:]:
        crown.data.materials.append(material)
    for polygon, material_id in zip(crown.data.polygons, foliage_materials):
        polygon.material_index = material_id
    finish("lakeside_cherry")

def core():
    aqua = mat("Sea glass core","55e1de",.22,.24,.32)
    for x,z,h in [(-.18,.03,.63),(.06,0,1.02),(.27,.05,.53)]:
        loft("Prismatic geode",[(x,0,z,.07,.08),(x,.16,z,.15,.14),(x,h*.68,z,.13,.1),(x+.035,h,z,.005,.005)],aqua,6,False)
    ellipse("Basalt matrix",(0,.07,.02),(.38,.13,.26),art.iron,12)
    finish("lakeside_core")

def landscaping():
    leaf_mats = [mat("Boxwood leaf shadow", "416c49", .88),
                 mat("Boxwood leaf green", "598653", .87),
                 mat("Laurel sunlit tips", "8fae69", .84)]
    leaf, sunleaf = leaf_mats[1], leaf_mats[2]
    rose = [mat("Rose ivory", "fff1df"), mat("Rose salmon", "de9c9e"), mat("Rose raspberry", "c46883")]
    for material in leaf_mats + rose:
        material.use_backface_culling = False
    petal_verts, petal_faces, petal_materials = [], [], []
    leaf_verts, leaf_faces, leaf_materials = [], [], []

    def leaf_surface(vertices, faces, material_ids, x, y, z, angle, length, width, material_id):
        """A lightly folded, double-sided pointed leaf in the garden's game axes."""
        along = (math.cos(angle), math.sin(angle))
        across = (-along[1], along[0])
        stations = [(0.0, .03), (.24, .64), (.52, 1.0), (.79, .70), (1.0, .015)]
        first = len(vertices)
        for t, half_width in stations:
            center_x = x + along[0] * length * t
            center_z = z + along[1] * length * t
            center_y = y + .075 * math.sin(t * math.pi) + .025 * t
            for side in (-1.0, 0.0, 1.0):
                vertices.append(point(center_x + across[0] * width * half_width * side,
                                      center_y - .017 * abs(side),
                                      center_z + across[1] * width * half_width * side))
        for row in range(len(stations) - 1):
            for half in range(2):
                a = first + row * 3 + half
                b = a + 1
                c = a + 4
                d = a + 3
                faces.extend([(a, b, c), (a, c, d), (c, b, a), (d, c, a)])
                material_ids.extend([material_id] * 4)

    def blossom(x, y, z, hue, rotation):
        # Five broad outer petals and a smaller inner ring give each bloom a readable silhouette.
        for ring, count, length, width, lift in [(0, 6, .145, .088, 0.0), (1, 5, .105, .065, .035)]:
            for index in range(count):
                angle = rotation + math.tau * index / count + ring * .31
                radius = .025 if ring == 0 else .008
                px = x + math.cos(angle) * radius
                pz = z + math.sin(angle) * radius
                material_id = len(leaf_mats) + (hue + index + ring) % len(rose)
                leaf_surface(petal_verts, petal_faces, petal_materials, px, y + lift, pz,
                             angle, length, width, material_id)
        ellipse("Rose pollen", (x, y + .055, z), (.035, .024, .035), brass, 10)

    rng = art.rng
    # Loose clusters leave small gaps between stems instead of reading as a clipped hedge.
    for cluster in range(26):
        radius = math.sqrt(rng.random())
        phase = rng.random() * math.tau
        x, z = math.cos(phase) * 2.27 * radius, math.sin(phase) * 1.03 * radius
        base_y = .12 + rng.uniform(-.025, .04)
        branches = 7 if cluster % 3 else 9
        for branch in range(branches):
            angle = branch * 2.399 + phase + rng.uniform(-.18, .18)
            reach = rng.uniform(.32, .68)
            height = rng.uniform(.38, .78)
            end_x, end_z = x + math.cos(angle) * reach, z + math.sin(angle) * reach
            beam("Fine rosewood stem", (x, base_y, z), (end_x, base_y + height, end_z), .023, art.wood, 6)
            for leaf_no in range(4):
                t = .27 + leaf_no * .16 + rng.uniform(-.045, .045)
                lx = x + (end_x - x) * t
                lz = z + (end_z - z) * t
                ly = base_y + height * t
                side = -1.0 if leaf_no % 2 else 1.0
                leaf_angle = angle + side * rng.uniform(.70, 1.13)
                leaf_surface(leaf_verts, leaf_faces, leaf_materials, lx, ly, lz, leaf_angle,
                             rng.uniform(.23, .35), rng.uniform(.070, .105), rng.choices([0, 1, 2], [3, 5, 2])[0])
        flower_count = 2 if cluster % 4 else 3
        for bloom in range(flower_count):
            angle = phase + math.tau * (bloom + rng.random() * .32) / flower_count
            fx = x + math.cos(angle) * rng.uniform(.10, .36)
            fz = z + math.sin(angle) * rng.uniform(.08, .28)
            fy = base_y + rng.uniform(.52, .78)
            stem_end = (fx, fy - .06, fz)
            beam("Rose stem tip", (x, base_y + .24, z), stem_end, .018, art.wood, 5)
            blossom(fx, fy, fz, rng.randrange(len(rose)), angle)

    foliage = mesh("Layered boxwood and rose leaves", leaf_verts, leaf_faces, leaf_mats[0], True)
    for material in leaf_mats[1:]:
        foliage.data.materials.append(material)
    for polygon, material_id in zip(foliage.data.polygons, leaf_materials):
        polygon.material_index = material_id
    blooms = mesh("Hand-layered rose petals", petal_verts, petal_faces, rose[0], True)
    for material in rose[1:]:
        blooms.data.materials.append(material)
    for polygon, material_id in zip(blooms.data.polygons, petal_materials):
        polygon.material_index = material_id - len(leaf_mats)
    finish("lakeside_rosebed")
    loft("Bent palm stem",[(0,0,0,.32,.32),(.12,1.8,0,.23,.23),(.62,4.1,.12,.18,.18),(.97,6.4,.18,.13,.13)],cedar,16)
    for i in range(11):
        a=i*2.4
        for j in range(12):
            u=j/12
            x,z=.97+math.cos(a)*u*3.25,.18+math.sin(a)*u*3.25
            y=6.36+math.sin(u*math.pi)*1.0-u*u*.97
            for side in (-1,1):
                length=(math.sin(math.pi*(.08+.85*u))*.65+.06)*side
                vx,vz=-math.sin(a)*length,math.cos(a)*length
                vertices=[art.point(x,y,z),art.point(x+.26*math.cos(a),y+.012,z+.26*math.sin(a)),
                    art.point(x+vx+.28*math.cos(a),y-.23-abs(length)*.35,z+vz+.28*math.sin(a))]
                art.mesh("Tapered palm leaflet",vertices,[(0,1,2),(0,2,1)],leaf if i%2 else sunleaf)
        beam("Frond rib",(.97,6.38,.18),(.97+math.cos(a)*2.8,6.05,.18+math.sin(a)*2.8),.075,sunleaf)
    finish("lakeside_palm")
    loft("Fluted lamp shaft",[(0,y,0,r,r) for y,r in [(0,.22),(.16,.24),(.27,.13),(.46,.095),(1.89,.067),(2.04,.11),(2.18,.23)]],art.iron,12)
    lantern=mat("Honey lantern glass","ffe2a0",.34,.12,.55)
    loft("Lantern globe",[(0,2.12,0,.16,.16),(0,2.53,0,.23,.23),(0,2.59,0,.18,.18)],lantern,6,False)
    for i in range(6):
        a=i*math.tau/6
        beam("Lamp mullion",(math.cos(a)*.16,2.12,math.sin(a)*.16),(math.cos(a)*.23,2.56,math.sin(a)*.23),.031,art.iron)
    loft("Lantern cornice",[(0,2.55,0,.27,.27),(0,2.63,0,.25,.25),(0,2.78,0,.07,.07)],art.iron,6,False)
    ellipse("Brass bead",(0,2.81,0),(.06,.08,.06),brass,10)
    finish("lakeside_lamp")
    sparring_post()

if "cherry" in sys.argv:
    cherry()
elif "court" in sys.argv:
    courtyard(ashlar,trim,cedar,castle_oak)
elif "castle" in sys.argv:
    castle()
    courtyard(ashlar,trim,cedar,castle_oak)
elif "gallery" in sys.argv:
    gallery()
else:
    landscaping()
    core()
    # The playable castle is generated separately by tools/estate_threejs/castle.mjs.
    courtyard(ashlar,trim,cedar,castle_oak)
    gallery()
    furniture()
    fountain()
    cherry()
print("LAKESIDE_MODELS_OK")

