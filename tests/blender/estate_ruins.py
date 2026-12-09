"""Original limestone heritage assets for the estate's eastern plateau."""

from math import cos, pi, sin, tau
from pathlib import Path
import random
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import box, finish, loft, mat, mesh, point

RNG = random.Random(687531)
LIME = [mat("Weathered ruin limestone %d" % i,tint,.86) for i,tint in enumerate(
    ("a6aaa0","b6b2a0","959e95","b3ae9e","a4ad9f"))]
TRIM = mat("Worn cut limestone", "bdb5a2", .89)
BEAM = mat("Sun-bleached limestone", "b7af99", .88)


def block(name, x, y, z, length, height, depth, tone=None, bevel=.048):
    piece=box(name,(x,y,z),(length,height,depth),tone or RNG.choice(LIME),bevel)
    piece.rotation_euler.z=RNG.uniform(-.013,.013)
    return piece


def course(name, start, end, height, z, interval=1.13, thickness=.62, tall=.33):
    count=max(1,round((end-start)/interval))
    width=(end-start)/count
    for j in range(count):
        pos=start+width*(j+.5)
        block(name,pos,height+RNG.uniform(-.018,.018),z,width-RNG.uniform(.018,.065),tall,
              thickness+RNG.uniform(-.041,.068))


def wedge(name, corners, half_depth, z, paint):
    verts=[point(x,y,z+side*half_depth) for side in (-1,1) for x,y in corners]
    return mesh(name,verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],paint)


