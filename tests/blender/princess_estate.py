"""Bake the original Briar Crown estate, saddle horse and field equipment."""
import math
import random
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

out = Path(__file__).resolve().parents[2] / "games/princess/assets"
rng = random.Random(3541)

def point(x, y, z):
    return Vector((x, -z, y))

def mat(name, hex_color, rough=.79, metal=0, glow=0):
    def linear(v):
        return ((v+.055)/1.055)**2.4 if v > .04045 else v/12.92
    rgb = tuple(linear(int(hex_color[i:i+2], 16)/255) for i in (0,2,4))
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgb,1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Emission Color"].default_value = (*rgb,1)
    bs.inputs["Emission Strength"].default_value = glow
    m.diffuse_color = (*rgb,1)
    return m

ivory = [mat("Ivory limestone "+str(i), c) for i,c in enumerate(("b8afa1","d4cab7","c9bfae","b1a496","ddd0ba"))]
slate = [mat("Glazed slate "+str(i), c,.54) for i,c in enumerate(("344863","3f5874","496982","30445d"))]
wood = mat("Walnut", "67453c")
wood_light = mat("Oiled oak", "9d6a44")
plaster = mat("Rose plaster", "d6b8b6")
gold = mat("Brushed brass","d8aa58",.34,.52)
iron = mat("Blued steel","414d58",.39,.65)
dark = mat("Window recess","303545")
glass = [mat("Opal stained glass "+str(i), c,.37,.14,.13) for i,c in enumerate(("537f93","c6797f","a4bdd3","dfb869"))]
wine = mat("Burgundy weave","8f344e",.92)
blue = mat("Royal blue weave","404e82",.90)
fabric = mat("Linen fabric","eadace",.90)
hay = mat("Oat straw","c7a064")
chestnut = mat("Chestnut coat","955c40",.66)
coat_light = mat("Chestnut stockings","b78665",.69)
mane = mat("Mane and brows","402b2d",.76)
hooves = mat("Hooves","302c34")
black = mat("Warm black","261e23",.38)
string = mat("Bowstring linen","dcccac",.84)

def mesh(name, vertices, faces, paint, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],faces)
    data.update()
    ob = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(ob)
    data.materials.append(paint)
    if smooth:
        for poly in data.polygons:
            poly.use_smooth = True
    return ob

def box(name, loc, size, paint, bevel=.015):
    x,y,z = size
    corners = [(i*x,j*y,k*z) for i,j,k in [(-.5,-.5,-.5),(.5,-.5,-.5),(.5,-.5,.5),(-.5,-.5,.5),
                 (-.5,.5,-.5),(.5,.5,-.5),(.5,.5,.5),(-.5,.5,.5)]]
    ob = mesh(name,[point(*v) for v in corners],[(1,2,3,0),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)],paint)
    ob.location = point(*loc)
    if bevel:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(bevel,min(size)*.22),segments=1,affect="EDGES")
        bm.to_mesh(ob.data)
        bm.free()
    return ob

def loft(name, rows, paint, sides=16, smooth=True):
    centers = [point(*row[:3]) for row in rows]
    vertices = []
    for i,(center, row) in enumerate(zip(centers,rows)):
        axis=(centers[min(i+1,len(rows)-1)]-centers[max(0,i-1)]).normalized()
        a=Vector((1,0,0))
        if abs(axis.dot(a))>.95:
            a=Vector((0,1,0))
        a=(a-axis*axis.dot(a)).normalized()
        b=axis.cross(a)
        for j in range(sides):
            t=math.tau*j/sides
            vertices.append(center + a * (row[3]*math.cos(t)) + b * (row[4]*math.sin(t)))
    faces=[tuple(reversed(range(sides)))]
    for i in range(len(rows)-1):
        for j in range(sides):
            k=(j+1)%sides
            faces.append((i*sides+j,i*sides+k,(i+1)*sides+k,(i+1)*sides+j))
    faces.append(tuple(range((len(rows)-1)*sides,len(rows)*sides)))
    return mesh(name,vertices,faces,paint,smooth)

def beam(name,a,b,width,paint, sides=8):
    return loft(name,[(*a,width*.5,width*.5),(*b,width*.5,width*.5)],paint,sides,False)

def ellipse(name, at, size, paint, detail=16):
    x,y,z=at
    w,h,d=size
    rows=[(x,y+h*math.sin(t),z,max(.003,w*math.cos(t)),max(.003,d*math.cos(t))) for t in
          [-1.55,-1.30,-1.02,-.69,-.35,0,.35,.69,1.02,1.30,1.55]]
    return loft(name,rows,paint,detail)

def arched(name,x,bottom,z,width,spring,frame,paint,opening=False):
    radius=width*.5
    if not opening:
        box(name+" recess",(x,bottom+spring*.5,z), (width,spring,.07),dark,.015)
        for i in range(12):
            a,b=math.pi*i/12,math.pi*(i+1)/12
            verts=[point(x,bottom+spring,z+.045),point(x+radius*math.cos(a),bottom+spring+radius*math.sin(a),z+.045),
                point(x+radius*math.cos(b),bottom+spring+radius*math.sin(b),z+.045)]
            ob=mesh(name+" crown",verts,[(0,2,1)],glass[i%4] if paint in glass else paint)
            ob.data.materials[0].use_backface_culling=False
        for offset in (-.29,0,.29):
            box(name+" pane",(x+width*offset,bottom+spring*.52,z+.063),(width*.245,spring*.94,.041),paint,.012)
        box(name+" glazing bar",(x,bottom+spring*.71,z+.09),(width,.064,.055),gold,.008)
    for side in (-1,1):
        box(name+" jamb",(x+side*(radius+frame*.43),bottom+spring*.5,z+.08),(frame,spring,.19),ivory[4],.031)
    for i in range(13):
        a,b=math.pi*i/13+.022,math.pi*(i+1)/13-.022
        points=[]
        for depth in (z-.025,z+.17):
            for r,t in ((radius,a),(radius,b),(radius+frame,b),(radius+frame,a)):
                points.append(point(x+r*math.cos(t),bottom+spring+r*math.sin(t),depth))
        mesh(name+" voussoir",points,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],ivory[(i+1)%5])

