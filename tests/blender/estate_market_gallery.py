"""Stone market gallery and bell tower for the estate's illustrated harbor."""

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from estate_harbor_town import brass, clay, export, foliage, glass, iron, jade, lime, oak
from estate_harbor_town import roof, shade, stone, timber, window, window_box
import estate_craft as craft
from princess_estate import arched, beam, box, loft, mat, mesh, point


SPAN = 6.8
ARCH_PLANE = 2.5
PIERS = [-2*SPAN,-SPAN,0,SPAN,2*SPAN]
PIER_TOP = 2.71
CEILING = 5.28
banner = mat("Harbor teal banner","427b73",.93)
braid = mat("Woven warm flax","e0bd7d",.88)
canopy = mat("Sunlit ivy leaves","779947",.83)
banner.use_backface_culling = False
braid.use_backface_culling = False
canopy.use_backface_culling = False


def vault(x):
    """Jointed limestone jambs and voussoirs enclose a full-depth opening."""
    inner,outer=2.91,3.32
    rise,outer_rise=1.96,2.31
    for sector in range(16):
        a,b=(sector+.049)*math.pi/16,(sector+.951)*math.pi/16
        outline=[(x+inner*math.cos(t),PIER_TOP+rise*math.sin(t)) for t in (a,b)]
        outline.extend((x+outer*math.cos(t),PIER_TOP+outer_rise*math.sin(t)) for t in (b,a))
        hidden=ARCH_PLANE-.72
        front=ARCH_PLANE+.03+.037*math.sin(sector*2.71)
        verts=[point(px,py,pz) for pz in (hidden,front) for px,py in outline]
        mesh("Dressed limestone voussoir",verts,
             [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],
             stone[1+(sector%3)])
    for sector in range(16):
        a,b=sector*math.pi/16,(sector+1)*math.pi/16
        left,right=(x+outer*math.cos(t) for t in (a,b))
        ya,yb=(PIER_TOP+outer_rise*math.sin(t) for t in (a,b))
        mesh("Ashlar spandrel above the opening",[
            point(left,ya,ARCH_PLANE-.035),point(right,yb,ARCH_PLANE-.035),
            point(right,CEILING,ARCH_PLANE-.035),point(left,CEILING,ARCH_PLANE-.035)
        ],[(0,3,2,1)],stone[2])


def hanging_ivy(x,z,base,height,seed):
    rng=random.Random(seed)
    verts,faces,slots=[],[],[]
    for stem in range(10):
        root=x+rng.uniform(-.55,.55)
        length=height*rng.uniform(.47,1.05)
        for i in range(rng.randrange(13,24)):
            y=base-length*rng.random()
            mid=root+.22*math.sin(4.15*y+stem)+rng.uniform(-.31,.31)
            spread=rng.uniform(.048,.145)
            side=(-1 if i%2 else 1)
            proud=z+rng.uniform(.019,.138)
            start=len(verts)
            verts.extend(point(mid+u*spread*side,y+v*spread,proud+d*spread)
                         for u,v,d in ((-.64,0,0),(-.26,-.72,.09),(.64,-.61,.2),
                                       (.98,.20,0),(.35,.74,.04),(0.14,.03,.24)))
            faces.extend((start+j,start+(j+1)%5,start+5) for j in range(5))
            slots.extend([rng.randrange(3)]*5)
    patch=mesh("Individual ivy leaves on the facade",verts,faces,foliage[0],True)
    patch.data.materials.append(foliage[1])
    patch.data.materials.append(canopy)
    for face,slot in zip(patch.data.polygons,slots):
        face.material_index=slot


def cloth_flag(x,top,z,half,length,color,wind):
    def furl(u,v):
        dx=u*half*(1.0-.20*v)
        y=top-length*v-.27*v**4*(1.0-abs(u))
        return point(x+dx,y,z+math.sin(u*4.5+v*3.1)*wind*(.25+.75*v))
    verts=[furl(-1+j/5,i/10) for i in range(11) for j in range(11)]
    faces=[(i*11+j,i*11+j+1,(i+1)*11+j+1,(i+1)*11+j) for i in range(10) for j in range(10)]
    mesh("Furled woven guild banner",verts,faces,color,True)
    for side in (-1,1):
        verts=[furl(side*u,i/20) for i in range(21) for u in (.94,.99)]
        mesh("Woven banner edge binding",verts,[(2*i,2*i+1,2*i+3,2*i+2) for i in range(20)],braid,True)


def wall_roof(x,y,z,length,width,height,tiles=clay,tile_courses=None):
    before=set(bpy.context.scene.objects)
    roof(0,y,0,width,length,height,tiles,lime[0],tile_courses)
    orient=Matrix.Rotation(math.pi*.5,4,"Z")
    orient.translation=point(x,0,z)
    bpy.context.view_layer.update()
    for ob in bpy.context.scene.objects:
        if ob not in before:
            ob.matrix_world=orient @ ob.matrix_world


