"""Original White Crag tiger and lakeside practice racks. Run with the Blender 4.5 launcher."""
import math
import sys
from pathlib import Path
import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import princess_estate as art
from princess_estate import box, loft, ellipse, mat, pivot, join_group
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ivory=mat("Winter ivory","eee8d9",.82)
ink=mat("Blue charcoal","303342",.78)
cream=mat("Vanilla guard hair","ffefdb",.84)
copper=mat("Nose velvet","a47274",.65)
teal=mat("Glacier iris","85dbd8",.27,.06,.15)
light=mat("Eye catchlight","fff6da",.22,0,.50)
lip=mat("Warm lip seam","41383b",.54)
ear_fur=mat("Smoke ear fur","554c51",.83)
eye_rim=mat("Walnut eye liner","342d30",.49)
iris_top=mat("Deep glacial iris","287379",.32)
iris_lower=mat("Sea glass iris","a6d8bd",.29)
pupil=mat("Slate pupil","172b31",.23)
ear_lining=mat("Warm inner ear","c89d96",.88)
fur_shadow=mat("Cheek undercoat","d7c9b6",.90)

def pigment(area):
    w,h=768,384
    u,v=np.meshgrid((np.arange(w)+.5)/w,(np.arange(h)+.5)/h)
    def smooth(lo,hi,t):
        a=np.clip((t-lo)/(hi-lo),0,1)
        return a*a*(3-2*a)
    if area=="Flanks":
        side=np.abs(v-.5)*2
        wave=u*12.5+.45*np.sin(25*u)+.52*np.sin(5.6*side+u*11)+.19*np.sin(u*22+side*8)
        taper=1-smooth(.45,.94,side+.13*np.sin(18*u))
        width=(.115+.069*np.sin(u*22)**2)*(.35+.65*taper)
        bands=(1-smooth(width-.015,width+.02,np.abs((wave+.5)%1-.5)))*taper
        fork=1-smooth(.039,.063,np.abs((wave+.20+side*.39+.5)%1-.5))
        bands=np.maximum(bands,fork*smooth(.12,.26,side)*(1-smooth(.38,.61,side))*(.5+.5*np.sin(17*u))**3)
        warm=.12+.44*side
    elif area=="Mask":
        temple=2*np.abs(u-.5)
        bands=np.zeros_like(u)
        for y,start,end,curl,width in ((.45,.11,.72,-.03,.022),(.54,.22,.8,.083,.022),
                    (.68,.19,.84,.065,.030),(.78,.05,.67,.065,.026),(.865,.018,.63,.020,.022)):
            reach=smooth(start,start+.095,temple)*(1-smooth(end-.11,end,temple))
            path=y+curl*np.sin(temple*7)-.04*temple
            bands=np.maximum(bands,reach*(1-smooth(.004,width*reach+.010,np.abs(v-path))))
        forehead=(1-smooth(.006,.031,temple+.012*np.sin(v*30)))*smooth(.64,.70,v)*(1-smooth(.86,.91,v))
        bands=np.maximum(bands,forehead)
        warm=.11+.48*(1-v)
    else:
        wave=v*4.5+.27*np.sin(u*math.tau)+.1*np.sin(u*math.tau*2+v*3)
        bands=(1-smooth(.09,.14,np.abs((wave+.5)%1-.5)))*smooth(.16,.4,v)*(1-smooth(.78,1.,v))
        warm=.22+.34*(1-v)
    noise=np.random.default_rng(742).normal(0,.008,u.shape)
    white=np.array([.879,.881,.875])+warm[:,:,None]*np.array([.098,.053,-.021])
    dark=np.array([.155,.172,.213])+(.024*np.sin(11*u))[:,:,None]
    # Paint forms that still read in open shade, with a short directional guard-hair grain.
    if area=="Flanks":
        shade=.085*np.exp(-((side-.52)/.18)**2)+.047*np.cos(u*math.tau*2.1)**2
    elif area=="Mask":
        shade=.19*(1-smooth(.27,.69,v))+.08*np.exp(-((temple-.24)/.13)**2-((v-.59)/.065)**2)
    else:
        shade=.12*(1-smooth(.08,.49,v))+.085*np.sin(u*math.tau)**2
    grain=.011*np.sin(1520*u+18*np.sin(v*101)+3*np.sin(u*38))+.014*np.sin(112*v+3*np.sin(u*54))
    rgb=(white+(dark-white)*bands[:,:,None])*(1-shade[:,:,None])+(noise+grain)[:,:,None]
    # Blender treats the pixels on this generated sRGB image as encoded colour.
    pixels=np.ones((h,w,4),dtype=np.float32)
    pixels[:,:,:3]=np.clip(rgb,0,1)
    img=bpy.data.images.new("White Crag "+area,width=w,height=h,alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.pack()
    m=mat("White Crag "+area,"eee9e0",.81)
    texture=m.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image=img
    m.node_tree.links.new(texture.outputs["Color"],m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return m

def unwrap(ob,area,center=(0,0)):
    layer=ob.data.uv_layers.new(name="Pelt")
    for poly in ob.data.polygons:
        uv=[]
        for index in poly.vertices:
            x,by,y=ob.data.vertices[index].co
            z=-by
            if area=="Flanks":
                uv.append([(z+1.40)/2.83,.5+math.atan2(x,y-1.07)/math.tau])
            elif area=="Mask":
                uv.append([.5+math.atan2(x,z-1.13)/math.tau,(y-1.04)/.90])
            else:
                uv.append([.5+math.atan2(z-center[1],x-center[0])/math.tau,y/1.5])
        wrap=1 if area=="Flanks" else 0
        if max(p[wrap] for p in uv)-min(p[wrap] for p in uv)>.6:
            for p in uv:
                if p[wrap]<.45: p[wrap]+=1
        for i,p in zip(poly.loop_indices,uv): layer.data[i].uv=p

def soften(ob,step,budget):
    bpy.context.view_layer.objects.active=ob
    for name,kind,settings in [
        ("Unify anatomy","REMESH",dict(mode="VOXEL",voxel_size=step,use_smooth_shade=True)),
        ("Ease muscle planes","SMOOTH",dict(factor=.74,iterations=4)),
        ("Game mesh","DECIMATE",dict(ratio=1))]:
        modifier=ob.modifiers.new(name,kind)
        if kind=="DECIMATE": settings["ratio"]=min(1,budget/(len(ob.data.polygons)*2))
        for key,value in settings.items(): setattr(modifier,key,value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    for poly in ob.data.polygons: poly.use_smooth=True

def eye(side):
    # The iris and lid follow the slanted plane of the eye socket.
    center=Vector((side*.200,1.589,1.385))
    n=Vector((side*.50,.12,.86)).normalized()
    horizontal=Vector((side*.86,.15,-.50)).normalized()
    vertical=Vector((0,1,0))
    vertical=(vertical-n*n.dot(vertical)-horizontal*horizontal.dot(vertical)).normalized()
    def local(h,v,d):
        return tuple(center+horizontal*h+vertical*v+n*d)
    def lens(name,w,h,depth,forward,material):
        verts=[art.point(*local(0,0,forward+depth))]
        rings,count=5,32
        for i in range(1,rings+1):
            radius=i/rings
            for j in range(count):
                c,s=math.cos(math.tau*j/count),math.sin(math.tau*j/count)
                verts.append(art.point(*local(w*radius*c,h*radius*s*(1-.40*abs(c)),forward+depth*(1-radius*radius))))
        faces=[(0,1+j,1+(j+1)%count) for j in range(count)]
        for i in range(rings-1):
            a=1+i*count
            faces.extend((a+j,a+count+j,a+count+(j+1)%count,a+(j+1)%count) for j in range(count))
        if side<0: faces=[tuple(reversed(f)) for f in faces]
        return art.mesh(name,verts,faces,material,True)
    pieces=[lens("Almond socket",.094,.048,.024,0,eye_rim),
            lens("Warm ivory of eye",.078,.037,.015,.014,cream),
            lens("Teal limbal ring",.045,.039,.011,.023,iris_top),
            lens("Glass iris",.036,.031,.007,.031,teal),
            lens("Round tiger pupil",.0255,.027,.005,.036,pupil)]
    for h,v,a,b,material in [(-.016,.016,.012,.009,light),(.018,-.016,.005,.004,iris_lower)]:
        pos=local(h,v,.045)
        pieces.append(ellipse("Reflected sky",pos,(a,b,a*.63),material,14))
    upper=[(*local(w,h,d),r,r*.46) for w,h,d,r in [(-.088,-.004,.004,.005),(-.046,.031,.015,.012),
             (.010,.044,.014,.013),(.063,.027,.009,.008),(.108,.013,-.006,.002)]]
    pieces.append(loft("Upper eyelid",upper,eye_rim,12))
    return pieces

def tiger():
    fur={area:pigment(area) for area in ("Flanks","Mask","Limbs")}
    body=[loft("Thorax",[(0,1.04,-1.26,.13,.18),(0,1.07,-1.08,.34,.38),(0,1.09,-.77,.41,.45),
          (0,1.08,-.44,.348,.36),(0,1.08,-.12,.315,.36),(0,1.10,.19,.382,.45),(0,1.14,.48,.405,.47),
          (0,1.24,.72,.338,.40),(0,1.37,.91,.31,.32),(0,1.48,1.04,.245,.245)],ivory,36)]
    for s in (-1,1):
        body.append(ellipse("Scapula",(s*.23,1.19,.52),(.194,.36,.284),ivory,22))
        body.append(ellipse("Haunch",(s*.22,1.01,-.81),(.203,.405,.29),ivory,22))
    torso=join_group("Striped muscular flanks",body)
    soften(torso,.026,7100)
    unwrap(torso,"Flanks")
    torso.data.materials.clear()
    torso.data.materials.append(fur["Flanks"])
    headparts=[ellipse("Cranium",(0,1.535,1.11),(.345,.30,.318),ivory,28),
               ellipse("Nasal bridge",(0,1.50,1.365),(.187,.188,.224),ivory,22)]
    for s in (-1,1): headparts.append(ellipse("Zygomatic arch",(s*.221,1.438,1.208),(.176,.205,.194),ivory,22))
    head=join_group("Striped brow and cheekbones",headparts)
    soften(head,.016,4800)
    unwrap(head,"Mask")
    head.data.materials.clear()
    head.data.materials.append(fur["Mask"])
    jaw=ellipse("Lower jaw",(0,1.298,1.421),(.172,.102,.160),cream,24)
    upper=[ellipse("Left muzzle",(-.088,1.389,1.475),(.138,.100,.146),cream,28),
           ellipse("Right muzzle",(.088,1.389,1.475),(.138,.100,.146),cream,28)]
    muzzle=join_group("Rounded whisker pads",upper)
    soften(muzzle,.009,2300)
    parts=[head,jaw,muzzle,loft("Short philtrum",[(0,1.420,1.619,.011,.008),(0,1.390,1.608,.013,.008),
            (0,1.358,1.605,.009,.007),(0,1.334,1.594,.007,.006)],lip,12)]
    for s in (-1,1):
        parts.append(loft("Curved lip",[(0,1.334,1.594,.006,.008),(s*.048,1.318,1.588,.007,.008),
                    (s*.108,1.307,1.543,.006,.007),(s*.168,1.331,1.520,.004,.006)],lip,12))
    for s in (-1,1):
        for i in range(5):
            x=s*(.255+.015*i)
            parts.append(loft("Layered cheek fur",[(x,1.53-i*.018,1.22-i*.027,.064,.068),
                (s*(.315+.016*i),1.433-i*.018,1.20-i*.029,.072,.082),
                (s*(.343+.019*i),1.355-i*.020,1.16-i*.036,.042,.061),
                (s*(.352+.019*i),1.295-i*.014,1.14-i*.048,.004,.006)],(cream,ivory,fur_shadow,ivory,cream)[i],16))
        parts.extend(eye(s))
        parts.extend([loft("Rounded ear leather",[(s*.221,1.690,1.016,.072,.054),(s*.240,1.765,1.015,.112,.058),
                    (s*.250,1.839,1.011,.095,.045),(s*.261,1.874,1.016,.057,.025),
                    (s*.266,1.883,1.016,.029,.013)],ear_fur,24),
            ellipse("Ear ocellus",(s*.248,1.800,.966),(.055,.044,.012),cream,20),
            ellipse("Ear lining",(s*.239,1.791,1.058),(.078,.064,.014),ear_lining,24),
            loft("Inner ear tuft",[(s*.223,1.708,1.071,.048,.015),(s*.219,1.739,1.080,.037,.013),
                 (s*.213,1.770,1.077,.012,.007)],ivory,16)])
        for j in range(6):
            x=s*(.105+.033*(j%3))
            y=1.389+.021*(j//3)
            z=1.475+.146*math.sqrt(max(.01,1-((abs(x)-.088)/.138)**2-((y-1.389)/.100)**2))+.004
            parts.append(ellipse("Whisker pore",(x,y,z),(.007,.006,.005),ink,9))
            if j<3:
                parts.append(loft("Curved whisker",[(x,y,z,.0038,.004),(s*(.25+.023*j),y+.013-.006*j,z+.026,.003,.0028),
                         (s*(.34+.032*j),y+.031-.016*j,z+.044,.002,.0018),(s*(.39+.034*j),y+.024-.029*j,z+.041,.0008,.0008)],cream,8))
    parts.append(loft("Velvet triangular nose",[(0,1.428,1.588,.10,.038),(0,1.444,1.613,.095,.046),
                      (0,1.435,1.638,.063,.032),(0,1.422,1.642,.024,.014)],copper,20))
    join_group("Mask ears and whiskers",parts,pivot("TigerHead",(0,1.435,.92)))
    for s in (-1,1):
        for front in (False,True):
            z=.62 if front else -.83
            x=s*(.275 if front else .285)
            knee=z+(.018 if front else .216)
            ankle=z+(.021 if front else -.125)
            leg=loft("Muscle and hock",[(x*.9,1.31,z,.119,.146),(x,1.12,z,.162,.187),(x*1.03,.82,knee,.134,.15),
                      (x*1.04,.59,knee,.095,.109),(x*1.06,.38,ankle,.087,.076),(x*1.07,.15,ankle+.023,.086,.083),
                      (x*1.07,.10,ankle+.062,.079,.076)],fur["Limbs"],22)
            unwrap(leg,"Limbs",(x,z))
            paw=ellipse("Wide velvet paw",(x*1.07,.110,ankle+.125),(.134,.109,.168),ivory,24)
            toes=[ellipse("Padded toe",(x*1.07+i*.062,.068,ankle+.225-.021*abs(i)),(.051,.063,.098),ivory,18) for i in (-1.5,-.5,.5,1.5)]
            paw=join_group("Arched padded paw",[paw,*toes])
            soften(paw,.0085,1100)
            toes=[]
            name=("Fore" if front else "Hind")+("L" if s<0 else "R")
            join_group(name+" pelt",[leg,paw,*toes],pivot(name,(x,1.14,z)))
    tailrows=[]
    for i in range(45):
        t=i/44
        tailrows.append((.077*math.sin(t*4)+.27*t*t,1.26-.99*math.sin(t*math.pi*.76)+.22*t*t,
                         -1.12-1.17*t+.17*t*t,.098-.052*t,.088-.046*t))
    x,y,z,w,d=tailrows[-1]
    tailrows.extend([(x+.008,y+.026,z-.027,w*.86,d*.86),(x+.014,y+.044,z-.039,w*.55,d*.55),
                     (x+.016,y+.054,z-.047,.004,.004)])
    tail=loft("Ringed tail",tailrows,ivory,18)
    tail.data.materials.append(ink)
    for face in list(tail.data.polygons)[1:-1]:
        t=((face.index-1)//18)/44
        if t>.91 or (t>.17 and (t*7.65)%1<.41): face.material_index=1
    join_group("Brush tail",[tail],pivot("TigerTail",(0,1.25,-1.12)))
    art.finish("white_crag_tiger",False)

def practice_rack():
    for x in (-.65,.65):
        box("Recessed ash trestle",(x,.49,0),(.102,.98,.42),art.wood,.023)
        box("Brass foot",(x,.05,0),(.24,.105,.60),art.gold,.019)
    box("Walnut crossrail",(0,.39,.055),(1.32,.11,.115),art.wood_light,.020)
    box("Bevelled oak top",(0,.90,0),(1.58,.13,.62),art.wood_light,.029)
    box("Felt rest",(0,.97,0),(1.46,.028,.494),mat("Estate green felt","476454",.91),.012)
    for x in (-.46,.46):
        for z in (-.13,.13): box("Padded cradle",(x,1.038,z),(.08,.143,.065),art.wood,.019)
    box("Brass inventory plate",(0,.849,.316),(.54,.083,.015),art.gold,.012)
    art.finish("estate_practice_rack")

tiger()
practice_rack()