def tapered_roof(name,x,y,z,rise,radius,sides=12):
    coords=[]
    for r,h in ((radius,0),(radius*.94,.15),(radius*.69,rise*.34),(radius*.36,rise*.72),(.06,rise)):
        for i in range(sides):
            a=math.tau*i/sides
            coords.append(point(x+r*math.cos(a),y+h,z+r*math.sin(a)))
    for ring in range(4):
        for i in range(sides):
            j=(i+1)%sides
            f=(ring*sides+i,ring*sides+j,(ring+1)*sides+j,(ring+1)*sides+i)
            mesh(name+" slate corsing",[coords[k] for k in f],[(3,2,1,0),(0,1,2,3)],slate[(i+ring)%4])
    beam("Brass finial shaft",(x,y+rise-.03,z),(x,y+rise+.57,z),.058,gold)
    ellipse("Finial",(x,y+rise+.40,z),(.089,.102,.089),gold,12)

def gable(name,x,y,z,w,d,h, closed_base=True, tiled=False, cap_material=None):
    faces=[(0,2,1),(3,4,5),(0,3,5,2),(2,5,4,1),(0,1,4,3)]
    ob=mesh(name,[point(x+i*w/2,y+j*h,z+k*d/2) for i,j,k in
        [(-1,0,-1),(1,0,-1),(0,1,-1),(-1,0,1),(1,0,1),(0,1,1)]],
        faces if closed_base else faces[:-1],cap_material or slate[0])
    ob.data.materials.append(slate[1]); ob.data.polygons[2].material_index=1
    ob.data.materials.append(slate[2]); ob.data.polygons[3].material_index=2
    for side in (-1,1):
        if not tiled:
            for k in range(1,9):
                t=k/10
                xx=x+side*w*.5*t
                yy=y+h*(1-t)+.033
                beam("Roof standing seam",(xx,yy,z-d*.5),(xx,yy,z+d*.5),.034,slate[(k+1)%4],6)
        beam("Eave fascia",(x+side*w*.5,y-.06,z-d*.51),(x+side*w*.5,y-.06,z+d*.51),.14,ivory[2])
        for face in (-1,1):
            beam("Limestone gable rake",(x,y+h,z+face*d*.5),
                 (x+side*w*.5,y,z+face*d*.5),.12,ivory[2],10)
    if tiled:
        pantile_courses(name+" pantile courses",x,y,z,w,d,h,slate)
    beam("Ridge crest",(x,y+h+.033,z-d*.5),(x,y+h+.033,z+d*.5),.083,gold)

def pantile_courses(name,x,y,z,w,d,h,palette):
    """Lay shallow, individually shaded clay tiles over both gable slopes."""
    slope_length=math.hypot(w*.5,h)
    row_count=max(1,round(slope_length/.46))
    col_count=max(1,round(d/.60))
    row_pitch=slope_length/row_count
    col_pitch=d/col_count
    tile_length=row_pitch*.93
    tile_width=col_pitch*.94
    vertices=[]
    faces=[]
    material_indices=[]
    tile_rng=random.Random(9173+round(w*31)+round(d*17)+round(h*43))
    for side in (-1,1):
        normal=Vector((side*h,0,w*.5)).normalized()
        for row in range(row_count):
            along_center=(row+.5)*row_pitch
            for column in range(col_count):
                stagger=(column+.5)*col_pitch+(row%2)*col_pitch*.5
                across_center=max(-d*.5+tile_width*.5,min(d*.5-tile_width*.5,-d*.5+stagger))
                base=len(vertices)
                thickness=.022+tile_rng.uniform(-.002,.002)
                for along_index in range(3):
                    along=along_center+(along_index*.5-.5)*tile_length
                    t=along/slope_length
                    roof_x=x+side*w*.5*(1-t)
                    roof_y=y+h*t
                    for across_index in range(3):
                        across=across_index*.5
                        local_z=across_center+(across-.5)*tile_width
                        crown=.033*(1-(2*across-1)**2)
                        crown+=.003*math.sin(math.pi*along_index*.5)
                        point_on_roof=point(roof_x,roof_y,z+local_z)+normal*(thickness+crown)
                        vertices.append(tuple(point_on_roof))
                material_index=tile_rng.choices(range(len(palette)),weights=(15,3,1,1),k=1)[0]
                for along_index in range(2):
                    for across_index in range(2):
                        a=base+along_index*3+across_index
                        faces.append((a,a+3,a+4,a+1) if side>0 else (a,a+1,a+4,a+3))
                        material_indices.append(material_index)
    roof_tiles=mesh(name,vertices,faces,palette[0],True)
    for material in palette[1:]:
        roof_tiles.data.materials.append(material)
    for polygon,material_index in zip(roof_tiles.data.polygons,material_indices):
        polygon.material_index=material_index

def tower(x,z,y,r,spire=True):
    loft("Dressed ashlar tower",[(x,-1.6,z,r*1.12,r*1.12),(x,.55,z,r,r),(x,y,z,r,r)],ivory[2],14,False)
    for belt in (1.1,y*.52,y-.48,y+.08):
        loft("Projecting stringcourse",[(x,belt-.12,z,r*1.065,r*1.065),(x,belt+.09,z,r*1.065,r*1.065)],ivory[4],14,False)
    for row in range(13):
        level=1.55+row*(y-2.0)/13
        for face in range(0,14,2):
            t=(face+.5*(row%2)+.51)*math.tau/14
            brick=box("Inset ashlar", (x+math.cos(t)*r*.984,level,z+math.sin(t)*r*.984),
                 (r*.37,.24,.07),rng.choice(ivory),.013)
            brick.rotation_euler[2]=-t-math.pi*.5
    for side in (1,-1):
        arched("Lancet",x-r*.30*side,y-3.1,z+r*math.sqrt(.91),r*.34,1.27,.095,glass[0])
    for i in range(9):
        t=math.tau*i/9
        o=box("Battlement",(x+math.cos(t)*r*.94,y+.25,z+math.sin(t)*r*.94),(r*.42,.73,.28),ivory[1],.036)
        o.rotation_euler[2]=-t-math.pi*.5
    if spire:
        tapered_roof("Turret",x,y+.64,z,y*.64,r*1.14,14)

def banner(x,y,z,paint):
    box("Heraldry textile",(x,y,z),(.82,2.14,.044),paint,.013)
    box("Pendant gold stitch",(x,y-.88,z+.03),(.80,.115,.022),gold,.004)
    ring=box("Royal lozenge",(x,y+.12,z+.037),(.32,.32,.026),gold,.018)
    ring.rotation_euler[1]=math.pi/4
    beam("Crossbar",(x-.51,y+1.05,z),(x+.51,y+1.05,z),.070,gold)

