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
from mathutils.bvhtree import BVHTree

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ivory=mat("Winter ivory","cccdd1",.88)
ink=mat("Blue charcoal","293449",.82)
cream=mat("Vanilla guard hair","d6d0c9",.88)
copper=mat("Nose velvet","754855",.77)
teal=mat("Glacier iris","26bfc6",.39,.04,.29)
light=mat("Eye catchlight","fff6da",.22,0,.50)
lip=mat("Warm lip seam","352737",.74)
ear_fur=mat("Smoke ear fur","34384b",.87)
eye_rim=mat("Walnut eye liner","201c2b",.71)
iris_top=mat("Deep glacial iris","144867",.46)
iris_lower=mat("Sea glass iris","98fbda",.3,0,.23)
pupil=mat("Slate pupil","0d1626",.42)
ear_lining=mat("Warm inner ear","b48981",.88)
fur_shadow=mat("Cheek undercoat","9197ab",.90)

def pigment(area):
    w,h=768,384
    u,v=np.meshgrid((np.arange(w)+.5)/w,(np.arange(h)+.5)/h)
    def smooth(lo,hi,t):
        a=np.clip((t-lo)/(hi-lo),0,1)
        return a*a*(3-2*a)
    # Brush strokes have a broad root, a sharp tip and a fixed, sub-texel feather.
    def stroke(distance,half_width):
        return 1-smooth(half_width-.002,half_width+.003,np.abs(distance))
    bands=np.zeros_like(u)
    if area=="Flanks":
        side=np.abs(v-.5)*2
        # Follow the haunch, ribs and shoulder. End before the cylindrical UV poles.
        for root,length,bend,width in [
                (.116,.58,.028,.016),(.181,.389,.025,.026),(.265,.53,.039,.023),
                (.34,.69,.063,.022),(.413,.61,.042,.024),(.485,.73,.015,.023),
                (.562,.51,-.022,.019),(.625,.61,-.044,.027),(.705,.37,-.021,.026),
                (.793,.54,-.047,.032),(.854,.41,-.015,.018)]:
            t=side/length
            path=root+bend*(.62*np.sin(t*math.pi)-.43*t*t)
            taper=1-smooth(.33,1,t)
            bands=np.maximum(bands,stroke(u-path,width*.83*taper)*smooth(0,.13,taper))
        for root,bend,length in [(.315,.026,.45),(.472,-.040,.6),(.636,.043,.56),(.795,.052,.48)]:
            t=(side-.21)/(length-.21)
            bands=np.maximum(bands,stroke(u-root-bend*t,.009*(1-t))*smooth(0,.2,t)*(1-smooth(.84,1,t)))
        warm=.09+.28*side
    elif area=="Mask":
        temple=2*np.abs(u-.5)
        # Three swept bars share a central blade, echoing the king mark on a tiger.
        for level,reach,arc,width in [(.664,.191,.042,.018),(.746,.235,.041,.022),(.821,.29,.023,.023)]:
            t=temple/reach
            breadth=width*(1-.27*np.sin(t*math.pi))*(1-smooth(.49,1,t))
            bands=np.maximum(bands,stroke(v-level-arc*t*t,breadth)*(1-smooth(.94,1,t)))
        spine=smooth(.60,.70,v)*(1-smooth(.806,.878,v))
        bands=np.maximum(bands,stroke(temple,.032*spine)*spine)
        for level,start,end,arc,width in [(.385,.16,.67,.075,.029),(.487,.245,.81,.062,.026),
                (.593,.205,.87,.046,.04),(.699,.212,.74,.047,.031),(.803,.298,.60,.034,.028)]:
            t=(temple-start)/(end-start)
            path=level+arc*np.sin(4.2*t)-.115*t*t
            reach=smooth(0,.35,t)*(1-smooth(.48,1,t))
            bands=np.maximum(bands,stroke(v-path,width*reach)*smooth(0,.12,reach))
        t=(.61-v)/.147
        tear=.119+.051*t*t-.012*np.sin(t*math.pi)
        bands=np.maximum(bands,stroke(temple-tear,.014*(1-smooth(.34,.97,t)))*smooth(0,.23,t)*(1-smooth(.81,1,t)))
        warm=.15+.37*(1-v)
    else:
        wave=v*4.5+.19*np.sin(u*math.tau)+.12*np.sin(u*math.tau*2+v*3)
        taper=smooth(.06,.81,np.cos(u*math.tau*2)*.5+.5)
        width=(.015+.113*taper)*smooth(.13,.51,v)
        bands=(1-smooth(width-.007,width+.012,np.abs((wave+.5)%1-.5)))*smooth(.16,.39,v)*(1-smooth(.75,.86,v))
        warm=.22+.34*(1-v)
    noise=np.random.default_rng(742).normal(0,.004,u.shape)
    white=np.array([.735,.758,.8])+warm[:,:,None]*np.array([.108,.063,.002])
    dark=np.array([.129,.17,.239])+(.023*np.sin(11*u))[:,:,None]
    # Paint forms that still read in open shade, with a short directional guard-hair grain.
    if area=="Flanks":
        shade=.102*np.exp(-((side-.48)/.18)**2)+.057*np.cos(u*math.tau*2.1)**2
    elif area=="Mask":
        shade=.135*(1-smooth(.27,.69,v))+.17*np.exp(-((temple-.20)/.13)**2-((v-.6)/.062)**2)
        shade+=.19*(1-smooth(.035,.153,temple))*(1-smooth(.58,.699,v))
        shade-=.11*np.exp(-((temple-.22)/.108)**2-((v-.676)/.055)**2)
    else:
        shade=.12*(1-smooth(.08,.49,v))+.085*np.sin(u*math.tau)**2
    grain=.004*np.sin(620*u+11*np.sin(v*70)+3*np.sin(u*38))+.005*np.sin(72*v+3*np.sin(u*54))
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

