"""Original lakeside town, market and passenger ferry kit."""

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import estate_craft as craft
from princess_estate import arched, beam, box, ellipse, finish, loft, mat, mesh, point


stone = [mat("Canal limestone " + color,color,.91) for color in ("898575","b5aa93","a39b87","9fa694")]
lime = [mat("Lime plaster " + color,color,.88) for color in ("cdbb98","d2b19a","adbda2")]
oak = mat("Dark adzed oak","5d4132",.88)
endgrain = mat("Weathered oak endgrain","8d6646",.86)
cedar = mat("Oiled dock cedar","987151",.83)
slate = [mat("Blue roof tile "+color,color,.74) for color in ("496379","4d687d","526d82","455e74")]
clay = [mat("Porch clay tile "+color,color,.84) for color in ("985244","a25a48","a9614b","925143")]
shade = mat("Window and doorway recess","3a3639",.94)
glass = mat("Lake glass","d9b77d",.42,.05,.11)
iron = mat("Ferryman's iron","525557",.57,.48)
brass = mat("Waxed brass","b69254",.49,.39)
rope = mat("Twisted mooring hemp","b29875",.94)
crimson = mat("Plum woven canvas","986553",.89)
jade = mat("Sage woven canvas","6b8560",.92)
ochre = mat("Oakshade golden canvas","b18549",.91)
foliage = [mat("Courtyard leaves "+color,color,.79) for color in ("467c3c","669847","8fa74e")]
blossoms = [mat("Courtyard blossom "+color,color,.81) for color in ("777fc2","bbc3e6","ddd4a5")]


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    finish(name)


def roof(x,y,z,w,d,h,tiles,gable=None,tile_courses=None):
    if tile_courses is None:
        craft.roof(x,y,z,d,w*.5,h,craft.SEA,across=True,infill=gable)
        return
    verts=[point(x+dx*w*.5,y+dy*h,z+dz*d*.5) for dx,dy,dz in
           ((-1,0,-1),(1,0,-1),(0,1,-1),(-1,0,1),(1,0,1),(0,1,1))]
    mesh("Tiled roof backing",verts,[(0,3,5,2),(2,5,4,1)],tiles[0])
    if gable is None:
        mesh("Closed roof ends",verts,[(0,2,1),(3,4,5)],tiles[0])
    else:
        for sign, face in ((-1,(0,2,1)),(1,(3,4,5))):
            mesh("Gable plaster infill",verts,[face],gable)
            at=z+sign*d*.506
            timber("Gable tie beam",(x-w*.465,y+.10,at),(x+w*.465,y+.10,at),.17,.135)
            timber("Gable king post",(x,y+.17,at),(x,y+h-.07,at),.18,.14)
            for direction in (-1,1):
                timber("Gable half brace",(x+direction*w*.38,y+.18,at),
                       (x+direction*w*.13,y+h*.64,at),.13,.112)
    tile_courses(x,y,z,w,d,h,tiles)
    beam("Lapped ridge caps",(x,y+h+.08,z-d*.51),(x,y+h+.08,z+d*.51),.105,tiles[2],9)
    for side in (-1,1):
        beam("Mortised roof fascia",(x+side*w*.49,y-.04,z-d*.52),(x+side*w*.49,y-.04,z+d*.52),.155,oak)
        for end in (-1,1):
            beam("Gable rake",(x,y+h,z+end*d*.51),(x+side*w*.49,y,z+end*d*.51),.14,oak)
        for end in range(8):
            xx=x+side*w*.46
            zz=z+(end-3.5)*d/8.0
            box("Carved rafter tail",(xx,y-.20,zz),(.62,.17,.13),oak,.028)


def timber(name,a,b,width,depth,paint=oak):
    start,end=point(*a),point(*b)
    direction=end-start
    member=box(name,(0,0,0),(width,direction.length,depth),paint,.026)
    member.rotation_mode="QUATERNION"
    member.rotation_quaternion=direction.to_track_quat("Z","Y")
    member.location=(start+end)*.5
    return member


def on_side(action,x,angle):
    original=set(bpy.context.scene.objects)
    action()
    turn=Matrix.Rotation(angle,4,"Z")
    turn.translation=point(x,0,0)
    bpy.context.view_layer.update()
    for ob in bpy.context.scene.objects:
        if ob not in original:
            ob.matrix_world=turn @ ob.matrix_world