def estate():
    box("Lower ashlar plinth",(0,-.83,-6.9),(23.15,1.46,22.65),ivory[0],.13)
    box("Chamber footing",(16.5,-.84,-4.35),(11.15,1.48,11.6),ivory[0],.12)
    for x in [-2.8,2.8]:
        box("Gatehouse wall",(x,3.73,4.47),(2.75,7.1,.50),ivory[2],.075)
    box("Gate lintel",(0,6.19,3.1),(8.4,2.22,2.23),ivory[1],.065)
    arched("Great gate",0,.035,4.43,2.86,3.61,.33,wood,True)
    box("Above the gate arch",(0,5.9,4.03),(3.12,2.03,.19),ivory[1],.04)
    box("Gate landing",(0,-.10,4.85),(4.45,.25,1.80),ivory[4],.024)
    for i in range(8):
        box("Keep merlon",(-3.68+i*1.05,7.65,4.25),(.60,.87,.58),ivory[4],.041)
    gable("Vaulted palace roof",0,7.82,-6.97,23.9,22.34,4.52,False)
    box("Rear limestone facing",(0,3.77,-18.14),(23.45,7.54,.27),ivory[1],.032)
    for side in (-1,1):
        x=6.44*side
        box("Palace front facing",(x,3.81,4.66),(9.98,7.62,.48),ivory[1],.041)
        side_spans=[(-18.19,4.36)] if side < 0 else [(-18.19,-10.18),(1.50,4.36)]
        for back,front in side_spans:
            box("Palace side facing",(side*11.28,3.74,(back+front)*.5),(.30,7.48,front-back),ivory[2],.032)
        for k in range(3):
            arched("Royal window",x-2.71+k*2.71,2.72,4.92,1.15,1.64,.15,glass[k%3])
        banner(side*3.1,4.65,4.99,wine if side<0 else blue)
        tower(side*13.17,3.86,7.3,1.85)
        tower(side*12.65,-17.87,9.3,1.58)
    box("Chamber front facing",(16.57,2.31,1.50),(10.95,4.62,.26),ivory[1],.032)
    box("Chamber back facing",(16.57,2.31,-10.18),(10.95,4.62,.26),ivory[1],.032)
    box("Chamber side facing",(21.96,2.31,-4.35),(.26,4.62,11.77),ivory[2],.032)
    arched("Chamber east window",16.4,1.46,1.67,1.36,1.53,.15,glass[2])
    gable("Chamber slate roof",16.43,4.74,-4.38,11.51,12.15,2.99,False)
    finish("rosewatch_castle")

def door_leaf(name,w,h,large):
    depth=.19 if large else .14
    box("Mitered oak door frame",(w*.5,h*.5,0),(w,h,depth),wood,.029)
    if large:
        for col in range(5):
            box("Raised oak plank",((col+.5)*w/5,h*.50,0),(w/5-.015,h-.09,depth+.052),wood_light,.014)
    for face in (-1,1):
        for y in (h*.25,h*.76):
            z=face*(depth*.5+.033)
            if large:
                box("Hand-forged strap",(w*.48,y,z),(w*.91,.108,.047),iron,.013)
                for x in (.12,w*.49,w*.85):
                    ellipse("Iron rivet",(x,y,z+face*.029),(.027,.027,.018),gold,8)
            else:
                box("Raised panel",(w*.5,y,z),(w*.79,h*.32,.072),wood_light,.038)
                box("Recessed bevel",(w*.5,y,z+face*.042),(w*.68,h*.25,.033),wood,.031)
        for y in (.40,h-.44):
            box("Hinge plate",(.14,y,face*(depth*.5+.026)),(.28,.133,.060),iron,.023)
        plate_z=face*(depth*.5+.055)
        handle_x,handle_y=w-.20,1.10
        box("Brass escutcheon",(handle_x,handle_y,plate_z),(.155,.255,.048),gold,.031)
        for i in range(10):
            a,b=(i*math.tau/10,(i+1)*math.tau/10)
            r=.079
            z=plate_z+face*.065
            beam("Forged ring handle",(handle_x+r*math.cos(a),handle_y+r*math.sin(a),z),
                 (handle_x+r*math.cos(b),handle_y+r*math.sin(b),z),.026,iron,8)
    finish(name)

def room_wall(x,z,w,h,d):
    box("Plastered stone wall",(x,h*.50,z),(w,h,d),plaster,.032)
    box("Oak wainscot rail",(x,.93,z),(w+.035,.116,d+.042),wood,.012)
    box("Limestone baseboard",(x,.11,z),(w+.05,.22,d+.062),ivory[2],.018)

def pedestal(x,z):
    box("Royal dais",(x,.105,z),(5.5,.21,2.17),ivory[3],.048)
    box("Dais step",(x,.051,z+1.10),(5.5,.102,.72),ivory[2],.029)

def chair(x,z,color):
    box("Throne back oak",(x,1.55,z-.38),(.86,1.61,.17),wood,.056)
    box("Padded throne back",(x,1.59,z-.272),(.62,1.30,.13),color,.054)
    box("Padded seat",(x,.74,z),(.76,.145,.70),color,.027)
    for side in [-1,1]:
        box("Carved arm",(x+side*.41,1.02,z),(.13,.16,.73),gold,.022)
        for depth in [-.26,.26]:
            box("Throne leg",(x+side*.30,.43,z+depth),(.12,.56,.13),wood,.018)
    ellipse("Throne crest",(x,2.39,z-.37),(.16,.16,.065),gold,12)

def chandelier(x,y,z):
    beam("Chandelier suspension",(x,y,z),(x,y+2.9,z),.060,iron)
    for i in range(9):
        a=math.tau*i/9
        b=math.tau*(i+1)/9
        p=(x+.82*math.cos(a),y,z+.82*math.sin(a))
        q=(x+.82*math.cos(b),y,z+.82*math.sin(b))
        beam("Chandelier rim",p,q,.088,gold)
        beam("Lamp support",(x,y+.49,z),p,.046,gold)
        ellipse("Opal lamp",(p[0],y+.20,p[2]),(.105,.20,.105),glass[3],12)