def arch(name, x, spring, z, radius, thickness, depth, start=0., end=pi, stones=17):
    for j in range(stones):
        a=start+(end-start)*j/stones+.0027
        b=start+(end-start)*(j+1)/stones-.0027
        crown=thickness*(1.14 if j==stones//2 else 1.+RNG.uniform(-.025,.025))
        corners=[(x+cos(angle)*r,spring+sin(angle)*r) for angle,r in
                 [(a,radius),(b,radius),(b,radius+crown),(a,radius+crown)]]
        wedge(name,corners,depth*.5,z,TRIM if j==stones//2 else RNG.choice(LIME))


def pier(x,z,height,width,depth):
    block("Deep squared foundation",x,.19,z,width+1.01,.38,depth+1.04,TRIM,.085)
    block("Scored foundation molding",x,.48,z,width+.61,.24,depth+.66,TRIM,.058)
    courses=max(2,round((height-.60)/.41))
    dy=(height-.60)/courses
    for j in range(courses):
        y=.60+(j+.5)*dy
        across=RNG.uniform(.96,1.03)
        block("Staggered pier ashlar",x,y,z,width*across,dy-.017,depth)
        if j%3==0:
            block("Exposed tie stone",x,y,z+depth*.51,width*.77,dy*.23,.105,TRIM,.018)


def aqueduct():
    bay=10.9
    spring=5.15
    radius=4.31
    top=10.54
    for x in (-bay*1.5,-bay*.5,bay*.5,bay*1.5):
        pier(x,0,spring,2.13,2.67)
        block("Deep spring molding",x,spring-.09,0,2.54,.34,2.99,TRIM,.07)
    for x in (-bay,0,bay):
        arch("Hydraulic voussoir",x,spring,0,radius,.67,2.50,stones=21)
        for j in range(7):
            y=spring+.34*(j+.5)
            cut=(max(0.0,(radius+.67)**2-(y-spring-.19)**2))**.5
            for side in (-1,1):
                a=x+side*cut
                b=x+side*(bay*.5+.91)
                if abs(b-a)>.18: course("Lower spandrel block",min(a,b),max(a,b),y,0,1.09,2.26,.33)
        for j in range(7,15):
            y=spring+.34*(j+.5)
            cut=(max(0.0,(radius+.67)**2-(y-spring-.19)**2))**.5
            if cut>.18:
                for side in (-1,1):
                    a=x+side*cut
                    b=x+side*(bay*.5)
                    if abs(b-a)>.18: course("Upper spandrel block",min(a,b),max(a,b),y,0,1.15,2.31,.33)
            else:
                course("Stacked crown ashlar",x-bay*.5,x+bay*.5,y,0,1.27,2.37,.33)
    ext=bay*1.5+1.25
    course("Projecting drain cornice",-ext,ext,top,0,1.45,2.93,.38)
    course("Upper trough bed",-ext,ext,top+.26,0,1.6,1.25,.23)
    for side in (-1,1):
        course("Weathered trough lip",-ext,ext,top+.47,side*1.15,1.22,.56,.41)
        for i in range(13):
            x=-ext+1.16+i*2.72
            if i in (1,5,8) and side<0: continue
            block("Edge coping",x,top+.74,side*1.14,2.11,.16,.65,TRIM)
    finish("atlas_ruin_three_arches")


def cloister():
    for x,length in [(-2.86,3.68),(2.86,3.54)]:
        pier(x,0,length,1.02,1.04)
        block("Arcade sill",x,3.25,0,1.48,.23,1.34,TRIM)
    arch("Cloister archivolt",0,3.05,0,2.34,.61,1.08,stones=15)
    for j,(x,h) in enumerate([(-3.02,3.84),(-2.95,4.21),(-2.63,4.60),(2.73,3.84),(3.15,4.17)]):
        block("Broken arcade shoulder",x,h,0,1.02+.08*j,.34,1.05)
    for x in (-3.0,-2.30,2.97):
        block("Sheared top course",x,5.85-.63*abs(x/3),0,.67,.39,1.18,TRIM)
    finish("atlas_ruin_cloister")


def radial_block(name, a, b, y0, y1, inside, outside, paint):
    points=[point(cos(angle)*radius,y,sin(angle)*radius) for y in (y0,y1)
            for angle,radius in [(a,inside),(b,inside),(b,outside),(a,outside)]]
    return mesh(name,points,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],paint)


def tower():
    rings=23
    outside=4.77
    for row in range(rings):
        y=.12+row*.311
        count=34
        cuts=[i*tau/count+(row%2)*tau/count*.51 for i in range(count+1)]
        for index,(a,b) in enumerate(zip(cuts,cuts[1:])):
            center=(a+b)*.5
            if row>15+int(3*sin(center*1.7)+2*cos(center*3.1)): continue
            spring=2.65
            radius=1.89
            opening=radius if y<spring else max(0.,radius**2-(y-spring)**2)**.5
            if y<spring+radius and abs(cos(center))*outside<opening+.23 and abs(sin(center))>.80: continue
            outer=outside+RNG.uniform(-.06,.08)+(.16 if row in (1,2,14) else 0.)
            radial_block("Curved tower ashlar",a+.003,b-.003,y,y+.292,3.81,outer,RNG.choice(LIME))
    for side in (-1.,1.):
        arch("Door arch ashlar",0,2.50,side*4.15,1.86,.46,.94,stones=14)
        for x in (-2.16,2.16):
            block("Round tower threshold jamb",x,1.12,side*4.12,.49,2.29,1.10,TRIM)
        block("Broad worn threshold",0,.022,side*4.01,3.42,.31,1.41,TRIM)
    finish("atlas_ruin_round_tower")


def split_rock(name,x,y,z,rx,ry,rz,seed):
    rng=random.Random(seed)
    top=[(1.0,-.47,.91),(.87,.39,.94),(.35,.56,1.0),(-.71,.42,.83),
         (-1.02,-.12,.73),(-.67,-.57,.87),(.13,-.66,.83)]
    verts=[]
    for row in range(4):
        h=(-1.,-.73,.68,1.)[row]
        taper=(.83,1.,.93,.76)[row]
        for dx,dz,l in top:
            verts.append(point(x+rx*(dx*taper+.17*h+rng.uniform(-.09,.09)),y+ry*(h+rng.uniform(-.12,.12)),z+rz*dz*taper*l))
    count=len(top)
    faces=[tuple(reversed(range(count)))]
    for row in range(3):
        for i in range(count):
            j=(i+1)%count
            faces.append((row*count+i,row*count+j,(row+1)*count+j,(row+1)*count+i))
    faces.append(tuple(range(3*count,4*count)))
    mesh(name,verts,faces,RNG.choice(LIME))


def landmarks():
    split_rock("Asymmetric eastern upright",4.47,2.86,.02,1.24,3.02,2.61,101)
    split_rock("Weathered western upright",-4.55,2.63,-.05,1.34,2.83,2.53,102)
    split_rock("Long dressed lintel",0,5.92,0,5.72,.69,2.62,68)
    for side in (-1,1):
        block("Stone threshold pad",side*4.48,.14,.2,3.2,.32,3.87,TRIM)
    finish("atlas_ruin_gate")

    for y,r,h in [(.12,1.13,.24),(.31,.91,.15),(.50,.77,.23)]:
        loft("Eroded column plinth",[(0,y-h*.5,0,r,r),(0,y+h*.5,0,r*.92,r*.92)],TRIM,12,False)
    for j in range(4):
        y=.62+.34*j
        r=.67-j*.036
        loft("Fractured column drum",[(j*.032,y,0,r,r),(j*.049,y+.315,.018,r*.98,r*.97)],RNG.choice(LIME),11,False)
    split_rock("Broken drum crown",.123,1.92,-.07,.65,.25,1.21,12)
    finish("atlas_ruin_stump")

    split_rock("Standing weathered fieldstone",.0,2.55,0,1.08,2.67,1.78,887)
    split_rock("Sloping stone shoulder",-.29,1.27,-.61,.66,1.48,1.22,62)
    finish("atlas_ruin_monolith")

    pier(-4.34,0,4.72,1.67,2.41)
    arch("Broken bridge vault",0,4.28,0,3.57,.59,2.21,pi*.37,pi,12)
    course("Ruined parapet foot",-5.59,-.10,8.53,0,.96,2.61,.39)
    course("Crumbled bridge parapet",-5.33,-1.51,8.99,-1.06,1.10,.38,.62)
    for x,y in [(-3.92,5.09),(-3.64,5.47),(-3.45,5.91),(-3.24,6.33)]:
        block("Surviving abutment",x,y,0,2.30,.415,2.33)
    finish("atlas_ruin_cracked_span")

    arch("Fractured open stone ring",0,3.29,0,3.14,.73,.96,0.,pi*.41,8)
    arch("Fractured open stone ring",0,3.34,0,3.14,.73,.96,pi*.61,pi,9)
    for x in (-3.51,3.51):
        for row in range(8):
            block("Observatory ring pier",x,.22+row*.412,0,.86,.391,1.08,bevel=.045)
        block("Erased footing",x,.11,0,1.21,.22,1.52,TRIM,.065)
    finish("atlas_ruin_broken_ring")


def footing():
    for j,(width,depth) in enumerate([(3.17,3.22),(3.08,3.11),(2.97,3.06)]):
        block("Weathered sunken pier foot",0,(j+.5)/3.,0,width,.332,depth,TRIM,.065)
    finish("atlas_ruin_aqueduct_foot")


def ivy():
    greens=[mat("Hanging ivy leaf " + str(i), c, .88) for i,c in enumerate(("4c733e","719857","8eaa56","56754a"))]
    runner=mat("Old brown ivy stem", "5d6138", .93)
    rng=random.Random(786334)
    leaves=[([],[]) for _ in greens]
    for i in range(8):
        length=rng.uniform(1.39,3.37)
        root=(i-3.4)*.14
        rows=[]
        for j in range(16):
            t=j/15.
            x=root+.19*sin(t*6.8+i*.72)+cos(t*3+i*.43)*.15*t
            y=-t*length
            z=.055+.09*sin(i*.92+j*.23)+.185*t**1.5
            radius=.0105*(1.-t*.72)
            rows.append((x,y,z,radius,radius))
            if j==0: continue
            for side in (-1,1):
                w=rng.uniform(.065,.18)*(1.-.34*t)
                yoffset=rng.uniform(-.07,.04)
                center=x+side*w*.77
                vertices,faces=leaves[(i+j+(side>0))%4]
                index=len(vertices)
                verts=[(x,y+yoffset,z),(center-side*w*.24,y+.09+yoffset,z+.052),
                       (center+side*w*.38,y+.055+yoffset,z+.065),
                       (center+side*w*.40,y-.032+yoffset,z+.112),
                       (center,y-.145+yoffset,z+.088),(center-side*w*.32,y-.057+yoffset,z+.048),
                       (center,y-.012+yoffset,z+.13)]
                vertices.extend(point(*row) for row in verts)
                faces.extend((index+k,index+(k+1)%6,index+6) for k in range(6))
        loft("Hanging ivy runner",rows,runner,5)
    for (vertices,faces),material in zip(leaves,greens):
        mesh("Folded ivy leaves",vertices,faces,material,True)
    finish("atlas_ruin_ivy")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    aqueduct()
    cloister()
    tower()
    landmarks()
    footing()
    ivy()