def window(x,y,z,w=1.14,h=1.3,shutters=True,glass_paint=glass):
    box("Recessed window reveal",(x,y,z),(w+.24,h+.22,.146),shade,.043)
    box("Twelve amber leaded panes",(x,y,z+.078),(w,h,.029),glass_paint,.009)
    for i in (-1,0,1):
        box("Oak glazing mullion",(x+i*w*.326,y,z+.108),(.054,h+.06,.076),oak,.014)
    for rung in (-.214,.214):
        box("Window transom",(x,y+h*rung,z+.115),(w+.08,.051,.055),oak,.011)
    for side in (-1,1):
        box("Raised casing",(x+w*.53*side,y,z+.113),(.114,h+.195,.15),oak,.021)
    box("Weatherboard above the window",(x,y+h*.537,z+.14),(w+.42,.15,.26),endgrain,.025)
    box("Dressed projecting sill",(x,y-h*.53,z+.13),(w+.40,.12,.42),stone[2],.03)
    if shutters:
        for side in (-1,1):
            sx=x+side*(w*.71+.14)
            box("Painted shutter",(sx,y,z+.10),(w*.41,h+.10,.079),jade,.035)
            for groove in (-.12,0,.12):
                box("Shutter tongue and groove",(sx+groove,y,z+.148),(.015,h,.016),oak,.005)
            for sill in (-.37,.37):
                box("Shutter battens",(sx,y+h*sill,z+.159),(w*.40,.055,.041),cedar,.01)


def window_box(x,y,z,w,seed):
    box("Tapered oak window trough",(x,y,z),(w,.27,.37),cedar,.044)
    box("Moulded rim",(x,y+.132,z),(w+.08,.081,.42),oak,.015)
    box("Planter soil",(x,y+.175,z),(w-.05,.035,.31),shade,.005)
    local=random.Random(seed)
    verts,faces,indices=[],[],[]
    for i in range(46):
        xx=x+local.uniform(-w*.47,w*.47)
        yy=y+local.uniform(.14,.36)
        zz=z+local.uniform(-.14,.22)
        yaw=local.random()*math.tau
        spread=local.uniform(.042,.119)
        offset=len(verts)
        verts.extend(point(xx+math.cos(yaw)*dx*spread,yy+dy*spread,zz+math.sin(yaw)*dx*spread)
                     for dx,dy in ((-1,0),(0,.70),(1,.14),(0,-.36)))
        faces.append(tuple(range(offset,offset+4)))
        indices.append((i+seed)%len(foliage))
        if i%4==0:
            offset=len(verts)
            verts.extend(point(xx+math.cos(k*math.tau/6)*spread*.61,yy+.075,
                               zz+math.sin(k*math.tau/6)*spread*.61) for k in range(6))
            faces.append(tuple(range(offset,offset+6)))
            indices.append(3+(i+seed)%len(blossoms))
    plants=mesh("Individual leaves and flowers",verts,faces,foliage[0])
    for paint in foliage[1:]+blossoms:
        paint.use_backface_culling=False
        plants.data.materials.append(paint)
    for face,index in zip(plants.data.polygons,indices):
        face.material_index=index


def plinth(w,d,h):
    box("Continuous stone foundation",(0,-.80,0),(w+.19,1.62,d+.19),stone[0],.08)
    box("Limestone rubble lower floor",(0,h*.5,0),(w,h,d),stone[1],.064)
    rng=random.Random(round(w*31+d*65))
    for x in (-w*.5,w*.5):
        for z in (-d*.5,d*.5):
            for row in range(6):
                depth=.46 if row%2 else .69
                box("Alternating dressed corner quoins",(x,(row+.49)*h/6,z),
                    (.69 if row%2 else .46,h/6-.02,depth),rng.choice(stone),.045)
    for width,edge,angle in ((w,d*.5,0),(w,d*.5,math.pi),(d,w*.5,math.pi*.5),(d,w*.5,-math.pi*.5)):
        x,z=(0,edge if not angle else -edge) if angle in (0,math.pi) else (math.copysign(edge,angle),0)
        curb=box("Dressed foundation string course",(x,.35,z),(width+.16,.196,.23),stone[0],.027)
        curb.rotation_euler.z=angle