def interior():
    box("Great hall stone base",(0,-.13,-1),(22.6,.26,22.6),ivory[0],.036)
    for row in range(10):
        for col in range(10):
            box("Ivory flagstone",(-9.9+col*2.2,.012,-10.9+row*2.2),(2.175,.033,2.175),ivory[(row+col)%4],.012)
    for a,b in ((-11,1.42),(3.61,10)):
        room_wall(11,(a+b)*.5,.45,7.1,b-a)
    box("Bedroom opening lintel",(11,4.98,2.52),(.49,4.13,2.30),plaster,.04)
    for z in (1.45,3.58):
        box("Chamber door jamb",(11,1.45,z),(.55,2.89,.11),wood,.019)
    box("Chamber door head",(11,2.91,2.52),(.57,.14,2.25),wood,.021)
    for x in (-11,):
        room_wall(x,-.75,.48,7.2,21.9)
    room_wall(0,-12,22.5,7.15,.5)
    for x in (-6.34,6.34):
        room_wall(x,10.12,9.82,7.15,.5)
    box("South gate lintel",(0,5.57,10.12),(2.92,3.16,.50),plaster,.032)
    for x in [-8,-4,0,4,8]:
        arched("Hall stained glass",x,2.21,-11.73,1.49,2.37,.18,glass[(round(x/4)+2)%4])
    for side in (-1,1):
        for row in (-8,-4,0,4,8):
            x=side*8.3
            loft("Vault pier",[(x,.0,row,.34,.34),(x,6.3,row,.34,.34)],ivory[2],12,False)
            box("Pier capital",(x,6.32,row),(1.0,.29,1.0),ivory[1],.045)
            box("Pier base",(x,.19,row),(.91,.37,.91),ivory[0],.038)
    for zz in (-8,-4,0,4,8):
        for i in range(16):
            a=math.pi*i/16
            b=math.pi*(i+1)/16
            beam("Barrel vault rib",(8.3*math.cos(a),6.4+2.85*math.sin(a),zz),
                (8.3*math.cos(b),6.4+2.85*math.sin(b),zz),.23,ivory[3],8)
    for band in range(17):
        a=math.pi*band/17
        b=math.pi*(band+1)/17
        aa=(10.73*math.cos(a),6.76+3.10*math.sin(a))
        bb=(10.73*math.cos(b),6.76+3.10*math.sin(b))
        v=[point(aa[0],aa[1],-11.85),point(bb[0],bb[1],-11.85),
           point(bb[0],bb[1],10.06),point(aa[0],aa[1],10.06)]
        mesh("Plaster vault panel",v,[(0,1,2,3),(3,2,1,0)],plaster)
    for zz in (-6,2,7):
        chandelier(0,4.43,zz)
    for x in (-6,6):
        banner(x,3.49,-11.64,wine if x<0 else blue)
    pedestal(0,-9.60)
    chair(-1.44,-9.52,wine)
    chair(1.44,-9.52,blue)
    box("Runner weave",(0,.046,-.63),(3.28,.025,17.7),wine,.008)
    for x in (-1.56,1.56):
        box("Runner gold braid",(x,.061,-.63),(.032,.008,17.63),gold,.003)
    for x,z in [(-6,-5),(-6,4),(6,-5)]:
        box("Carved bench seat",(x,.49,z),(2.15,.18,.57),wood_light,.045)
        for side in (-1,1):
            box("Bench foot",(x+side*.87,.225,z),(.16,.44,.49),wood,.023)
    # The east hall and chamber are joined by the actual open doorway in the wall.
    box("Chamber parquet",(16.4,-.10,1.7),(10.85,.23,11.6),wood_light,.025)
    for row in range(17):
        box("Chamber board seam",(16.38,.025,-3.80+row*.67),(10.75,.014,.018),wood,.003)
    box("Chamber cream ceiling",(16.37,4.53,1.65),(10.81,.17,11.42),ivory[1],.033)
    for zz in [-3.4,-1.5,.4,2.3,4.2,6.1]:
        box("Chamber ceiling timber",(16.38,4.42,zz),(10.74,.20,.15),wood,.016)
    room_wall(21.75,1.62,.42,4.6,11.43)
    for z in (-4.05,7.35):
        room_wall(16.35,z,10.92,4.6,.41)
    box("Chamber rug",(16.6,.048,2.22),(4.3,.038,4.14),blue,.064)
    for x in (18.67,14.57):
        box("Rug stitch",(x,.072,2.22),(.056,.02,4.03),gold,.002)
    bx,bz=18.25,-1.84
    box("Bedstead",(bx,.54,bz),(2.51,.61,2.87),wood,.077)
    box("Mattress",(bx,.89,bz),(2.43,.20,2.72),fabric,.067)
    box("Quilt",(bx,.999,bz+.37),(2.44,.11,1.86),wine,.060)
    for k in (-1,1):
        ellipse("Down pillow",(bx+k*.49,1.045,bz-.76),(.46,.13,.32),fabric,16)
        for offset in (-1.24,1.24):
            box("Baldaquin carved post",(bx+k*1.27,1.64,bz+offset),(.140,3.21,.14),wood,.026)
    box("Baldaquin",(bx,3.23,bz),(2.94,.13,3.05),wine,.046)
    for side in (-1,1):
        banner(bx+side*1.23,2.44,bz-1.30,wine)
    for x in (13.3,14.9):
        arched("Chamber window",x,1.60,-3.80,1.13,1.22,.115,glass[2])
    box("Writing desk",(13.94,.92,-2.96),(2.13,.135,.64),wood_light,.035)
    for s in (-1,1):
        box("Desk foot",(13.94+s*.91,.43,-2.96),(.09,.87,.53),wood,.012)
    box("Journal",(14.42,1.035,-2.98),(.40,.055,.27),blue,.011)
    box("Hope chest",(20.23,.32,4.83),(1.84,.64,.85),wood_light,.082)
    box("Chest lid",(20.23,.68,4.83),(1.94,.15,.92),wood,.080)
    for xx in [19.59,20.85]:
        box("Chest brass band",(xx,.36,5.27),(.16,.67,.033),gold,.012)
    for xx in [12.69,13.96,14.33,15.59]:
        for fold in range(5):
            off=(fold-2)*.037
            loft("Curtain velvet fold",[(xx+off,1.34,-3.61,.048,.034),(xx+off*.77,2.18,-3.62,.045,.04),
                (xx+off,3.21,-3.61,.050,.048)],wine,10)
    arched("Exit arch",0,.04,9.80,2.84,3.53,.28,wood,True)
    finish("rosewatch_interior")