def gallery():
    width=28.08
    box("Stepped continuous arcade plinth",(0,.006,.31),(width,.38,5.55),stone[2],.050)
    box("Rounded threshold nosing",(0,.094,3.04),(width+.16,.17,.36),stone[1],.042)
    box("Solid rear store walls",(0,2.54,-2.37),(width,5.26,.71),stone[0],.045)
    for column in PIERS:
        box("Corbelled column foundation",(column,.30,ARCH_PLANE-.28),(.99,.37,1.2),stone[2],.049)
        for level in range(5):
            box("Tool cut pier block",(column,.65+level*.409,ARCH_PLANE-.31),
                (.81+(.034 if level%2 else 0),.402,.94),stone[(level+round(column*1.7))%len(stone)],.039)
        box("Moulded limestone capital",(column,2.62,ARCH_PLANE-.31),(.99,.28,1.15),stone[1],.037)
    for n in range(4):
        x=-1.5*SPAN+n*SPAN
        vault(x)
        door=x+(-.83 if n%2 else .85)
        box("Recessed merchant door",(door,1.53,-1.96),(1.72,2.62,.14),shade,.045)
        for plank in range(7):
            box("Dark boarded storefront door",(door+(plank-3)*.22,1.50,-1.86),(.214,2.54,.096),oak,.017)
        arched("Carved storefront surround",door,.22,-1.84,1.55,1.78,.20,stone[1],True)
        window(door+(2.09 if n%2 else -2.07),1.81,-1.95,1.37,1.43,False)
        for z in (-1.78,.61,1.98):
            timber("Carved gallery ceiling joist",(x-3.24,4.82,z),(x+3.24,4.82,z),.185,.33)
        if n%2==0:
            timber("Wrought banner rod",(x-.59,4.46,1.62),(x+.59,4.46,1.62),.071,.069,iron)
            cloth_flag(x,4.42,1.64,.53,1.85,banner,.10)
    box("Moulded fascia over the limestone arches",(0,5.18,ARCH_PLANE-.28),(width+.17,.48,1.24),stone[1],.046)
    box("Upper lime plaster hall",(0,6.54,-.29),(width-.21,2.68,4.39),lime[0],.057)
    for z in (-2.48,1.94):
        for x in PIERS:
            box("Timber upper floor upright",(x,6.55,z),(.19,2.70,.18),oak,.026)
        for y in (5.45,7.82):
            box("Storey tie beam",(0,y,z),(width,.195,.215),oak,.028)
    for i in range(4):
        x=(i-1.5)*SPAN
        window(x,6.65,1.979,1.19,1.46,i%2==0)
        window_box(x,5.72,2.24,1.59,141+i)
        for side in (-1,1):
            timber("Upper wall diagonal brace",(x+side*2.10,5.56,2.02),(x+side*3.17,7.67,2.02),.156,.143)
    wall_roof(0,7.90,-.28,width+.65,5.20,2.14)
    wall_roof(7.39,8.04,-.06,5.90,5.75,2.51)
    for i,x in enumerate((-12.7,-6.4,3.12,11.96)):
        hanging_ivy(x,2.81,5.49,2.65 if i%2 else 2.05,149+i*36)
    for x in (-10.2,-3.4,3.4,10.2):
        craft.awning(x,7.83,2.09,2.74)
        craft.dormer(x,8.39,1.66,1.84,1.57,craft.SEA)
    export("atlas_market_stone_gallery")