def facade(width,lower,top,variant,face):
    opening_y=lower+(top-lower)*.53
    for level in (lower-.04,lower+.218,top-.17):
        box("Chiselled oak belt",(0,level,.045),(width+.10,.20,.21),oak,.028)
    for x in (-width*.469,-width*.238,0,width*.238,width*.469):
        box("Pegged timber upright",(x,(lower+top)*.5,.107),(.196,top-lower,.19),oak,.029)
        for y in (lower+.30,top-.29):
            box("Exposed joint peg",(x,y,.212),(.064,.062,.036),endgrain,.011)
    for sign in (-1,1):
        timber("Deep corner brace",(sign*width*.465,top-.24,.16),
               (sign*width*.30,lower+.30,.16),.155,.13)
        timber("Sill diagonal brace",(sign*width*.223,lower+.28,.168),
               (sign*width*.118,opening_y-.49,.168),.116,.119)
        bay=sign*width*.242
        window(bay,opening_y,.177,w=1.02 if variant!=1 else 1.25,h=1.20+(variant==1)*.18,
               shutters=(face+variant)%3!=2)
        if face==0 or (face in (1,3) and variant==1):
            window_box(bay,opening_y-.76,.47,1.20,21+variant*8+face+sign)


def jetties(w,d,lower):
    for side in (-1,1):
        for x in (-w*.43,-w*.20,0,w*.20,w*.43):
            timber("Corbel below the jettied floor",(x,lower-.69,side*d*.49),
                   (x,lower-.04,side*(d*.5+.48)),.21,.21)


def dormer(x,y,z,w,d):
    facing=z+d*.5
    box("Dormer timber carcass",(x,y+.38,z),(w,1.49,d),oak,.04)
    box("Dormer plaster cheek",(x,y+.48,z),(w+.09,1.35,d-.09),lime[2],.033)
    window(x,y+.47,facing+.045,w*.58,.87,False)
    roof(x,y+1.16,z,w+.38,d+.35,.81,slate,lime[2])


def house(name,w,d,h,variant):
    lower=2.92
    plinth(w,d,lower)
    w_top,d_top=w+.76,d+.71
    box("Jettied lime and timber upper storey",(0,(lower+h)*.5,0),(w_top,h-lower,d_top),lime[variant],.063)
    jetties(w,d,lower)
    for number,(width,axis,angle) in enumerate(((w_top,d_top,0.0),(d_top,w_top,math.pi*.5),
                                               (w_top,d_top,math.pi),(d_top,w_top,-math.pi*.5))):
        def wall():
            base=axis*.5
            original=set(bpy.context.scene.objects)
            facade(width,lower,h,variant,number)
            for ob in bpy.context.scene.objects:
                if ob not in original:
                    ob.location+=point(0,0,base)
            if number in (1,3):
                for x in (-width*.28,width*.28):
                    window(x,1.62,base-.29,1.03,1.18,False)
        on_side(wall,0,angle)
    at=d*.505+.031
    box("Recess behind entrance leaf",(.04,1.13,at),(1.84,2.38,.158),shade,.045)
    for plank in range(7):
        box("Individual door boards",(.04+(plank-3)*.229,1.14,at+.097),(.22,2.18,.094),oak if plank%3 else cedar,.016)
    arched("Rounded entrance masonry",.04,0,at+.09,1.72,1.54,.18,stone[2],True)
    for y in (.68,1.36,1.91):
        box("Black strap hinge",(.04,y,at+.109),(1.32,.09,.069),iron,.016)
    ellipse("Ring pull",(.60,1.12,at+.139),(.074,.085,.028),brass,12)
    rise=(3.24,3.82,3.12)[variant]
    for side in (-1,1):
        craft.pendant(side*1.19,2.13,at+.30)
        craft.awning(side*w*.29,2.44,at+.14,2.02)
    craft.roof(0,2.62,at+.37,1.27,1.48,.81,craft.SEA,across=True,infill=craft.DARK)
    if variant==1:
        box("Inn balcony joists",(0,3.40,at+1.07),(5.1,.20,1.39),oak)
        for i in range(15):
            box("Carved baluster",((i-7)*.34,3.94,at+1.72),(.088,.97,.087),cedar)
        box("Inn rail",(0,4.45,at+1.72),(5.13,.144,.134),oak)
        for side in (-1,1):
            box("Balcony return",(side*2.43,4.45,at+1.09),(.121,.142,1.33),oak)
            timber("Brace",(side*2.37,2.68,at+.165),(side*2.37,3.33,at+1.52),.137,.16)
    craft.finial(0,h+rise,d_top*.47,.53 if variant!=1 else .89)
    roof(0,h,0,w_top+.74,d_top+.73,rise,slate,lime[variant])
    if variant in (0,1):
        for sign in ([-1] if variant==0 else [-1,1]):
            dormer(sign*w*.245,h+rise*.34,d*.43,1.38 if variant==0 else 1.57,1.12)
    if variant==2:
        roof(w*.142,h-.18,d*.387,w*.54,d*.46,2.27,slate,lime[variant])
    box("Stone flue",(w*.29,h+1.59,-d*.24),(.82,2.66,1.10),stone[0],.047)
    box("Hooded chimney coping",(w*.29,h+2.97,-d*.24),(1.04,.21,1.24),stone[2],.042)
    for side in (-1,1):
        window(w*.29*side,1.55,at-.022,.92,1.09)
        window_box(w*.29*side,.90,at+.27,1.29,29+variant+side)
    export(name)