def stable():
    box("Cobble base",(0,-.11,0),(8.4,.27,5.3),ivory[0],.06)
    box("Stable back",(0,1.64,-2.3),(7.9,3.3,.24),plaster,.036)
    for side in (-1,1):
        box("Stable side",(side*3.84,1.64,0),(.23,3.25,4.52),plaster,.047)
        box("Manger",(side*2.52,.60,-1.72),(1.26,.68,.67),wood_light,.038)
        box("Hay",(side*2.52,.96,-1.73),(1.20,.18,.55),hay,.055)
    for x in (-3.76,-1.25,1.25,3.76):
        box("Oaken post",(x,1.62,2.18),(.25,3.25,.28),wood,.040)
    for z in (-2.28,2.20):
        box("Tie beam",(0,3.13,z),(8.0,.30,.19),wood,.025)
    for x in (-3,0,3):
        box("Wall joist",(x,1.70,-2.12),(.22,3.2,.09),wood,.016)
    gable("Stable roof",0,3.29,0,8.49,5.22,2.11)
    finish("royal_stable")

def pivot(name, loc):
    e=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(e)
    e.location=point(*loc)
    return e

def join_group(name, objects, parent=None):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.join()
    ob=objects[0]
    ob.name=name
    if parent:
        bpy.context.view_layer.update()
        old=ob.matrix_world.copy()
        ob.parent=parent
        ob.matrix_world=old
    return ob

