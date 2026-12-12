"""Original lakeside roof promenade and open reading court."""

import math
import random
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from estate_garden_workshops import garden_stone, plants, pot
from estate_harbor_town import brass, cedar, export, glass, iron, lime, oak, roof, shade, stone
from estate_harbor_town import timber, window, window_box
from estate_lakefront import oak as bake_oak
from estate_market_gallery import cloth_flag, hanging_ivy, wall_roof
from estate_old_town import masonry_ring
import estate_craft as craft
from princess_estate import arched, beam, box, loft, mat, mesh, point


chalk = [mat("Canal limestone reading court "+tone,tone,.89)
         for tone in ("c5bfa6","d3cbb3","b4b2a6","c9c1a9")]
blue_tile = [mat("Glazed blue promenade tiles "+tone,tone,.64)
             for tone in ("365b84","50759b","6685a2","3d628a")]
indigo = mat("Indigo pennant woven cloth","416a94",.92)
cushion = mat("Faded reading bench linen","7193b3",.91)
book_paints = [mat("Linen book binding "+tone,tone,.82)
               for tone in ("765444","b0925f","4d6977","799298","8c6956","a08777","53493e")]
paper = mat("Pages with darkened edges","c3b292",.92)
leaded = mat("Green-blue cloister glass","6799ae",.39,.04,.09)
indigo.use_backface_culling = False


def blue_house():
    width,depth=7.2,5.62
    box("Low house with a buried limestone foundation",(0,.98,0),(width,2.78,depth),chalk[2],.057)
    box("Pale infill above the stone foundation",(0,1.96,0),(width+.06,1.33,depth+.05),lime[0],.035)
    for side in (-1,1):
        z=side*(depth*.5+.039)
        for x in (-3.52,0,3.52):
            box("Warm oak wall upright",(x,1.52,z),(.157,2.82,.153),oak,.021)
        for y in (.59,2.49):
            box("Oak wall beam",(0,y,z),(width+.10,.198,.186),cedar,.027)
        if side>0:
            window(-1.86,1.46,z+.088,1.12,1.31,False)
            window(1.94,1.46,z+.088,1.13,1.31)
            window_box(1.94,.69,z+.22,1.46,1837)
            box("Timber door lower leaf",(0,1.0,z+.106),(1.02,2.04,.174),oak,.03)
            for x in (-3.46,3.46):
                timber("Jointed corner brace",(x,.70,z+.09),(x*.78,2.45,z+.09),.16,.158,oak)
    roof(0,2.55,0,width+.56,depth+.76,1.63,blue_tile,chalk[0])
    box("One flue above the slate roof",(-1.89,3.39,-.93),(.66,1.99,.81),chalk[2],.041)
    box("Split limestone chimney cap",(-1.89,4.39,-.93),(.90,.20,.98),chalk[0],.04)
    roofed_dormer()
    hanging_ivy(3.31,2.97,2.52,1.42,823)
    export("atlas_rooftop_blue_house")


def roofed_dormer():
    center=(1.53,1.88)
    box("Projecting ridge dormer",(center[0],2.93,center[1]),(1.94,1.30,1.82),lime[0],.045)
    window(center[0],2.89,center[1]+.91,.97,1.02,False)
    roof(center[0],3.41,center[1],2.25,2.14,.85,blue_tile)
    window_box(center[0],2.35,center[1]+1.02,1.20,21)


def terrace_house():
    width,depth=7.64,6.12
    box("Limestone street-storey below the terrace",(0,2.02,0),(width,4.55,depth),chalk[2],.071)
    box("Cream plaster behind the upper oak frames",(0,5.73,0),(width+.11,3.14,depth+.11),lime[0],.058)
    for end in (-1,1):
        front=end*3.16
        for x in (-3.74,0,3.74):
            box("Oiled oak uprights along the terrace frontage",(x,5.74,front),(.21,3.04,.22),oak,.024)
        for y in (4.22,6.12,7.29):
            box("Upper-storey pale timber sill",(0,y,front),(width+.28,.24,.24),cedar,.035)
        for x in (-3.51,3.51):
            timber("Angled gable underbrace",(x,4.36,front),(x*.70,6.00,front),.18,.15,oak)
    for x in (-1.84,1.93):
        window(x,5.87,3.23,1.19,1.40)
        window_box(x,5.06,3.44,1.56,114+round(x*37))
        arched("Lower window from the street below",x,1.05,3.13,1.11,1.45,.18,glass)
    wall_roof(0,7.34,0,width+.89,depth+.96,1.96,blue_tile)
    hanging_ivy(3.36,3.39,6.66,2.52,118)
    hanging_ivy(-3.62,3.40,7.28,3.63,793)
    pot(3.18,3.78,.45,.64,1674)
    export("atlas_rooftop_terrace_house")