def stall(name,cloth):
    for x in (-1.66,1.66):
        for z,top in ((-.86,2.68),(.79,2.47)):
            box("Mortised market upright",(x,top*.5,z),(.157,top,.163),oak,.026)
            timber("Market timber knee brace",(x,top-.69,z),(x*.78,top-.15,z),.107,.10)
        timber("Sloping canvas stretcher",(x,2.69,-1.13),(x,2.38,1.36),.113,.10)
    for z,y in ((-1.095,2.69),(1.313,2.386)):
        timber("Canvas crossbar",(-1.88,y,z),(1.88,y,z),.114,.112)
    box("Broad market counter",(0,.90,.35),(3.30,.15,1.04),cedar,.040)
    for column in range(11):
        x=(column-5)*.294
        box("Individual stall apron boards",(x,.51,.66),(.289,.63,.12),oak if column%3==0 else cedar,.019)
    for level in (.244,.779):
        box("Raised apron battens",(0,level,.746),(3.33,.106,.098),oak,.018)
    for x in (-1.25,-.42,.42,1.25):
        box("Fruit and bread tray",(x,1.025,.44),(.72,.105,.62),cedar,.027)
        for j in range(7):
            y=1.132+.021*(j%2)
            ellipse("Produce on display",(x+((j%3)-1)*.17,y,.26+(j//3)*.145),(.086,.069,.081),
                    (ochre,crimson,jade)[int((x+2)*5)%3],10)
    cloth.use_backface_culling=False
    trim=mat("Cream sailcloth piping","d8bc8e",.91)
    trim.use_backface_culling=False
    columns,rows=32,10
    vertices,faces=[],[]
    for j in range(rows+1):
        t=j/rows
        for i in range(columns+1):
            u=i/columns
            x=(u-.5)*3.70
            y=2.74-.31*t-.14*math.sin(t*math.pi)*math.sin(u*math.pi)**2
            y+=.042*math.sin(u*6*math.tau+t*1.4)*math.sin(t*math.pi)**2
            vertices.append(point(x,y,-1.12+2.46*t))
    for j in range(rows):
        for i in range(columns):
            a=j*(columns+1)+i
            b=a+columns+1
            faces.append((a,b,b+1,a+1))
    mesh("Draped canvas over the market frame",vertices,faces,cloth,True)
    vertices,faces=[],[]
    for i in range(columns+1):
        u=i/columns
        x=(u-.5)*3.70
        hem=2.19-.080*(.5-.5*math.cos(u*8*math.tau))
        fold=.048*math.sin(u*8*math.tau)
        vertices.extend(point(x,y,z) for y,z in ((2.437,1.34),(hem+.093,1.365+fold*.48),
                                                 (hem+.015,1.408+fold),(hem,1.411+fold)))
    for i in range(columns):
        for band in range(3):
            a=i*4+band
            faces.append((a,a+1,a+5,a+4))
    skirt=mesh("Scalloped front with woven binding",vertices,faces,cloth,True)
    skirt.data.materials.append(trim)
    for polygon in skirt.data.polygons:
        if polygon.index%3==2:
            polygon.material_index=1
    for x in (-1.15,1.15):
        loft("Copper counter jug",[(x,1.04,-.35,.106,.106),(x,1.17,-.35,.135,.135),
                                 (x,1.25,-.35,.059,.06),(x,1.34,-.35,.062,.063)],brass,13)
    export(name)


def plaza_planter():
    box("Planter masonry plinth",(0,.075,0),(1.88,.15,.94),stone[0],.045)
    for z in (-.375,.375):
        for x in (-.61,0,.61):
            box("Hand cut planter ashlar",(x,.28,z),(.596,.28,.22),stone[1 if x else 2],.038)
        box("Weathered flower bed coping",(0,.431,z),(1.99,.135,.30),stone[2],.045)
    for x in (-.823,.823):
        box("Closed planter end",(x,.27,0),(.22,.30,.71),stone[1],.043)
        box("Flower bed end coping",(x,.43,0),(.35,.13,.90),stone[2],.04)
    # Place the flower box below the stone lips so only earth, leaves and flowers are visible.
    for z in (-.18,.18):
        window_box(0,.21,z,1.54,17 if z<0 else 29)
    export("atlas_port_flower_bed")


def arcade():
    for x in (-3.25,3.25):
        box("Arcade pillar",(x,1.03,0),(.61,2.10,1.48),stone[1],.062)
        box("Rusticated pier plinth",(x,.216,0),(.84,.43,1.70),stone[2],.06)
        box("Arcade capital",(x,1.95,0),(.75,.201,1.65),stone[2],.056)
    arched("Limestone raised arcade",0,0,.12,6.48,1.98,.48,stone[1],True)
    arched("Rear dressed arch ring",0,0,-.57,6.48,1.98,.39,stone[2],True)
    box("Wood eaves across the gallery",(0,5.44,0),(7.45,.39,1.86),oak,.038)
    export("atlas_port_arcade")


def well():
    for ring in range(4):
        for key in range(14):
            a=math.tau*(key+.5*(ring%2))/14
            ob=box("Hewn stone well ring",(math.cos(a)*1.03,.12+ring*.225,math.sin(a)*1.03),
                   (.43,.225,.39),stone[(key+ring)%4],.040)
            ob.rotation_euler.z=-a
    loft("Well interior",[(0,.22,0,1.,1.),(0,.26,0,.98,.98)],shade,24)
    for x in (-1.02,1.02):
        box("Tapered oak well support",(x,1.34,.015),(.167,2.7,.22),oak,.036)
    roof(0,2.62,0,2.73,2.06,1.00,slate)
    beam("Well turning spindle",(-1.16,1.81,.03),(1.20,1.81,.03),.086,cedar,12)
    beam("Bucket line",(.11,.81,.04),(.11,1.81,.04),.023,rope,8)
    loft("Well bucket",[(.11,.62,.05,.11,.11),(.11,.92,.05,.14,.14)],cedar,13)
    export("atlas_port_well")


def boathouse():
    w,d=8.0,7.0
    plinth(w,d,3.44)
    craft.roof(-.85,3.47,0,7.64,5.0,2.81,craft.SEA,across=True,infill=craft.LIME)
    # Service entrance on the pier side as well as the inland landing.
    for sign in (-1,1):
        edge = 3.61*sign
        box("Timber belt",(0,3.31,edge),(8.18,.18,.20),oak)
        for dx in (-3.96,-2.51,-.42,3.94):
            box("Harbor framing",(dx,1.71,edge),(.19,3.42,.16),oak)
        craft.finial(-.85,6.28,edge,.68)
        before=set(bpy.context.scene.objects)
        window(-.85,4.33,3.88,1.21,1.13,False)
        craft.planter(-.85,3.75,4.11,1.73)
        craft.roof(-1.43,2.57,4.12,1.49,1.57,.89,craft.SEA,across=True,infill=craft.LIME)
        craft.pendant(-.18,2.08,3.99)
        craft.awning(1.53,2.78,3.74,2.46)
        if sign<0:
            window(1.53,1.66,3.68,1.51,1.29)
            box("Harbour gate",(-1.43,1.16,3.73),(1.65,2.32,.134),cedar)
            for k in range(6):
                box("Dressed planks",(-1.43+(k-2.5)*.256,1.14,3.807),(.225,2.27,.06),oak,.012)
            craft.turn_since(before)
    for side in (-1,1):
        before=set(bpy.context.scene.objects)
        for sz in (-1.56,1.56):
            window(sz,1.63,4.05,1.31,1.34)
            craft.planter(sz,.93,4.32,1.66)
            craft.awning(sz,2.73,4.14,2.40)
        craft.turn_since(before,side*math.pi/2)
    for x in (-5.66,3.92):
        for z in (-3.56,3.56):
            box("Portico column",(x,1.62,z),(.235,3.29,.27),oak,.053)
    window(.96,1.82,3.58,1.12,1.26)
    box("Service door frame",(-1.43,1.17,3.61),(1.73,2.35,.19),oak,.044)
    box("Service door panels",(-1.43,1.17,3.735),(1.54,2.14,.14),cedar,.034)
    for x,z in ((-5.38,2.44),(-4.63,2.46),(3.35,3.84)):
        loft("Coopered shipping barrel",[(x,.0,z,.284,.285),(x,.38,z,.386,.385),
                                         (x,.81,z,.313,.317)],cedar,15)
        for y in (.14,.57,.72):
            loft("Black barrel hoops",[(x,y,z,.392,.391),(x,y+.038,z,.393,.391)],iron,15)
    export("atlas_harbormaster")


def ferry():
    hull = mat("Deep green ferry planking","3c6463",.69)
    antifouling = mat("Copper brown waterline","745643",.78)
    sections=[(-4.45,.025,.71),(-3.60,.80,.56),(-2.55,1.22,.51),(-1.22,1.48,.46),
              (.12,1.56,.44),(1.63,1.47,.44),(2.98,1.23,.46),(3.78,.79,.51),(4.0,.42,.60)]
    rows=(0,.26,.55,.78,1.)
    def station(z,half,top):
        return [point(half*math.sin(math.pi*(row-.5)),top-(1-abs(row-.5)*2)*.96,z) for row in rows]
    vertices=[value for z,half,top in sections for value in station(z,half,top)]
    faces=[(i*5+j,i*5+j+1,(i+1)*5+j+1,(i+1)*5+j) for i in range(len(sections)-1) for j in range(4)]
    body=mesh("Clinker built passenger hull",vertices,faces,hull,True)
    body.data.materials.append(antifouling)
    for n,polygon in enumerate(body.data.polygons):
        polygon.material_index=1 if n%4 in (1,2) else 0
    stern=station(*sections[-1])
    mesh("Oak stern transom",stern,[(0,1,2,3,4)],hull)
    for side in (-1,1):
        for (z,r,y),(zz,rr,yy) in zip(sections,sections[1:]):
            beam("Compound gunwale",(side*r,y,z),(side*rr,yy,zz),.078,cedar,10)
    for i in range(16):
        z=-2.90+i*.398
        box("Adzed transverse deck board",(0,.452,z),(2.33-.12*abs(z),.095,.386),cedar,.023)
    for z in (-2.35,-.95,1.86,2.65):
        for x in (-.96,.96):
            box("Seat brass installed bracket",(x,.655,z),(.11,.36,.132),iron,.019)
        box("Varnished passenger thwart",(0,.817,z),(2.38,.116,.40),oak,.040)
    for x in (-1.05,1.05):
        for z in (-.58,1.34):
            box("Passenger hood upright",(x,1.62,z),(.104,2.30,.129),oak,.025)
    hood=[point(x,y+.31,z) for z in (-.80,1.58) for x,y in ((-1.25,2.30),(-.66,2.54),(.0,2.63),(.66,2.54),(1.25,2.30))]
    for z in (-.65,1.45):
        for x in (-1.08,1.08):
            beam("Canvas stretcher",(x,2.67,z),(0,2.90,z),.047,cedar,7)
    jade.use_backface_culling=False
    mesh("Raised canvas ferry hood",hood,[(i,i+1,i+6,i+5) for i in range(4)],jade,True)
    for x in (-1.1,1.1):
        loft("Tied coir fender",[(x,.22,1.61,.105,.101),(x,.57,1.61,.118,.111)],rope,12)
    export("atlas_lake_ferry")


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    if "ferry" in sys.argv:
        ferry()
        return
    if "stalls" in sys.argv:
        stall("atlas_ochre_market_stall",ochre)
        stall("atlas_sage_market_stall",jade)
        plaza_planter()
        return
    house("atlas_canal_house",8.8,7.8,5.8,0)
    house("atlas_lantern_inn",11.2,9.1,7.25,1)
    house("atlas_scribes_house",7.25,7.3,6.58,2)
    if "houses" in sys.argv:
        return
    stall("atlas_ochre_market_stall",ochre)
    stall("atlas_sage_market_stall",jade)
    plaza_planter()
    arcade()
    well()
    boathouse()
    ferry()


if __name__=="__main__":
    main()