def horse():
    # All body sections meet before remeshing. The separately animated limbs overlap at real joints.
    def stroke(label, rows, material, sides=14):
        return loft(label,rows,material,sides)

    core = [
        stroke("Ribcage and croup",[(0,1.28,-.97,.07,.13),(0,1.31,-.86,.27,.32),(0,1.31,-.64,.38,.41),
            (0,1.29,-.42,.36,.385),(0,1.26,-.13,.36,.405),(0,1.26,.12,.39,.43),
            (0,1.29,.38,.37,.45),(0,1.32,.60,.31,.40),(0,1.34,.76,.25,.30),(0,1.39,.87,.12,.19)],chestnut,32),
        stroke("Arched neck",[(0,1.27,.51,.27,.30),(0,1.51,.64,.28,.33),(0,1.70,.73,.245,.285),
            (0,1.88,.84,.206,.256),(0,2.035,.98,.17,.204),(0,2.13,1.105,.15,.143)],chestnut,28),
        stroke("Poll jaw and nasal bridge",[(0,2.105,1.02,.12,.139),(0,2.095,1.16,.177,.192),
            (0,2.035,1.30,.169,.171),(0,1.965,1.425,.132,.14),(0,1.865,1.55,.108,.11),
            (0,1.824,1.637,.117,.101),(0,1.803,1.702,.099,.078),(0,1.795,1.746,.069,.050)],chestnut,28)]
    for s in (-1,1):
        core += [ellipse("Masseter",(s*.124,2.005,1.219),(.069,.137,.145),chestnut,18),
                 ellipse("Shoulder",(s*.222,1.271,.455),(.155,.329,.243),chestnut,20),
                 ellipse("Haunch",(s*.220,1.265,-.61),(.177,.34,.265),chestnut,20)]
    skin=join_group("Chestnut continuous coat",core)
    def apply_modifier(ob, name, kind, **values):
        bpy.context.view_layer.objects.active=ob
        modifier=ob.modifiers.new(name,kind)
        for key,value in values.items():
            setattr(modifier,key,value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    apply_modifier(skin,"Continuous anatomy","REMESH",mode="VOXEL",voxel_size=.018,use_smooth_shade=True)
    apply_modifier(skin,"Soften muscle transitions","SMOOTH",factor=.69,iterations=5)
    apply_modifier(skin,"Game silhouette","DECIMATE",ratio=min(1,6000/max(1,len(skin.data.polygons)*2)))
    warm=chestnut.copy()
    warm.name="Chestnut coat · rubbed copper"
    bs=warm.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Roughness"].default_value=.60
    bs.inputs["Coat Weight"].default_value=.12
    attr=warm.node_tree.nodes.new("ShaderNodeVertexColor")
    attr.layer_name="Coat"
    warm.node_tree.links.new(attr.outputs["Color"],bs.inputs["Base Color"])
    skin.data.materials.clear()
    skin.data.materials.append(warm)
    paint=skin.data.color_attributes.new(name="Coat",type="BYTE_COLOR",domain="POINT")
    def blend(a,b,t):
        t=max(0,min(1,t))
        return tuple(x+(y-x)*t for x,y in zip(a,b))
    for v, dst in zip(skin.data.vertices,paint.data):
        x,by,y=v.co
        z=-by
        sheen=.5+.42*math.sin(4*z+.60)*math.cos(3*y-.7)+.08*math.sin(15*z+8*y)
        tone=blend((.47,.228,.145),(.688,.374,.215),sheen)
        tone=blend(tone,(.81,.547,.378),max(0,(1.22-y)*1.4))
        if z>1.15:
            tone=blend(tone,(.374,.239,.222),(z-1.46)*3.6)
            width=.049-.030*min(1,max(0,(z-1.26)*2.6))
            crest=2.25-(z-1.16)*.72
            blaze=max(0,min(1,(y-crest+.08)*17))*max(0,min(1,(width-abs(x+.012*math.sin(z*15)))*95))
            tone=blend(tone,(.94,.834,.682),blaze*.93)
        dst.color_srgb=(*tone,1)
    for f in skin.data.polygons: f.use_smooth=True
    # Bake the authored coat into portable glTF base color for the compatibility renderer and asset viewer.
    bpy.ops.object.select_all(action="DESELECT")
    skin.select_set(True)
    bpy.context.view_layer.objects.active=skin
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.024)
    bpy.ops.object.mode_set(mode="OBJECT")
    nodes=warm.node_tree.nodes
    links=warm.node_tree.links
    atlas=bpy.data.images.new("Chestnut coat and ivory blaze",width=512,height=512,alpha=False)
    texture=nodes.new("ShaderNodeTexImage")
    texture.image=atlas
    nodes.active=texture
    emit=nodes.new("ShaderNodeEmission")
    surface=nodes.get("Material Output").inputs["Surface"]
    links.new(attr.outputs["Color"],emit.inputs["Color"])
    links.new(emit.outputs[0],surface)
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.samples=1
    scene.cycles.device="CPU"
    bpy.ops.object.bake(type="EMIT",margin=7)
    atlas.pack()
    links.new(bs.outputs[0],surface)
    links.new(texture.outputs["Color"],bs.inputs["Base Color"])
    nodes.remove(emit)
    nodes.remove(attr)
    skin.data.color_attributes.remove(skin.data.color_attributes["Coat"])

    leather=mat("Oxblood saddle leather","724536",.49)
    hide=mat("Bridle leather","55332c",.52)
    forelock=mat("Mahogany mane highlights","6d4235",.63)
    pupil=mat("Amber brown iris","674633",.26)
    felt=mat("Cream saddle piping","e2c39a",.86)
    parts=[skin]
    # Lay each overlapping mane lock on the final remeshed crest and neck flank.
    coat_surface=BVHTree.FromPolygons([v.co for v in skin.data.vertices],[p.vertices[:] for p in skin.data.polygons])
    def crest(z):
        hit=coat_surface.ray_cast(point(0,3.1,z),point(0,-1,0))[0]
        return hit.z
    def flank(y,z):
        hit=coat_surface.ray_cast(point(-1,y,z),point(1,0,0))[0]
        return hit.x-.016 if hit else -.13
    for i in range(15):
        t=i/14
        z=1.155-.76*t
        y=crest(z)
        mid_z=z-.084
        tip_z=z-.155-.026*math.sin(i)
        mid_y=crest(mid_z)-.088
        tip_y=crest(tip_z)-.155-.043*math.sin(t*math.pi)
        rows=[(.018,y-.008,z+.035,.046,.041),(-.015,y+.049,z,.074,.056),
              (-.085,y+.010,z-.040,.075,.050),(flank(mid_y,mid_z),mid_y,mid_z,.053,.039),
              (flank(tip_y,tip_z),tip_y,tip_z,.008,.011)]
        parts.append(stroke("Swept mane",rows,forelock if i%5==1 else mane,14))
        if i%3==1:
            parts.append(stroke("Combed mane highlight",[(x-.019,h+.019,d+.008,.009,.011) for x,h,d,w,v in rows[1:]],forelock,8))
    for i in range(5):
        x=(i-2)*.037
        parts.append(stroke("Forelock",[(x,2.207,1.086,.037,.043),(x-.021,2.268,1.185,.048,.045),
            (x-.045,2.22,1.279,.043,.038),(x-.066,2.12+.021*i,1.34,.007,.011)],forelock if i==0 else mane,12))
    def pad(name, spans, matl):
        verts=[]
        faces=[]
        for z,width,base_y,drop,limit in spans:
            for j in range(19):
                ang=limit*(j-9)/9
                verts.append(point(width*math.sin(ang),base_y+drop*(math.cos(ang)-1),z))
        for i in range(len(spans)-1):
            for j in range(18):
                k=i*19+j
                faces.append((k,k+1,k+20,k+19))
        ob=mesh(name,verts,faces,matl,True)
        apply_modifier(ob,"Bound fabric edge","SOLIDIFY",thickness=.019)
        return ob
    pad_spans=[(-.54,.408,1.69,.36,1.10),(-.46,.428,1.72,.36,1.38),(-.24,.431,1.73,.37,1.43),
               (.05,.428,1.74,.38,1.43),(.25,.413,1.73,.36,1.37),(.32,.389,1.70,.34,1.12)]
    parts.append(pad("Merlot saddlecloth",pad_spans,wine))
    for side in (-1,1):
        for shift, width in [(0,.012),(.075,.006)]:
            line=[]
            for z,r,y,d,a in pad_spans:
                ang=a-shift
                line.append((side*(r+.008)*math.sin(ang),y+d*(math.cos(ang)-1)+.008,z,width,width))
            parts.append(stroke("Sewn blanket binding",line,felt,9))
    saddle_spans=[(-.41,.385,1.834,.27,.95),(-.33,.458,1.84,.35,1.12),(-.17,.462,1.787,.37,1.15),
                  (0,.460,1.785,.38,1.15),(.15,.445,1.827,.35,1.04),(.22,.37,1.826,.23,.87)]
    parts.append(pad("Contoured saddle",saddle_spans,leather))
    for z,r,y,d,a in [saddle_spans[0],saddle_spans[-1]]:
        rim=[]
        for j in range(13):
            angle=a*(j-6)/6
            rim.append((r*math.sin(angle),y+d*(math.cos(angle)-1)+.012,z,.014,.021))
        parts.append(stroke("Rolled leather at cantle and pommel",rim,leather,10))
    for side in (-1,1):
        s=side
        ear=stroke("Lance shaped ear",[(s*.109,2.15,1.081,.063,.049),(s*.129,2.24,1.065,.065,.047),
            (s*.164,2.35,1.056,.044,.032),(s*.174,2.425,1.074,.006,.010)],chestnut,16)
        inner=stroke("Ear velvet",[(s*.135,2.244,1.104,.031,.009),(s*.151,2.315,1.094,.030,.009),
            (s*.168,2.386,1.087,.006,.004)],coat_light,10)
        join_group("Ear leather",[ear,inner],pivot("EarL" if s<0 else "EarR",(s*.109,2.15,1.081)))
        parts += [ellipse("Almond eye",(s*.161,2.095,1.292),(.026,.037,.055),black,18),
                  ellipse("Iris",(s*.184,2.092,1.303),(.008,.024,.031),pupil,16),
                  ellipse("Pupil",(s*.19,2.093,1.307),(.005,.014,.020),black,12),
                  ellipse("Eye glint",(s*.193,2.108,1.321),(.006,.007,.006),fabric,10),
                  stroke("Upper lid",[(s*.147,2.094,1.35,.008,.010),(s*.173,2.128,1.307,.011,.011),
                         (s*.168,2.126,1.27,.014,.010),(s*.153,2.109,1.242,.005,.006)],hide,10),
                  ellipse("Velvet nostril",(s*.092,1.847,1.687),(.019,.018,.035),black,14)]
        for tag,rows in [
            ("Bridle cheek",[(s*.126,2.221,1.094),(s*.185,2.114,1.176),(s*.149,1.975,1.414),(s*.115,1.823,1.617)]),
            ("Stirrup strap",[(s*.27,1.68,.04),(s*.406,1.42,.025),(s*.427,1.05,.04)])]:
            parts.append(stroke(tag,[(*p,.021,.013) for p in rows],hide,10))
        for y,z,x in [(2.119,1.18,.19),(1.836,1.62,.119),(1.59,.04,.356)]:
            parts.append(ellipse("Brass bridle fitting",(s*x,y,z),(.012,.026,.024),gold,12))
        parts.append(stroke("Stirrup iron",[(s*.427,1.06,.04,.018,.018),(s*.436,.96,.117,.018,.018),
            (s*.435,.905,.112,.017,.017),(s*.435,.896,-.06,.019,.017),(s*.431,.946,-.06,.017,.017),
            (s*.427,1.06,.04,.016,.016)],gold,10))
    parts.append(stroke("Noseband",[(-.11,1.834,1.63,.012,.017),(-.092,1.884,1.635,.012,.018),
        (0,1.924,1.626,.013,.020),(.092,1.884,1.635,.012,.018),(.11,1.834,1.63,.012,.017)],hide,12))
    # A single rein loop drapes on the withers at rest and lifts into both hands when mounted.
    def rein_path(held):
        side=[(.124,1.839,1.62),(.195,1.764,1.36),(.276,1.686,1.07),(.303,1.681,.85)]
        if held:
            side += [(.33,1.78,.62),(.30,1.94,.33),(.270,2.022,.235),(.182,1.91,.175)]
            middle=(0,1.834,.149)
        else:
            side += [(.292,1.667,.62),(.228,1.743,.39),(.157,1.802,.24),(.092,1.819,.16)]
            middle=(0,1.82,.14)
        path=[(-x,y,z) for x,y,z in side]+[middle]+list(reversed(side))
        return [(*p,.012,.010) for p in path]
    reins=stroke("Reins",rein_path(False),hide,10)
    # Give the morphing leather tube a UV island for tangents in the game importer.
    bpy.ops.object.select_all(action="DESELECT")
    reins.select_set(True)
    bpy.context.view_layer.objects.active=reins
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    held_mesh=stroke("Reins lifting pattern",rein_path(True),hide,10)
    reins.shape_key_add(name="Resting")
    grasp=reins.shape_key_add(name="Held")
    for vertex,dest in zip(held_mesh.data.vertices,grasp.data): dest.co=vertex.co
    bpy.data.objects.remove(held_mesh,do_unlink=True)
    # Export the pigmented skin on its own so accessory geometry keeps its authored materials.
    join_group("Saddlery and mane",parts[1:])
    for x,z,name in [(-.235,.50,"ForeL"),(.235,.50,"ForeR"),(-.255,-.62,"HindL"),(.255,-.62,"HindR")]:
        hind=z<0
        rig=pivot(name,(x,1.29,z))
        knee=z-.16 if hind else z+.028
        heel=z-.085 if hind else z+.016
        upper=stroke("Hindquarter" if hind else "Forearm",[(x*.84,1.49,z,.065,.079),(x*.96,1.35,z,.117,.138),
            (x*1.06,1.18,z+.035,.128,.146),
            (x*1.14,.99,z+(.132 if hind else -.017),.095,.107),(x*1.18,.79,knee+.032,.073,.089),
            (x*1.19,.64,knee,.069,.074),(x*1.19,.595,knee,.048,.054)],chestnut,18)
        join_group(name+" upper",[upper],rig)
        lower=pivot(name+"Joint",(x*1.19,.64,knee))
        bpy.context.view_layer.update()
        matrix=lower.matrix_world.copy()
        lower.parent=rig
        lower.matrix_world=matrix
        shin=[stroke("Cannon and fetlock",[(x*1.19,.68,knee,.058,.062),(x*1.19,.58,knee,.055,.065),
              (x*1.20,.41,heel-.041,.041,.048),(x*1.21,.25,heel-.047,.046,.052),
              (x*1.21,.201,heel-.045,.060,.066),(x*1.21,.105,heel+.006,.052,.058)],coat_light if name in ("ForeL","HindR") else chestnut,16),
              stroke("Horn hoof",[(x*1.21,.016,heel+.047,.08,.101),(x*1.21,.035,heel+.047,.084,.103),
              (x*1.21,.099,heel+.027,.077,.085),(x*1.21,.145,heel+.003,.061,.067)],hooves,18)]
        join_group(name+" lower",shin,lower)
    tail=pivot("Tail",(0,1.53,-.82))
    switches=[]
    for i in range(8):
        a=i*math.tau/8
        x=.075*math.cos(a)
        dz=.056*math.sin(a)
        switches.append(stroke("Combed tail lock",[(x*.30,1.55,-.84,.065,.068),(x*.72,1.42,-1.027+dz,.086,.089),
            (x,1.15,-1.146+dz,.083,.081),(x*1.17+.028,.85,-1.191+dz,.070,.063),
            (x*1.06+.05,.59,-1.24+dz,.044,.051),(x+.075,.34+.10*math.sin(a),-1.32+dz,.009,.011)],
            forelock if i in (1,5) else mane,13))
    join_group("Tail switch",switches,tail)
    pivot("SaddleSeat",(0,1.796,-.09))
    finish("royal_horse",False)