def tower_cap():
    rows=[(0,14.85,0,3.78),(0,15.10,0,3.51),(0,15.35,0,3.02),(0,15.91,0,2.14),
          (0,16.77,0,1.26),(0,17.62,0,.55),(0,18.04,0,.16)]
    verts=[point(x+i*r,y,z+j*r) for x,y,z,r in rows for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    for i in range(len(rows)-1):
        for j in range(4):
            mate=(j+1)%4
            a,b,c,d=(verts[n] for n in (i*4+j,i*4+mate,(i+1)*4+mate,(i+1)*4+j))
            for n in range(3):
                t,s=n/3,(n+1)/3
                lo=a.lerp(d,t); hi=b.lerp(c,t)
                up_a=a.lerp(d,s); up_b=b.lerp(c,s)
                for k in range(10):
                    u,v=(k+.018)/10,(k+.988)/10
                    rim=point(0,.055 if n%2 else .014,0)
                    mesh("Lapped roof tiles on the copper bell tower",[
                        lo.lerp(hi,u)+rim,lo.lerp(hi,v)+rim,
                        up_a.lerp(up_b,v),up_a.lerp(up_b,u)
                    ],[(3,2,1,0)],craft.SEA[(i+n+k)%len(craft.SEA)])


def tower():
    box("Solid limestone bell tower shaft",(0,4.90,0),(6.35,10.36,6.35),stone[1],.072)
    for y in (.48,4.74,9.91,10.22,14.72):
        box("Tower belt cornice",(0,y,0),(6.68,.29,6.68),stone[2],.046)
    # Four independent dials; keep the bell and the open bays above them.
    before=set(bpy.context.scene.objects)
    window(0,4.00,3.196,1.08,1.26,False)
    for depth,radius,paint in ((3.235,2.04,oak),(3.316,1.925,craft.gold),
                               (3.368,1.732,craft.SEA[0]),(3.421,1.42,craft.PANE)):
        beam("Clock bezel",(0,7.25,depth-.081),(0,7.25,depth),radius*2,paint,48)
    for i in range(12):
        angle=math.tau*i/12
        def dial(r,z):
            return (math.sin(angle)*r,7.25+math.cos(angle)*r,z)
        beam("Brass hour index",dial(1.46,3.40),dial(1.71,3.40),.12,craft.gold,6)
    for tip in ((-1.02,7.91,3.48),(.76,7.78,3.48)):
        beam("Enamel clock hand",(0,7.25,3.48),tip,.118,craft.DARK)
    beam("Gilt boss",(0,7.25,3.41),(0,7.25,3.59),.31,craft.gold,12)
    details=set(bpy.context.scene.objects)-before
    bpy.context.view_layer.update()
    for ob in sorted(details,key=lambda item:item.name):
        for angle in (math.pi*.5,math.pi,-math.pi*.5):
            clone=ob.copy()
            bpy.context.collection.objects.link(clone)
            clone.matrix_world=Matrix.Rotation(angle,4,"Z") @ ob.matrix_world
    craft.finial(0,18.56,0,1.53)
    for x in (-2.61,2.61):
        for z in (-2.61,2.61):
            box("Free-standing belfry pier",(x,12.51,z),(.83,4.73,.83),stone[1],.063)
            box("Belfry abacus",(x,14.54,z),(1.05,.21,1.05),stone[2],.044)
        timber("Belfry timber diagonal",(x,12.13,2.56),(x*.60,14.59,2.56),.24,.20)
    for z in (-2.65,2.65):
        arched("Open upper belfry arch",0,10.22,z,4.51,2.00,.37,stone[2],True)
        timber("Bell support cross beam",(-2.55,14.36,z*.57),(2.55,14.36,z*.57),.22,.43)
    loft("Cast bronze market bell",[(0,11.17,0,1.03,1.01),(0,11.34,0,.98,.97),(0,11.72,0,.75,.74),
         (0,12.21,0,.64,.64),(0,12.55,0,.553,.553),(0,12.73,0,.37,.36)],brass,28)
    timber("Bell hanger",(0,12.73,0),(0,14.35,0),.18,.18,iron)
    tower_cap()
    loft("Bronze tower finial",[(0,17.94,0,.19,.19),(0,18.28,0,.13,.13),
                               (0,18.52,0,.035,.035),(0,18.82,0,.018,.018)],brass,11)
    for x,z in ((-3.46,2.85),(3.46,2.85)):
        timber("Bell tower banner rod",(x*.78,14.30,z),(x*1.20,14.30,z),.094,.085,iron)
        cloth_flag(x,14.21,z+.048,.76,3.39,jade if x<0 else banner,.28)
    export("atlas_market_bell_tower")


def lantern():
    gold_glass=mat("Honey lantern glass","e7b664",.30,.02,.07)
    for y in (-.11,-.23):
        loft("Forged suspension link",[(0,y+.068,0,.024,.025),(0,y,0,.079,.065),
             (0,y-.068,0,.025,.025)],iron,8)
    loft("Copper canopy on the hanging light",[(0,-.29,0,.054,.054),(0,-.36,0,.135,.135),
         (0,-.43,0,.231,.231),(0,-.454,0,.233,.233)],brass,8,False)
    loft("Amber glazing",[(0,-.74,0,.137,.137),(0,-.464,0,.179,.179)],gold_glass,8,False)
    loft("Pressed copper foot",[(0,-.812,0,.061,.061),(0,-.783,0,.137,.137),
         (0,-.752,0,.155,.155),(0,-.724,0,.152,.152)],brass,8,False)
    for i in range(8):
        angle=i*math.pi*.25
        x,z=math.cos(angle),math.sin(angle)
        timber("Lantern bead mullion",(x*.143,-.735,z*.143),(x*.185,-.456,z*.185),.029,.026,iron)
    export("atlas_market_hanging_lantern")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    gallery()
    tower()
    lantern()