def roof_foundation():
    box("Limestone connected lower dwelling",(0,1.65,0),(9.8,3.66,5.78),chalk[2],.062)
    box("Terrace stone string course",(0,3.31,0),(10.01,.46,6.03),chalk[1],.057)
    for sign in (-1,1):
        at=sign*2.90
        for i in range(5):
            x=(-4.69+i*2.34)
            box("Building footing between the window bays",(x,.194,at),(.88,.39,.21),chalk[i%4],.031)
        if sign>0:
            for x in (-3.18,3.18):
                arched("Lower house leaded sash",x,.74,at+.09,1.09,1.39,.19,glass)
                window_box(x,.61,at+.26,1.35,round(715+x*47))
            arched("Recessed passage door",0,.07,at+.08,1.57,1.92,.24,shade)
            for i in range(6):
                box("Set-back arched doorway planks",((i-2.5)*.22,1.08,at+.19),
                    (.20,2.02,.09),oak,.014)
            hanging_ivy(4.33,at+.13,3.33,2.31,518)
    for x in (-3.18,3.18):
        craft.awning(x,2.89,3.09,2.32)
        craft.pendant(x*.68,2.15,3.31)
    export("atlas_rooftop_lower_houses")


def parapet():
    length=3.6
    for side in (-1,1):
        x=side*1.74
        box("Parapet dressed jamb",(x,.44,0),(.35,.88,.46),chalk[side+1],.038)
        box("Parapet moulded base",(x,.105,0),(.43,.22,.51),chalk[2],.037)
    for i in (-1,0,1):
        for j in range(9):
            a,b=(j+.027)*math.pi/9,(j+.973)*math.pi/9
            section=[(i*1.16+r*math.cos(t),.24+r*math.sin(t))
                     for r,t in ((.385,a),(.385,b),(.535,b),(.535,a))]
            verts=[point(x,y,z) for z in (-.23,.23) for x,y in section]
            mesh("Small load-bearing arch block",verts,
                 [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],chalk[j%4])
        if i<1:
            box("Pier between small arches",(i*1.16+.58,.266,0),(.33,.54,.48),chalk[0],.024)
    box("Pale limestone arch cap",(0,.835,0),(length,.244,.51),chalk[1],.046)
    export("atlas_rooftop_arched_rail")