def crown():
    loft("Circlet",[(0,.006,0,.126,.127),(0,.027,0,.145,.139),
        (0,.061,0,.151,.146),(0,.082,0,.141,.141)],gold,30,False)
    for i in range(9):
        t=math.tau*i/9
        x,z=.143*math.cos(t),.143*math.sin(t)
        h=.170 if i%3==0 else .132
        loft("Crown fleur",[(x,.05,z,.031,.028),(x*1.05,.094,z*1.05,.024,.024),
            (x*1.07,h-.024,z*1.07,.013,.015),(x*1.085,h,z*1.085,.004,.004)],gold,10)
        ellipse("Crown opal",(x*1.04,.069,z*1.04),(.020,.014,.020),glass[i%4],12)
    finish("royal_crown")


def mantle(name, cloth):
    # A wide shoulder yoke gathers into a tapered velvet train behind the shared rig.
    rows=[(1.42,.203,.115),(1.34,.236,.144),(1.19,.251,.165),(.94,.257,.185),(.69,.281,.202),(.44,.312,.205)]
    samples=24
    coords=[]
    for index,(y,rx,rz) in enumerate(rows):
        for k in range(samples+1):
            t=math.pi*.16+math.pi*1.68*k/samples
            folds=.022*math.sin(t*8.5+index*.27)*(index+1)/len(rows)
            coords.append(point(math.sin(t)*(rx+folds),y+.035*math.cos(t),math.cos(t)*(rz+folds)-.053))
    faces=[]
    for i in range(len(rows)-1):
        for j in range(samples):
            a=i*(samples+1)+j
            faces.append((a,a+1,a+samples+2,a+samples+1))
    cape=mesh(name,coords,faces,cloth,True)
    shell=cape.modifiers.new("Velvet facing","SOLIDIFY")
    shell.thickness=.011
    for j in (0,samples):
        seam=[rows[i][0] for i in range(len(rows))]
        for i in range(len(seam)-1):
            a=coords[i*(samples+1)+j]
            b=coords[(i+1)*(samples+1)+j]
            beam("Mantle piping",(a.x,a.z,-a.y),(b.x,b.z,-b.y),.027,gold)
    for side in (-1,1):
        ellipse("Mantle clasp",(side*.132,1.337,.117),(.045,.043,.017),gold,14)
        ellipse("Enamel badge",(side*.132,1.337,.131),(.023,.023,.008),glass[3],12)
    loft("Ceremonial chain",[(-.132,1.336,.12,.013,.012),(-.06,1.258,.151,.013,.012),
          (.06,1.258,.151,.013,.012),(.132,1.336,.12,.013,.012)],gold,12)
    finish(name)