def surface(tree,origin,normal):
    hit=tree.ray_cast(art.point(*(origin+normal*.38)),art.point(*-normal),.84)[0]
    if hit is None:
        raise ValueError("Facial feature falls outside the remeshed skull")
    return Vector((hit.x,hit.z,-hit.y))

def eye(side,tree):
    # Project every layer along one socket normal so the far eye stays seated in profile.
    center=Vector((side*.18,1.578,1.372))
    n=Vector((side*.51,.088,.86)).normalized()
    horizontal=Vector((side*.86,.267,-.53)).normalized()
    vertical=(n.cross(horizontal)*side).normalized()
    def local(x,y,d):
        p=surface(tree,center+horizontal*x+vertical*y,n)
        bulge=.012*max(0,1-(x/.103)**2-(y/.054)**2)
        return tuple(p+n*(d+bulge))
    def lens(name,width,height,d,paint,pinch=0,offset=0):
        verts=[art.point(*local(offset,0,d))]
        rings,count=4,24
        for i in range(1,rings+1):
            radius=i/rings
            for j in range(count):
                c,s=math.cos(math.tau*j/count),math.sin(math.tau*j/count)
                verts.append(art.point(*local(offset+width*radius*c,height*radius*s*(1-pinch*abs(c)),d)))
        faces=[(0,1+j,1+(j+1)%count) for j in range(count)]
        for i in range(rings-1):
            a=1+i*count
            faces.extend((a+j,a+count+j,a+count+(j+1)%count,a+(j+1)%count) for j in range(count))
        if side<0: faces=[tuple(reversed(f)) for f in faces]
        return art.mesh(name,verts,faces,paint,True)
    pieces=[lens("Almond socket",.102,.051,.003,eye_rim,.48),
            lens("Teal limbal ring",.084,.041,.006,iris_top,.47,-.003),
            lens("Glass iris",.052,.036,.010,teal,.16,-.01),
            lens("Round tiger pupil",.023,.032,.013,pupil,0,-.01)]
    for h,v,a,b,material in [(-.01-side*.014,.012,.009,.008,light),(.012,-.018,.007,.004,iris_lower)]:
        pieces.append(ellipse("Reflected sky",local(h,v,.017),(a,b,a*.71),material,10))
    upper=[(*local(w,h,.006),r,r*.55) for w,h,r in [
        (-.099,-.009,.004),(-.072,.011,.011),(-.026,.032,.017),(.010,.038,.018),
        (.058,.031,.013),(.093,.018,.008),(.124,.01,.002)]]
    pieces.append(loft("Upper eyelid",upper,eye_rim,10))
    return pieces