def belfry():
    count=8
    radius=2.31
    for j in range(count):
        a=math.tau*j/count+math.pi/8
        b=a+math.tau/count
        x,z=math.cos(a)*radius,math.sin(a)*radius
        nx,nz=math.cos(b)*radius,math.sin(b)*radius
        box("Open belfry stepped pier base",(x,.20,z),(.69,.38,.70),chalk[1],.047)
        loft("Eight-sided dressed stone belfry pier",[(x,.37,z,.34,.33),(x,.59,z,.26,.25),
             (x,3.11,z,.23,.24),(x,3.33,z,.36,.34)],chalk[j%4],8,False)
        timber("Grouped belfry oak post",(x,3.29,z),(x,4.32,z),.32,.31,oak)
        timber("Belfry eave ring beam",(x,4.25,z),(nx,4.25,nz),.25,.30,cedar)
        for side in (0,1):
            t=.43 if side==0 else .57
            w,h=x+(nx-x)*t,z+(nz-z)*t
            s,q=(x,z) if side==0 else (nx,nz)
            timber("Paired curved belfry braces",(s,2.93,q),(w,4.08,h),.185,.203,oak)
    profile=((2.87,4.26),(2.82,4.52),(2.56,4.91),(2.18,5.31),(1.67,5.75),
             (1.17,6.20),(.61,6.50),(.12,6.71))
    loft("Continuous curved roof below the glazed shingles",
         [(0,y-.035,0,r*.996,r*.996) for r,y in profile],blue_tile[0],48)
    for j in range(len(profile)-1):
        r,y=profile[j]
        rr,yy=profile[j+1]
        for i in range(32):
            a,b=(i+.029)*math.tau/32,(i+.979)*math.tau/32
            lofted=[point(math.cos(t)*span,level,math.sin(t)*span)
                    for t,span,level in ((a,r,y),(b,r,y),(b,rr,yy),(a,rr,yy))]
            mesh("Lapped blue dome shingle",lofted,[(3,2,1,0)],blue_tile[(i+j*2)%4],True)
        if j>0:
            for i in range(8):
                angle=i*math.tau/8
                beam("Raised blue seam over the dome",(math.cos(angle)*r,y,math.sin(angle)*r),
                     (math.cos(angle)*rr,yy,math.sin(angle)*rr),.084,blue_tile[1],6)
    loft("Casting of the bell on the upper terrace",[(0,2.27,0,.80,.80),(0,2.46,0,.76,.76),
         (0,2.70,0,.61,.61),(0,3.17,0,.45,.45),(0,3.43,0,.40,.40),(0,3.58,0,.22,.22)],brass,28)
    beam("Belfry bronze hanger",(0,3.47,0),(0,4.23,0),.096,iron)
    beam("Pinnacle flagstaff",(0,6.63,0),(0,7.35,0),.095,brass,12)
    cloth_flag(-.89,7.11,0,.83,.75,indigo,.148)
    export("atlas_rooftop_blue_belfry")


def stone_column(x,z):
    box("Reading arcade square foot",(x,.14,z),(.82,.28,.81),chalk[1],.048)
    box("Pale limestone porch lower pillar",(x,1.08,z),(.59,1.80,.60),chalk[0],.057)
    box("Chiselled capital over dressed stone",(x,2.01,z),(.73,.20,.74),chalk[1],.041)
    box("Oaken arcade upper upright",(x,2.76,z),(.267,1.49,.30),oak,.035)


def bench(x,z,length):
    for side in (-1,1):
        box("Stone bench supports",(x+side*length*.39,.19,z),(.38,.38,.46),chalk[2],.046)
    box("Oiled reading bench",(x,.44,z),(length,.14,.62),cedar,.037)
    box("Padded linen bench seat",(x,.575,z+.025),(length-.19,.154,.55),cushion,.053)
    box("Low back rail",(x,.76,z-.27),(length,.25,.10),oak,.025)


def pointed_light(x,y,z):
    arched("Cut stone surround of the pointed casement",x,y,z,1.48,1.46,.155,shade,True)
    vertices=[point(x+dx,y+dy,z+.092) for dx,dy in
              ((-.61,0),(.61,0),(.61,1.33),(.44,1.62),(0,2.02),(-.44,1.62),(-.61,1.33))]
    mesh("Blue-green leaded cloister glazing",vertices,[(6,5,4,3,2,1,0)],leaded)
    box("Upright stone window mullion",(x,y+.96,z+.139),(.061,1.91,.075),chalk[1],.015)
    for side in (-1,1):
        timber("Glazing lead tracery",(x+side*.58,y+1.18,z+.143),
               (x,y+1.84,z+.144),.053,.045,oak)
    for h in (.63,1.29):
        box("Dark window cross light",(x,y+h,z+.138),(1.25,.046,.054),oak,.007)


def cloister_wing():
    width=13.52
    box("Continuous limestone cloister wall",(0,1.98,-1.61),(width,4.08,.47),chalk[0],.054)
    for x in (-6.41,-2.14,2.14,6.41):
        stone_column(x,1.45)
        for side in (-1,1):
            xx=x+side*.83
            if abs(xx)<6.67:
                timber("Braced timber arcade knee",(x,2.50,1.45),(xx,3.53,1.45),.184,.245,cedar)
    for i,x in enumerate((-4.27,0.,4.27)):
        pointed_light(x,.78,-1.337)
        bench(x,-.91,2.92)
        hanging_ivy(x-1.57,1.52,3.59,2.57 if i%2 else 1.67,250+i*67)
    for i in range(21):
        x=(i-10)*.632
        timber("Visible cloister roof rafter",(x,3.89,-1.81),(x,3.87,1.97),.115,.198,oak)
    box("Reading arcade main beam",(0,3.67,1.44),(width,.255,.274),cedar,.034)
    wall_roof(0,4.04,0,width+.32,4.15,1.33,blue_tile)
    export("atlas_reading_court_wing")