def beard():
    warm=mat("Auburn beard highlights","886b50",.79)
    base=mat("Auburn beard","634a3b",.83)
    for side in (-1,1):
        loft("Whisker",[(0,-.006,.018,.013,.015),(side*.030,-.012,.023,.017,.021),
            (side*.060,-.013,.010,.013,.017),(side*.077,-.003,-.006,.005,.006)],warm,12)
        loft("Jawline curl",[(side*.078,-.007,-.038,.018,.027),(side*.065,-.073,-.008,.018,.027),
            (side*.045,-.119,.014,.020,.023),(side*.023,-.158,.021,.008,.011)],base,14)
    loft("Beard with pointed chin",[(0,-.040,.008,.071,.022),(0,-.078,.012,.071,.037),
        (0,-.119,.011,.054,.037),(0,-.158,.010,.030,.026),(0,-.186,.004,.008,.011)],base,21)
    for i in range(7):
        x=(i-3)*.016
        loft("Combed bead of hair",[(x,-.061,.038,.005,.005),(x*.76,-.111,.045,.004,.005),
            (x*.33,-.151,.040,.003,.004)],warm,9)
    finish("royal_beard")


def sword():
    # A double-edged ceremonial blade carries a narrow fuller and brass rose fittings.
    for sign in (-1,1):
        loft("Swept crossguard",[(0,.111,0,.045,.034),(sign*.064,.105,0,.042,.029),
              (sign*.128,.096,0,.032,.020),(sign*.172,.149,0,.021,.015),(sign*.190,.181,0,.008,.008)],gold,12)
        ellipse("Guard finial",(sign*.176,.163,0),(.018,.029,.022),gold,12)
    pale=mat("Honed blade","b3c6d4",.25,.72)
    steel=mat("Blue fuller","648092",.31,.60)
    oxblood=mat("Ox-blood grip","6c3e4e",.79)
    loft("Bright bevels",[(0,.13,0,.049,.015),(0,.31,0,.046,.012),(0,.67,0,.034,.009),
          (0,.93,0,.024,.006),(0,1.09,0,.001,.001)],pale,4,False)
    for side in (-1,1):
        loft("Forged fuller",[(0,.178,side*.012,.017,.003),(0,.37,side*.010,.014,.003),
             (0,.71,side*.008,.011,.003),(0,.85,side*.006,.004,.002)],steel,8)
        ellipse("Rose glaze",(0,.125,side*.035),(.031,.029,.010),glass[1],14)
    loft("Pinned leather grip",[(0,-.133,0,.033,.022),(0,-.102,0,.027,.021),(0,.060,0,.025,.020),(0,.101,0,.034,.024)],oxblood,16)
    for y in [-.112,-.078,-.044,-.010,.024,.058,.092]:
        loft("Inlaid wrap",[(0,y,0,.028,.022),(0,y+.008,0,.029,.023)],gold,16)
    ellipse("Hammered pommel",(0,-.162,0),(.044,.038,.031),gold,16)
    finish("royal_sword")


def gear():
    # A stylized court carbine with decorative fittings; its local forward is -Z.
    loft("Walnut stock",[(0,.0,.36,.055,.076),(0,.025,.272,.053,.077),(0,.06,.10,.042,.058),
        (0,.063,-.08,.042,.055),(0,.052,-.34,.029,.043),(0,.058,-.53,.026,.032)],wood_light,16)
    beam("Receiver",(0,.098,.19),(0,.098,-.19),.082,iron,8)
    beam("Dark barrel",(0,.106,.07),(0,.106,-.70),.053,iron,12)
    beam("Brass muzzle collar",(0,.106,-.647),(0,.106,-.707),.065,gold,12)
    for z in (-.22,-.47):
        beam("Brass barrel band",(0,.101,z),(0,.101,z-.037),.093,gold,10)
    box("Carbine grip",(0,-.057,.105),(.072,.21,.115),wood,.024)
    loft("Trigger guard",[(0,.013,.094,.014,.014),(0,-.064,.063,.014,.014),(0,-.073,-.067,.014,.014),(0,.013,-.094,.014,.014)],gold,10)
    box("Sighting blade",(0,.147,-.577),(.024,.050,.038),iron,.009)
    finish("royal_carbine")

def finish(name, combine=True):
    models=list(bpy.context.scene.objects)
    if combine:
        join_group(name,[o for o in models if o.type=="MESH"])
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH":
            continue
        if ob.data.validate(verbose=True):
            print("ASSET_MESH_SANITIZED", name, ob.data.name)
        if ob.data.validate(verbose=True):
            raise RuntimeError(f"Mesh remains invalid after validation: {name}/{ob.data.name}")
    bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),export_format="GLB",export_apply=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    if "regalia" in sys.argv:
        mantle("king_mantle",wine)
        mantle("queen_mantle",blue)
        beard()
    elif "estate" in sys.argv:
        estate()
    elif "room" in sys.argv:
        interior()
    elif "horse" in sys.argv:
        horse()
    elif "sword" in sys.argv:
        sword()
    elif "castle-doors" in sys.argv:
        estate()
        interior()
        door_leaf("royal_gate_leaf",1.38,3.57,True)
        door_leaf("royal_room_door",2.08,2.82,False)
    else:
        estate()
        interior()
        stable()
        horse()
        crown()
        gear()
        sword()
        door_leaf("royal_gate_leaf",1.38,3.57,True)
        door_leaf("royal_room_door",2.08,2.82,False)
    print("PRINCESS_ASSETS_OK")


if __name__ == "__main__":
    main()