def crest(tree):
    # A low, kite-cut inset in the natural dark forehead stripe. Reuse the iris palette.
    normal=Vector((0,.52,.85)).normalized()
    def point(x,y,d):
        pos=surface(tree,Vector((x,y,1.365)),normal)
        return art.point(*(pos+normal*d))
    pieces=[]
    for w,h,d,paints in [(.046,.062,.004,[ink]*4),(.032,.048,.015,[teal,iris_top,teal,iris_lower])]:
        vertices=[point(0,1.721+h,d),point(-w,1.721,d),point(0,1.721-h,d),
                  point(w,1.721,d),point(0,1.721,d+.016)]
        for i,paint in enumerate(paints):
            pieces.append(art.mesh("Ice vein",[vertices[4],vertices[i],vertices[(i+1)%4]],[(0,1,2)],paint))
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
               ellipse("Nasal bridge",(0,1.489,1.35),(.141,.189,.228),ivory,22)]
    for s in (-1,1): headparts.append(ellipse("Zygomatic arch",(s*.221,1.438,1.208),(.176,.205,.194),ivory,22))
    head=join_group("Striped brow and cheekbones",headparts)
    soften(head,.016,4800)
    unwrap(head,"Mask")
    head.data.materials.clear()
    head.data.materials.append(fur["Mask"])
    skull=BVHTree.FromObject(head,bpy.context.evaluated_depsgraph_get())
    jaw=ellipse("Lower jaw",(0,1.298,1.421),(.172,.102,.160),cream,24)
    upper=[ellipse("Left muzzle",(-.088,1.389,1.475),(.138,.100,.146),cream,28),
           ellipse("Right muzzle",(.088,1.389,1.475),(.138,.100,.146),cream,28)]
    muzzle=join_group("Rounded whisker pads",upper)
    soften(muzzle,.009,2300)
    parts=[head,jaw,muzzle,*crest(skull),loft("Short philtrum",[(0,1.420,1.619,.010,.008),(0,1.390,1.608,.009,.008),
            (0,1.358,1.605,.008,.007),(0,1.334,1.594,.007,.006)],lip,12)]
    for s in (-1,1):
        parts.append(loft("Curved lip",[(0,1.334,1.594,.006,.008),(s*.048,1.318,1.588,.007,.008),
                    (s*.108,1.307,1.543,.006,.007),(s*.168,1.331,1.520,.004,.006)],lip,12))
    for s in (-1,1):
        # Overlap the sweep of each tip with the root below. Shorter locks frame the jaw.
        for i,(reach,fall,end) in enumerate([(.455,.049,1.002),(.445,.134,1.031),(.386,.151,1.072)]):
            y=1.512-.067*i
            parts.append(loft("Layered cheek fur",[(s*.272,y,1.277,.058,.062),
                (s*(.354-.01*i),y-.021,1.191,.057,.068),
                (s*(reach-.038),y-fall*.71,1.114,.031,.046),(s*reach,y-fall,end,.002,.003)],
                ivory if i<2 else fur_shadow,14))
        parts.extend(eye(s,skull))
        parts.extend([loft("Rounded ear leather",[(s*.221,1.690,1.016,.072,.054),(s*.240,1.765,1.015,.112,.058),
                    (s*.250,1.839,1.011,.095,.045),(s*.261,1.874,1.016,.057,.025),
                    (s*.266,1.883,1.016,.029,.013)],ear_fur,24),
            ellipse("Ear ocellus",(s*.248,1.800,.966),(.055,.044,.012),cream,16),
            ellipse("Ear lining",(s*.239,1.791,1.058),(.078,.064,.014),ear_lining,18),
            loft("Inner ear tuft",[(s*.251,1.736,1.071,.052,.015),(s*.273,1.766,1.080,.032,.013),
                 (s*.292,1.815,1.072,.004,.005)],ivory,12)])
        for j in range(6):
            x=s*(.105+.032*(j%3)-.012*(j//3))
            y=1.382+.017*(j//3)+.005*(j%3)
            z=1.475+.146*math.sqrt(max(.01,1-((abs(x)-.088)/.138)**2-((y-1.389)/.100)**2))+.004
            parts.append(ellipse("Whisker pore",(x,y,z),(.005,.004,.004),ink,7))
            if j<3:
                parts.append(loft("Curved whisker",[(x,y,z,.0038,.004),(s*(.25+.023*j),y+.013-.006*j,z+.026,.003,.0028),
                         (s*(.34+.032*j),y+.031-.016*j,z+.044,.002,.0018),(s*(.39+.034*j),y+.024-.029*j,z+.041,.0008,.0008)],cream,8))
        parts.append(ellipse("Nostril",(s*.051,1.447,1.636),(.016,.009,.009),lip,12))
    parts.append(loft("Velvet triangular nose",[(0,1.404,1.602,.016,.028),(0,1.423,1.602,.047,.042),
                      (0,1.449,1.602,.093,.045),(0,1.466,1.602,.09,.033),
                      (0,1.478,1.602,.058,.019),(0,1.483,1.602,.03,.01)],copper,24))
    join_group("Mask ears and whiskers",parts,pivot("TigerHead",(0,1.435,.92)))
    for s in (-1,1):
        for front in (False,True):
            z=.62 if front else -.83
            x=s*(.275 if front else .285)
            knee=z+(.018 if front else .216)
            ankle=z+(.021 if front else -.125)
            leg=loft("Muscle and hock",[(x*.72,1.31,z,.042,.072),(x*.84,1.23,z,.114,.144),
                      (x*.98,1.12,z,.159,.182),(x*1.02,.978,(z+knee)*.45+z*.1,.158,.178),
                      (x*1.03,.82,knee,.134,.15),(x*1.04,.64,knee,.098,.112),
                      (x*1.04,.564,knee*.82+ankle*.18,.095,.109),(x*1.06,.42,knee*.14+ankle*.86,.086,.09),
                      (x*1.06,.355,ankle,.087,.076),(x*1.07,.15,ankle+.023,.086,.083),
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
if "--tiger-only" not in sys.argv:
    practice_rack()
