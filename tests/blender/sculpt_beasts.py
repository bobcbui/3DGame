"""Build articulated, vertex-painted island fauna in Blender. Input coordinates follow the game's Y-up axes."""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

TAU = math.tau
UP = Vector((0, 1, 0))
RIGHT = Vector((1, 0, 0))
PAINT = {}
SWATCHES = {}
SPECIES = ""


def rgb(code):
    if code not in SWATCHES:
        srgb = [int(code[k:k+2], 16) / 255 for k in (0, 2, 4)]
        SWATCHES[code] = Vector([v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4 for v in srgb])
    return SWATCHES[code]


def clamp(x):
    return max(0, min(1, x))


def smooth(x):
    x = clamp(x)
    return x*x*(3-2*x)


def blender(p):
    return (p[0], -p[2], p[1])


def pivot(name, parent=None, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = blender(at)
    return obj


def material(surface):
    if surface not in PAINT:
        mat = bpy.data.materials.new(surface)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = {"Coat": .82, "Horn": .53, "Eye": .22, "Runes": .26}[surface]
        colors = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        colors.layer_name = "Paint"
        mat.node_tree.links.new(colors.outputs["Color"], shader.inputs["Base Color"])
        PAINT[surface] = mat
    return PAINT[surface]


def part(parent, name, verts, faces, colors, surface, sides, steps):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([blender(p) for p in verts], [], faces)
    mesh.materials.append(material(surface))
    if surface == "Coat":
        panel = {"Flanks": 1 if SPECIES=="stag" else 2, "Mask": 3 if SPECIES=="stag" else 4,
                 "Flight feather":6, "Scaled flank":7, "Raised neck":8, "Wedge head":8}.get(name,0)
        uv = mesh.uv_layers.new(name="Coat layout")
        coords = []
        for poly in mesh.polygons:
            ids = list(poly.vertices)
            seam = any(v % sides == sides-1 for v in ids)
            for v in ids:
                t = min(1,(v//sides)/steps)
                angle = (v%sides)/sides
                if seam and angle==0: angle=1
                coords.extend((2*panel+t,angle))
        uv.data.foreach_set("uv",coords)
    attr = mesh.color_attributes.new(name="Paint", type="FLOAT_COLOR", domain="POINT")
    attr.data.foreach_set("color", [c for color in colors for c in (*color, 1.0)])
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


def cross_section(t, rows):
    last = len(rows)-1
    i = min(int(t*last), last-1)
    f = t*last-i
    a,b,c,d = (rows[max(0,i-1)], rows[i], rows[i+1], rows[min(last,i+2)])
    return .5*((2*b) + (c-a)*f + (2*a-5*b+4*c-d)*f*f + (-a+3*b-3*c+d)*f*f*f)


def loft(parent, name, sections, upper, lower=None, *, sides=20, cuts=4, surface="Coat", markings=None):
    # A section has a center and two independent radii. The X axis is carried
    # along the spine so bent necks, hocks and feather shafts keep their shape.
    rows = np.asarray(sections, dtype=float)
    steps = (len(rows)-1)*cuts
    verts, colors, faces = [], [], []
    top, bottom = rgb(upper), rgb(lower or upper)
    for j in range(steps+1):
        t = j/steps
        row = cross_section(t, rows)
        pos = Vector(row[:3])
        tangent = Vector(cross_section(min(1,t+.001), rows)[:3])-Vector(cross_section(max(0,t-.001), rows)[:3])
        tangent.normalize()
        ref = RIGHT if abs(tangent.x)<.93 else UP
        side = (ref - tangent*ref.dot(tangent)).normalized()
        normal = tangent.cross(side)
        for k in range(sides):
            angle = TAU*k/sides
            ca, sa = math.cos(angle), math.sin(angle)
            radial = side*ca + normal*sa
            point = pos + side*(max(.0004,row[3])*ca) + normal*(max(.0004,row[4])*sa)
            color = bottom.lerp(top, smooth((radial.y+.62)/1.36))
            if markings:
                color = markings(color, t, radial, point)
            verts.append(point)
            colors.append(color)
            if j:
                prev=(j-1)*sides
                n=(k+1)%sides
                faces.append((prev+k,prev+n,prev+sides+n,prev+sides+k))
    for base,reverse in ((0,True),(steps*sides,False)):
        center = sum(verts[base:base+sides],Vector((0,0,0))) / sides
        ci = len(verts)
        verts.append(center)
        colors.append(colors[base])
        for k in range(sides):
            a,b=base+k, base+(k+1)%sides
            faces.append((ci,b,a) if reverse else (ci,a,b))
    return part(parent,name,verts,faces,colors,surface,sides,steps)


def oval(parent,name,at,scale,tint,surface="Coat",tilt=0):
    x,y,z=at
    rx,ry,rz=scale
    rows=[]
    for j in range(9):
        a=math.pi*j/8
        rows.append((x,y,z-rz*math.cos(a),max(.0006,rx*math.sin(a)),max(.0006,ry*math.sin(a))))
    obj=loft(parent,name,rows,tint,sides=16,cuts=2,surface=surface)
    if tilt:
        # Tilt around its own centre, keeping the attachment flush to the brow.
        c=Vector(blender(at))
        from mathutils import Matrix
        mat=Matrix.Rotation(tilt,3,"Y")
        for v in obj.data.vertices:
            v.co = c + mat @ (v.co-c)
    return obj


def branch(parent,name,chain,shade,tip=None,flat=1.0,style="Horn"):
    def fade(c,t,n,p):
        return c.lerp(rgb(tip),smooth(t)**1.6) if tip else c
    return loft(parent,name,[(x,y,z,r,r*flat) for x,y,z,r in chain],shade,sides=12,cuts=4,surface=style,markings=fade)


def eye(parent,side,x,y,z,size,iris):
    # Almond-shaped dark lid, iris, pupil and two painted catchlights.
    def dot(name,dx,dy,dz,shape,color,mat="Eye"):
        oval(parent,name,(side*(x+size*dx),y+size*dy,z+size*dz),
             tuple(v*size for v in shape),color,mat,side*.12)
    dot("Eye rim",0,0,0,(.45,.53,.90),"302a34")
    dot("Iris",.28,-.015,.14,(.29,.41,.58),iris)
    dot("Pupil",.50,.025,.21,(.13,.31,.29),"201f2c")
    dot("Catchlight",.60,.20,.32,(.10,.12,.115),"fff5db")
    dot("Lower glint",.53,-.20,.06,(.058,.058,.064),"eed4a0")


def ear(parent,s,base,length,height,width,outer,inner):
    x,y,z=base
    def ribbon(name,offset,l,h,w,color):
        sections=[(s*x,y,z+offset,.012,.012),
                  (s*(x+.28*l),y+.28*h,z-.03+offset,w,.034),
                  (s*(x+.66*l),y+.62*h,z-.06+offset,w*.78,.024),
                  (s*(x+l),y+h,z-.10+offset,.002,.002)]
        loft(parent,name,sections,color,sides=16,cuts=4)
    ribbon("Ear",0,length,height,width,outer)
    ribbon("Ear velvet",.021,length*.86,height*.82,width*.63,inner)


def coat(species):
    def paint(c,t,n,p):
        if species=="stag":
            return c.lerp(rgb("694339"),.36*smooth((n.y-.67)/.3))
        saddle=smooth((n.y-.03-.29*math.cos(7*t))/.58)*smooth((.92-t)/.18)
        c=c.lerp(rgb("425469"),.84*saddle)
        peak=.25*math.sin(16*t+3*n.y)+.10*math.sin(36*t+3*n.y)
        return c.lerp(rgb("d5ded5"),.50*smooth((-.08+peak-n.y)/.6))
    return paint


def quadruped(root,deer):
    back,belly=("b9794d","f3d7a1") if deer else ("879aa8","e5dfcd")
    # Rounded haunch, narrow waist, ribcage and withers in one continuous surface.
    spine = [(0,.80,-.78,.024,.03),(0,.81,-.65,.18,.21),(0,.82,-.43,.245,.275),
             (0,.84,-.15,.212,.215),(0,.83,.08,.251,.272),(0,.85,.29,.256,.309),
             (0,.95,.40,.190,.218),(0,1.065,.462,.153,.175),(0,1.174,.525,.124,.128),
             (0,1.268,.596,.106,.103),(0,1.315,.628,.091,.083)]
    if not deer:
        spine[-3:] = [(0,1.10,.590,.157,.142),(0,1.154,.681,.137,.117),(0,1.176,.718,.102,.085)]
    loft(root,"Flanks",spine,back,belly,sides=48,cuts=5,markings=coat("stag" if deer else "wolf"))
    head=pivot("Head" if deer else "WolfMask",root,(0,.91,.37))
    if not deer:
        head.rotation_euler.x = .38
        head.scale = (1.17, .96, .92)
    top,cream=("ad704b","efd7a4") if deer else ("778c9f","e4ddca")
    loft(head,"Mask",[(0,.40,.11,.035,.055),(0,.426,.21,.145,.14),
         (0,.405,.34,.15,.145),(0,.37,.45,.117,.104),(0,.331,.56,.087,.079),
         (0,.326,.64,.060,.050)],top,cream,sides=32)
    oval(head,"Nose",(0,.342,.641),(.066,.044,.051),"38313b","Eye")
    for s in (-1,1):
        eye(head,s,.127,.437,.362,.054 if deer else .059,"99552b" if deer else "e6ad4e")
        branch(head,"Lid line",[(s*.121,.463,.335,.008),(s*.147,.467,.367,.012),
               (s*.130,.454,.426,.006),(s*.117,.448,.447,.001)],"65473c" if deer else "435362",flat=.68,style="Coat")
        branch(head,"Mouth seam",[(s*.079,.314,.627,.002),(s*.090,.298,.57,.005),
               (s*.099,.295,.505,.004),(s*.106,.303,.48,.001)],"62473c",flat=.65,style="Coat")
        ear(head,s,(.092,.489,.211),.24 if deer else .095,.16 if deer else .247,.070 if deer else .081,top,"dbaa99" if deer else "baa9a6")
        if not deer:
            oval(head,"Brow blaze",(s*.106,.478,.377),(.036,.012,.033),"b6b9ad")
        if deer:
            base=[(s*.080,.527,.175,.032),(s*.103,.644,.12,.031),(s*.164,.745,.045,.027),
                  (s*.212,.814,-.095,.022),(s*.284,.963,-.209,.014),(s*.305,1.022,-.252,.001)]
            branch(head,"Crown beam",base,"996b48","f3ddb2")
            for idx,(a,b) in enumerate([((.103,.631,.13),(.153,.78,.267)),((.156,.737,.055),(.218,.931,.106)),((.213,.82,-.09),(.269,1.00,-.048))]):
                mid=[(a[j]+b[j])*.5 for j in range(3)]
                branch(head,"Crown tine",[(s*a[0],a[1],a[2],.021),(s*mid[0],mid[1],mid[2]+.013,.016),(s*b[0],b[1],b[2],.001)],"ac805c","fae6bc")
        else:
            for i in range(4):
                x=.116-i*.006; y=.385-i*.058; z=.29-i*.062
                loft(head,"Cheek ruff",[(s*x,y,z,.055,.088),(s*(x+.031),y-.024,z-.045,.068,.067),
                     (s*(x+.054),y-.092,z-.110,.004,.003)],"a9b9c0","deded1",sides=14)
    if deer:
        shift = Vector(blender((0,.36,.21)))
        head.location += shift
        for piece in head.children:
            piece.location -= shift
    for s in (-1,1):
        for front in (True,False):
            flank=("Left" if s<0 else "Right") if deer else ("L" if s<0 else "R")
            leg=pivot(flank+("Front" if front else "Hind"),root,(s*.164,.78,.319 if front else -.45))
            knee=-.073 if front else .12
            hock=.001 if front else -.075
            loft(leg,"Foreleg" if front else "Haunch",[(0,.11,-.015,.083,.115),(0,-.014,.00,.094 if front else .109,.132),
                 (0,-.19,knee*.58,.066,.084),(0,-.323,knee,.051,.058),(0,-.43,knee*.5,.039,.044),
                 (0,-.52,hock,.039,.051),(0,-.631,hock+.015,.029,.032),(0,-.713,.049,.04,.046)],
                 back,belly,sides=20)
            if deer:
                for digit in (-1,1):
                    oval(leg,"Split hoof",(digit*.024,-.724,.061),(.031,.044,.068),"51423e","Horn")
            else:
                oval(leg,"Paw",(0,-.722,.075),(.070,.046,.094),"686f77")
                for digit in (-1,0,1):
                    oval(leg,"Toe",(digit*.035,-.742,.121-.009*abs(digit)),(.027,.026,.041),"555e68")
    tail=pivot("Tail",root,(0,.87,-.68))
    loft(tail,"Brush",[(0,.02,.04,.053,.068),(0,0,-.08,.090,.093),
          (.01,-.07,-.18,.075,.082),(.018,-.13,-.27,.002,.003)] if deer else
         [(0,.01,.04,.074,.089),(0,-.065,-.12,.096,.115),(.025,-.16,-.28,.115,.135),
          (.056,-.26,-.43,.091,.119),(.078,-.31,-.57,.049,.066),(.09,-.32,-.68,.002,.003)],top,cream,
          markings=lambda c,t,n,p:c.lerp(rgb(cream),smooth((t-.61)/.33)))


def crane(root):
    white,ink="f2eedc","344554"
    loft(root,"Breast",[(0,.96,-.60,.005,.01),(0,.96,-.42,.12,.13),(0,.93,-.19,.223,.201),
         (0,.93,.04,.23,.229),(0,.99,.239,.155,.162),(0,1.04,.31,.081,.08)],white,"b6c6c6")
    neck=pivot("Neck",root,(0,1.0,.215))
    loft(neck,"Curved neck",[(0,-.028,-.02,.105,.110),(0,.087,.077,.096,.10),(0,.228,.11,.076,.083),
         (0,.391,.079,.057,.067),(0,.493,.114,.063,.069),(0,.539,.19,.078,.064),(0,.542,.271,.047,.048)],white,"babfb8",sides=26)
    oval(neck,"Crown",(0,.55,.207),(.092,.084,.129),white)
    oval(neck,"Vermilion cap",(0,.610,.202),(.069,.031,.085),"b1413b")
    loft(neck,"Beak",[(0,.55,.282,.050,.036),(0,.546,.362,.041,.029),(0,.541,.466,.020,.013),(0,.535,.55,.001,.001)],"bb9961","675c51",surface="Horn")
    for s in (-1,1):
        eye(neck,s,.078,.566,.249,.038,"bb9350")
        wing=pivot("LeftWing" if s<0 else "RightWing",root,(s*.153,.98,-.02))
        loft(wing,"Mantle",[(s*.008,.002,-.63,.004,.006),(s*.065,-.036,-.38,.059,.088),
             (s*.064,.008,-.17,.09,.133),(s*.038,.025,.027,.087,.114),(0,.015,.159,.028,.04)],white,"a9b9bd")
        for i in range(9):
            z=.115-i*.038; length=.37+.028*i; x=s*(.093-.005*i)
            loft(wing,"Flight feather",[(x,.045-i*.010,z,.024,.044),(x+s*.027,.008-i*.011,z-.12,.032,.054),
                (x+s*.025,-.070-i*.009,z-length*.73,.022,.038),(x+s*.017,-.080-i*.012,z-length,.001,.002)],
                "dedecf" if i<4 else "586777",white if i<4 else ink,sides=12)
        leg=pivot("LeftLeg" if s<0 else "RightLeg",root,(s*.106,.82,-.02))
        branch(leg,"Shank",[(0,0,0,.032),(0,-.20,-.042,.025),(0,-.35,-.078,.035),(0,-.43,-.056,.021),
               (0,-.68,.036,.018),(0,-.775,.063,.024)],"605d56","797362")
        for toe in (-1,0,1):
            branch(leg,"Toe",[(0,-.771,.057,.017),(toe*.033,-.795,.127,.012),(toe*.070,-.80,.217,.002)],"85775e","564f47")


def serpent(root):
    jade,mint="5a9b91","dfcf9d"
    neck=pivot("Neck",root,(0,.13,.12))
    def scales(c,t,n,p):
        ridge=.5+.5*math.cos(t*TAU*4.7+abs(n.x)*2.8)
        return c.lerp(rgb("397378"),.30*smooth((ridge-.45)/.52)*(1-smooth(-n.y)))
    loft(neck,"Raised neck",[(0,.01,-.10,.169,.129),(0,.10,.04,.162,.131),(.008,.209,.156,.129,.116),
        (.021,.35,.181,.103,.093),(.018,.455,.205,.112,.090),(0,.52,.296,.139,.082)],jade,mint,markings=scales)
    loft(neck,"Wedge head",[(0,.525,.184,.042,.048),(0,.553,.267,.134,.099),(0,.552,.369,.185,.101),
         (0,.529,.468,.146,.074),(0,.511,.574,.102,.052),(0,.506,.61,.045,.030)],jade,mint,sides=32)
    for s in (-1,1):
        eye(neck,s,.150,.574,.409,.058,"d9ab49")
        branch(neck,"Temple stripe",[(s*.124,.565,.274,.008),(s*.164,.567,.341,.012),
               (s*.165,.557,.404,.011),(s*.147,.539,.467,.003)],"305760",flat=.53)
        branch(neck,"Lip",[(s*.112,.500,.53,.003),(s*.131,.501,.476,.005),(s*.143,.493,.432,.001)],"706854")
        oval(neck,"Nostril",(s*.070,.538,.578),(.014,.007,.012),"405958")
    branch(neck,"Tongue",[(0,.489,.598,.007),(0,.48,.69,.006)],"b46972")
    for s in (-1,1):
        branch(neck,"Tongue tip",[(0,.48,.685,.005),(s*.027,.465,.751,.001)],"be7881")
    segment=pivot("Tail",root,(0,0,.12))
    radii=[.183,.16,.128,.089,.05]
    for i,r in enumerate(radii):
        nr=radii[i+1] if i+1<len(radii) else .003
        loft(segment,"Scaled flank",[(0,r*.82+.018,.072,r*.92,r*.76),(0,r*.82+.018,-.024,r,r*.80),
             (0,(r+nr)*.405+.018,-.149,(r+nr)*.49,(r+nr)*.383),(0,nr*.82+.016,-.279,nr*.91,nr*.73)],
             jade,mint,sides=32,cuts=6,markings=scales)
        for s in (-1,1):
            branch(segment,"Side marking",[(s*r*.93,r*.98+.02,-.034,r*.045),(s*r*.94,r*.91+.02,-.072,r*.067),
                  (s*r*.90,r*.85+.02,-.118,r*.018)],"ccb986","ead6a3",flat=.65)
        if i+1<len(radii):
            segment=pivot("Next"+str(i+1),segment,(0,0,-.25))


def golem(root):
    # Front is +Z. The closed shells are intentionally separated at the jaw,
    # elbows and waist so the spirit reads as a collection of hovering stones.
    slate = ("364c52","899999")
    shadow = ("283c42","636f73")
    moss = ("50633c","9dae68")
    gold = ("906024","eab248")

    def block(name, at, scale, tilt, palette, phase=0, surface="Horn"):
        x,y,z = at
        rx,ry,rz = scale
        rim = [(-.64,-1),(.48,-.98),(.98,-.55),(.94,.44),(.52,.94),(-.49,1),(-.97,.43),(-.98,-.49)]
        dark, light = map(rgb,palette)
        rings = []
        for depth,width,shift in [(-1,.62,.04),(-.72,.93,.04),(.34,1,0),(.72,.87,-.022),(1,.59,-.04)]:
            ring = []
            for i,(u,v) in enumerate(rim):
                chip = .039*math.sin(2.63*i+phase)
                tx,ty = rx*(u*(width+chip)+shift),ry*v*(width+chip)
                ring.append((x+tx*math.cos(tilt)-ty*math.sin(tilt),y+ty*math.cos(tilt)+tx*math.sin(tilt),
                             z+rz*(depth+.047*math.cos(i*1.81+phase))))
            rings.append(ring)
        verts, faces, colors = [], [], []
        def patch(points,amount):
            start = len(verts)
            verts.extend(points)
            colors.extend([dark.lerp(light,clamp(amount))]*len(points))
            faces.append(tuple(range(start,len(verts))))
        patch(list(reversed(rings[0])),.10)
        for j in range(1,len(rings)):
            for i,(u,v) in enumerate(rim):
                k = (i+1)%len(rim)
                points = [rings[j-1][i],rings[j-1][k],rings[j][k],rings[j][i]]
                value = .27 + .31*v + .055*j + .09*math.sin(1.87*i+phase)
                # Selected split planes catch light like a chipped edge.
                if j==3 and (i+int(phase))%3==0:
                    patch(points[:3],value+.08)
                    patch([points[0],points[2],points[3]],value)
                else:
                    patch(points,value)
        patch(rings[-1],.48)
        part(root,name,verts,faces,colors,surface,1,1)

    def gem(name, outline, z, depth, tones, surface="Runes"):
        outline = list(outline)
        # The crown is cut into flat facets; the face stays legible when the
        # encounter adds its own rune emission on top of these vertex colours.
        verts,faces,colors=[],[],[]
        x=sum(v[0] for v in outline)/len(outline)
        y=sum(v[1] for v in outline)/len(outline)
        upper=[(x+(a-x)*.57,y+(b-y)*.62,z+depth*.65) for a,b in outline]
        lower=[(a,b,z) for a,b in outline]
        for i,a in enumerate(lower):
            k=(i+1)%len(lower)
            for points,tone in (([a,lower[k],upper[k],upper[i]],tones[i%len(tones)]),
                                ([upper[i],upper[k],(x-.004,y+.008,z+depth)],tones[(i+2)%len(tones)])):
                start=len(verts)
                verts.extend(points)
                faces.append(tuple(range(start,len(verts))))
                colors.extend([rgb(tone)]*len(points))
        part(root,name,verts,faces,colors,surface,1,1)

    block("Breastplate",(0,.005,-.024),(.38,.306,.231),-.025,slate,1)
    block("Floating waist",(0,-.285,-.028),(.280,.137,.181),-.05,shadow,3)
    block("Keystone",(0,-.493,-.007),(.150,.113,.130),.08,moss,4)
    block("Recessed face",(0,.324,.090),(.207,.098,.113),-.018,shadow,6)
    block("Brow slab",(0,.434,-.003),(.245,.138,.176),-.05,slate,2)
    block("Summit stone",(0,.589,-.020),(.113,.089,.101),.17,moss,5)
    for s in (-1,1):
        block("Shoulder",(s*.423,.197,-.014),(.199,.194,.190),-s*.30,slate,s+2)
        block("Floating elbow",(s*.541,-.013,-.006),(.128,.104,.146),s*.17,shadow,s+4)
        block("Stone fist",(s*.586,-.207,.040),(.151,.161,.163),-s*.09,slate,s+6)
        for i in range(3):
            block("Knuckle",(s*(.490+i*.068),-.308+.018*i,.079),(.044,.057,.067),s*.07,shadow,i+3)
        block("Gold collar",(s*.180,.143,.194),(.163,.050,.047),s*.43,gold,1)
        cx=s*.088
        gem("Crystal eye",[(cx-.061,.351-s*.014),(cx-.036,.338-s*.009),
                            (cx+.042,.349+s*.012),(cx+.061,.357+s*.014),(cx+.029,.374+s*.007),
                            (cx-.040,.369-s*.010)],.208,.022,["71dfdf","cdfdf6","a6f7f2","ecfff1"])
        loft(root,"Chest seal",[(s*.042,-.105,.208,.003,.004),(s*.107,-.046,.222,.007,.006),
             (s*.168,-.033,.225,.006,.005),(s*.214,.010,.212,.001,.002)],
             "c6ffe5","72d5be",surface="Runes",sides=6,cuts=2)
    gem("Gold socket",[(0,-.101),(.090,-.011),(.095,.065),(.041,.164),(-.040,.163),(-.094,.067),(-.089,-.012)],
        .214,.055,["a36b28","edaf4d","ffd273","efb34e","c98630","af7731","d8973c"],"Horn")
    gem("Faceted heart",[(0,-.066),(.055,-.006),(.062,.052),(.004,.154),(-.052,.073),(-.064,.007)],
        .252,.051,["54a6a6","85dad4","dcfff4","9df3e1","6bbdbe","498f92"])


def build(stage, species=("wolf", "stag", "crane", "serpent", "golem")):
    global SPECIES
    for name in species:
        SPECIES = name
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        root=pivot("RoadWolf" if name=="wolf" else name.title())
        if name in ("wolf","stag"):
            quadruped(root,name=="stag")
            if name == "wolf":
                # Broaden the wolf's chest and lower its stance without moving the soles off the ground.
                for child in root.children:
                    child.location.z *= .84
                    child.scale.x *= 1.11
                    child.scale.z *= .84
        elif name=="golem":
            golem(root)
        elif name=="crane":
            crane(root)
        else:
            serpent(root)
        bpy.ops.export_scene.gltf(filepath=str(stage/(name+".glb")),export_format="GLB",
            export_animations=False,export_yup=True,export_vertex_color="MATERIAL")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:]
    if args[1:]:
        assert all(name in ("wolf", "stag", "crane", "serpent", "golem") for name in args[1:])
        build(Path(args[0]), args[1:])
    else:
        build(Path(args[0]))