def shelves(x,y,z):
    rng=random.Random(21895)
    box("Back of the recessed bookcase",(x,y+1.10,z),(4.54,2.16,.17),shade,.023)
    for side in (-1,1):
        box("Fitted tall bookcase upright",(x+side*2.27,y+1.12,z+.36),(.123,2.27,.68),oak,.021)
    for row in range(4):
        height=y+.07+row*.56
        box("Full depth oak shelf",(x,height,z+.31),(4.57,.104,.62),cedar,.021)
        book_x=x-2.17
        while book_x<x+2.15:
            size=rng.uniform(.10,.29)
            if rng.random()<.12:
                book_x+=size
                continue
            tall=rng.uniform(.24,.48)
            where=(book_x+size*.48,height+.05+tall*.5,z+rng.uniform(.204,.382))
            book=box("Dyed cloth book cover",where,(size,tall,.34),rng.choice(book_paints),.013)
            book.rotation_euler.y=rng.uniform(-.072,.073)
            box("Gilt library book spine stripe",(where[0],where[1]-.037,where[2]+.174),
                (size*.79,.021,.008),paper,.002)
            book_x+=size+.027
    loft("Turned brass bookmark weight",[(x+1.48,y+1.76,z+.51,.17,.17),
         (x+1.48,y+1.97,z+.51,.080,.08),(x+1.48,y+2.27,z+.51,.11,.11)],brass,10)


def reading_apse():
    width=17.3
    box("Ashlar wall behind the reading recess",(0,2.1,-2.16),(width,4.25,.48),chalk[2],.063)
    # The rear pointed windows and book niche share the same outer wall.
    for side in (-1,1):
        box("Window wall of reading apse",(side*5.72,2.08,-1.48),(5.90,4.19,1.12),chalk[0],.047)
        pointed_light(side*5.45,.82,-.891)
        bench(side*5.45,-.47,3.10)
        box("Splayed reading recess jamb",(side*2.63,1.32,-.59),(.55,2.64,.81),chalk[2],.044)
        hanging_ivy(side*3.65,-.78,4.26,2.66,763+side*37)
        pot(side*4.42,.53,.34,.49,172+side)
    masonry_ring(0,-.14,2.53,2.34,1.31,.33,.86,4.40)
    shelves(0,.45,-1.79)
    box("Dressed raised stone sill across the book recess",(0,.293,-.67),(5.02,.58,1.19),chalk[1],.043)
    for i in range(24):
        x=(i-11.5)*.714
        timber("Back arcade timber eave bracket",(x,4.31,-1.91),(x,4.30,1.57),.139,.207,oak)
    wall_roof(0,4.46,-.57,width+.47,4.47,1.48,blue_tile)
    box("Orrery platform",(0,5.99,-.57),(2.48,.21,2.18),oak)
    craft.armillary(0,6.08,-.57,1.56)
    export("atlas_reading_court_book_wall")


def tree_basin():
    for j in range(18):
        a,b=[math.tau*(j+t)/18 for t in (.017,.983)]
        verts=[point(math.cos(t)*r,y,math.sin(t)*r) for y in (-.11,.37) for
               t,r in ((a,1.78),(b,1.78),(b,2.09),(a,2.09))]
        mesh("Radiused limestone tree planter segment",verts,
             [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],garden_stone[j%4])
    loft("Dark loam in the shaded planter",[(0,.16,0,1.96,1.96),(0,.285,0,1.94,1.94)],shade,40)
    for j in range(14):
        a=j*math.tau/14
        plants(math.cos(a)*1.47,.31,math.sin(a)*1.47,13,(.54,.48,1.0),125+j*74,
               (3,4,5,6) if j%3 else (6,6,7))
    export("atlas_reading_court_tree_basin")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    blue_house()
    terrace_house()
    roof_foundation()
    parapet()
    belfry()
    cloister_wing()
    reading_apse()
    tree_basin()
    bake_oak("atlas_reading_court_shade_oak",True)
