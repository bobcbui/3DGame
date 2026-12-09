"""Original stone-and-timber lakeshore landmarks for the estate."""

from math import cos, pi, sin, sqrt, tau
from pathlib import Path
import random
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from princess_estate import arched, beam, box, finish, loft, mat, mesh, point
from mathutils import Matrix, Vector

rng = random.Random(378451)
stone = [mat("Lake-grey dressed stone", color) for color in ("939da1","adadab","bcb6a8","8c979a")]
cap = mat("Pale bridge coping", "dbd5c2")
woods = [mat("Oiled oak frame", color) for color in ("644c3c","775d48","856756")]
plaster = [mat("Lime plaster", color) for color in ("e9dfc1","ead6b6","d9d9bf")]
clay = [mat("Sun-warmed clay tile", color) for color in ("ad5744","bf684d","9d493b","b05d47")]
glass = mat("Smoky lake glass", "4d6674", .48)
iron = mat("Dark bronze ironwork", "575654", .48, .28)
leaf = [mat("Oak foliage "+color, color,.82) for color in ("396a40","548443","6a9845","85ae4d","a5bf5a","b6ca6b")]
for material in leaf:
    material.use_backface_culling = False
    material.node_tree.nodes.get("Principled BSDF").inputs["Specular IOR Level"].default_value=.24
canopy = mat("Oak crown vertex paint", "ffffff", .86)
slate = mat("Shore limestone vertex paint", "ffffff", .93)
for material, layer in ((canopy, "TreeTint"), (slate, "StoneTint")):
    vertex_color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex_color.layer_name = layer
    material.node_tree.links.new(vertex_color.outputs["Color"],
                                 material.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])


def roof(x,y,z,w,d,h):
    # Nested roof bands give the red silhouettes a readable eave and ridge from across the lake.
    for face in (-1,1):
        for row in range(7):
            t,u = row/7,(row+1)/7
            for col in range(8):
                a = x-w*.5+w*col/8
                b = a+w/8+.025
                roof_plane = [(a,y+h*t,z+face*d*.5*(1-t)),(b,y+h*t,z+face*d*.5*(1-t)),
                              (b,y+h*u,z+face*d*.5*(1-u)),(a,y+h*u,z+face*d*.5*(1-u))]
                verts = [point(*p) for p in roof_plane] + [point(a,y,z) for a,y,z in
                         [(a,y+h*t-.12,z+face*d*.5*(1-t)),(b,y+h*t-.12,z+face*d*.5*(1-t)),
                          (b,y+h*u-.12,z+face*d*.5*(1-u)),(a,y+h*u-.12,z+face*d*.5*(1-u))]]
                mesh("Lapped roof tile", verts, [(0,1,2,3),(7,6,5,4),(4,5,1,0),(3,2,6,7),(0,3,7,4),(1,5,6,2)],rng.choice(clay))
            y0,z0 = y+h*t,z+face*d*.5*(1-t)
            beam("Raised pantile ribs", (x-w*.5,y0+.025,z0), (x+w*.5,y0+.025,z0),.065,clay[(row+1)%len(clay)],6)
        beam("Oak eaves",(x-w*.52,y-.09,z+face*d*.49),(x+w*.52,y-.09,z+face*d*.49),.16,woods[1],6)
    beam("Clay ridge cap",(x-w*.5,y+h+.03,z),(x+w*.5,y+h+.03,z),.18,clay[1],8)


def window(x,y,z,sign=1):
    box("Deep sill",(x,y-.56,z+sign*.06),(1.46,.16,.43),cap,.028)
    box("Leaded casement",(x,y,z),(1.10,1.09,.15),glass,.04)
    for offset in (-.57,0,.57):
        box("Window muntin",(x+offset,y,z+sign*.10),(.095,1.23,.09),woods[0],.014)
    for offset in (-.60,0,.60):
        box("Window rail",(x,y+offset,z+sign*.105),(1.24,.087,.09),woods[1],.012)


def cottage(x,z,w,d,h,base=.15,variant=0):
    box("Stone ground floor",(x,base+h*.21,z),(w,h*.42,d),stone[variant%len(stone)],.12)
    box("Jetty plaster",(x,base+h*.70,z),(w+.25,h*.57,d+.22),plaster[variant%len(plaster)],.11)
    for sign in (-1,1):
        face = z+sign*(d*.5+.14)
        for y in (base+h*.43,base+h*.95):
            box("Continuous sill beam",(x,y,face),(w+.32,.23,.22),woods[variant%len(woods)],.025)
        for offset in (-.49,-.20,.20,.49):
            box("Oak frame post",(x+offset*w,base+h*.71,face),(.22,h*.57,.25),woods[0],.025)
        for side in (-1,1):
            beam("Inset diagonal brace",(x+side*w*.47,base+h*.50,face),(x+side*w*.22,base+h*.91,face),.13,woods[1],6)
            window(x+side*w*.18,base+h*.70,face+sign*.06,sign)
        for k in range(3):
            box("Ashlar footing strip",(x,base+.29+k*.42,face-sign*.065),(w+.18,.10,.27),stone[(k+variant)%len(stone)],.03)
    box("Arched oak entry",(x,base+.96,z+d*.50+.07),(1.36,1.89,.14),woods[0],.09)
    box("Entry lintel",(x,base+2.01,z+d*.50+.13),(1.62,.24,.37),cap,.025)
    roof(x,base+h,z,w+.90,d+.80,max(2.0,w*.29))
    chimney_x=x+w*.29
    box("Chimney stack",(chimney_x,base+h+1.18,z-d*.25),(.80,3.10,.92),stone[1],.05)
    box("Chimney weather cap",(chimney_x,base+h+2.76,z-d*.25),(1.06,.23,1.12),cap,.035)


def tower(x,z,w,h,roofed):
    # Taper the ashlar base between its plinth and bracketed lantern room.
    loft("Tapered tower wall",[(x,-.6,z,w*.58,w*.58),(x,.4,z,w*.57,w*.57),
         (x,3,z,w*.50,w*.50),(x,h-1.2,z,w*.46,w*.46),(x,h,z,w*.51,w*.51)],stone[1],4,False)
    box("Corbel course",(x,h-.92,z),(w+.54,.55,w+.54),cap,.08)
    for t in (-1,1):
        for y in (h*.32,h*.64):
            window(x,y,z+w*.36*t,t)
        for course in range(5):
            box("Belfry ashlar belt",(x,1.3+course*(h-2.4)/5,z+t*w*.36),(w*.71,.15,.18),stone[course%4],.03)
    if roofed:
        box("Open lantern storey",(x,h+.79,z),(w*.83,1.68,w*.83),woods[0],.10)
        loft("Red bell roof",[(x,h+1.62,z,w*.73,w*.73),(x,h+2.27,z,w*.61,w*.61),
             (x,h+5.98,z,w*.13,w*.13),(x,h+6.62,z,.09,.09)],clay[1],4,False)
        beam("Roof finial",(x,h+6.53,z),(x,h+7.82,z),.12,iron)
    else:
        for s in (-1,1):
            for i in range(4):
                box("Stone merlon",(x+w*(i-1.5)*.27,h+.59,z+s*w*.43),(w*.17,1.14,.74),cap,.05)


def grain_mill():
    x, z = 15.2, -14.5
    loft("Rubble windmill base",[(x,-.15,z,3.3,3.3),(x,2,z,3.05,3.05),
         (x,10.8,z,2.42,2.42)],stone[0],12,False)
    loft("Mill cap",[(x,10.35,z,2.85,2.85),(x,11.4,z,2.30,2.30),
         (x,14.5,z,.17,.17)],clay[0],12,False)
    hub = (x,10.5,z-2.57)
    beam("Windmill axle",(x,10.5,z-1.8),hub,.63,woods[0],12)
    canvas = mat("Windmill flax canvas", "d9c9ae", .92)
    canvas.use_backface_culling = False
    for blade in range(4):
        angle = blade*tau/4 + .29
        def sail(rim, cross):
            return (hub[0]+cos(angle)*rim-sin(angle)*cross,
                    hub[1]+sin(angle)*rim+cos(angle)*cross,hub[2]-rim*.055)
        beam("Oak sail spar",sail(0,0),sail(7.25,0),.20,woods[0])
        corners = [sail(2.3,.12),sail(7.1,.10),sail(7.1,1.55),sail(2.3,.72)]
        mesh("Stretched linen sail",[point(*p) for p in corners],[(0,1,2,3)],canvas)
        beam("Outer sail frame",corners[2],corners[3],.10,woods[0])
        for rim in (2.3,3.6,4.9,6.1,7.1):
            beam("Sail batten",sail(rim,.06),sail(rim,.72+(rim-2.3)*.173),.082,woods[0])


def hamlet():
    # Three rooflines frame a square belfry and a smaller lakeside gate.
    box("Limestone terrace",(0,-.55,2),(47.8,1.22,30),stone[0],.15)
    for x,z,w,d,h,y,variant in [
        (-15,-5,8,7,6.6,1.15,0), (-5,-7,8.5,9,8.4,1.1,1), (7,-7.3,9,7,7.4,1.2,2),
        (16,-3,7,6.3,6.8,.8,0), (-14,6,8.3,6.5,5.9,.2,1), (-3,5.8,8.2,6.1,5.2,.2,2),
        (9,7,8.7,6.8,6.4,.2,0), (18,7.5,6.6,6.1,5.0,.2,2),
    ]:
        cottage(x,z,w,d,h,y,variant)
    tower(-6,-14,5.7,17.9,True)
    tower(-21,12,4.82,7.3,False)
    tower(22.5,12,4.82,8.6,True)
    tower(-22,-11,4.6,6.6,False)
    grain_mill()
    for side in (-1,1):
        x=side*13.2
        box("Low lake curtain wall",(x,1.77,13),(18,4.4,1.45),stone[2],.06)
        box("Coping and walk",(x,4.02,13),(18.1,.36,1.87),cap,.072)
        for n in range(8):
            box("Curtain merlon",(x+(n-3.5)*2.25,4.51,13.5),(1.03,.75,.85),cap,.045)
        for n in range(4):
            box("Watch wall ashlar",(x,1.31+n*.83,-12.9),(17.6,.80,1.40),stone[(n+1)%4],.048)
        box("Watch wall coping",(x,4.40,-12.9),(17.6,.29,1.62),cap,.046)
        for n in range(7):
            box("Watch wall merlon",(x+(n-3)*2.45,4.82,-13.23),(.92,.77,.69),stone[n%4],.04)
    for depth in (-10,-4,2,8):
        for x in (-22.9,23.1):
            box("Side terrace wall",(x,1.34,depth),(.92,3.88,6.05),stone[0],.08)
            box("Side coping",(x,3.35,depth),(1.20,.28,6.06),cap,.05)
    finish("lakeside_lookout_hamlet")


def bridge():
    # Open masonry barrel vaults with voussoirs, layered deck and slim parapets.
    for span in (-11.5,0.0,11.5):
        width=4.85
        for row in range(20):
            t0,t1 = pi*row/20,pi*(row+1)/20
            def edge(t, outside):
                return span+(width+outside)*cos(t), -4.85+(3.25+outside)*sin(t)
            a,b,c,d = edge(t0,0),edge(t1,0),edge(t1,.53),edge(t0,.53)
            verts=[point(x,y,z) for z in (-2.65,2.65) for x,y in (a,b,c,d)]
            mesh("Cut voussoir",verts,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(3,2,6,7),(1,5,6,2),(0,3,7,4)],stone[row%len(stone)])
            x0,y0=d
            x1,y1=c
            verts=[point(x,y,z) for z in (-2.46,2.46) for x,y in ((x0,y0),(x1,y1),(x1,-.53),(x0,-.53))]
            mesh("Stepped ashlar spandrel",verts,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(3,2,6,7),(1,5,6,2),(0,3,7,4)],stone[2])
    for x in (-16.65,-5.75,5.75,16.65):
        box("Tapered cutwater pier",(x,-4.92,0),(1.24,5.62,5.25),stone[0],.14)
        loft("Rounded pier footing",[(x,-7.3,0,1.18,3.1),(x,-2.45,0,.69,2.65)],stone[1],12)
    box("Heavy deck string course",(0,-.36,0),(35.1,.46,5.64),cap,.08)
    box("Flagstone roadway",(0,-.105,0),(35.0,.20,5.47),stone[2],.035)
    for row in range(34):
        x=-17.0+row*1.02
        for z in (-1.82,0,1.82):
            box("Individual road flagstone",(x,.003,z),(1.0,.065,1.80),stone[(row+(z>0))%4],.017)
    for side in (-1,1):
        z=side*2.67
        box("Solid parapet",(0,.38,z),(35,.68,.25),stone[2],.038)
        box("Rounded coping",(0,.78,z),(35.16,.16,.39),cap,.045)
        for x in [-17,-11.5,-5.75,0,5.75,11.5,17]:
            box("Ashlar parapet pier",(x,.48,z),(.48,.94,.49),stone[1],.06)
            box("Pillar cap",(x,.99,z),(.59,.15,.59),cap,.05)
    finish("lakeside_ashlar_bridge")


def oak_bark():
    bark=mat("Oak bark grooves", "64503b", .88)
    width,height=192,384
    image=bpy.data.images.new("Painted oak bark",width,height,alpha=False)
    pixels=[]
    for row in range(height):
        v=2.0*pi*row/height
        for column in range(width):
            u=2.0*pi*column/width
            fissure=sin(u*19+.57*sin(v*2+u*8)+.37*sin(v*5-u*3))
            ridge=max(0.0,fissure)**2
            fracture=max(0.0,-fissure)**9
            grain=sin(u*41+v*7)*cos(v*13-u*11)
            weather=.50+.24*sin(u*5+v*3)+.16*cos(u*12-v*4)
            pixels.extend((.38+.10*ridge-.092*fracture+.036*weather+.022*grain,
                           .293+.081*ridge-.064*fracture+.030*weather+.019*grain,
                           .217+.051*ridge-.049*fracture+.022*weather+.015*grain,1.0))
    image.pixels.foreach_set(pixels)
    image.pack()
    texture=bark.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image=image
    bark.node_tree.links.new(texture.outputs["Color"],bark.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
    return bark


def oak(name="lakeside_round_oak", sunlit=False):
    local=random.Random(166701)
    bark=oak_bark()
    colors=leaf
    if sunlit:
        colors=[mat("Sunlit orchard oak "+c,c,.80)
                for c in ("528146","679649","7eab50","9abb5b","aec766","bfd279")]
        for shade in colors:
            shade.use_backface_culling=False

    bark_parts=[
        loft("Tapered oak trunk",[(0,-.17,0,.61,.54),(.09,.35,0,.45,.36),(.17,1.47,.02,.37,.30),
             (-.04,2.66,.16,.32,.25),(-.40,3.84,.26,.25,.19),(-.36,5.21,.26,.14,.13),
             (-.18,6.82,.16,.043,.048)],bark,16)
    ]
    for root in range(6):
        yaw=root*tau/6+local.uniform(-.32,.32)
        x,z=cos(yaw),sin(yaw)
        arch=local.uniform(.71,1.07)
        bark_parts.append(loft("Flared running root",[(x*.22,.51,z*.22,.23,.16),
                             (x*arch*.61,.15,z*arch*.61,.16,.111),(x*arch,-.02,z*arch,.058,.035)],bark,9))
    clusters=[]
    for index,(yaw,reach,top,origin) in enumerate([
        (.13,3.75,5.0,2.64),(1.28,3.40,6.38,3.46),(2.35,3.62,5.27,3.16),
        (3.23,3.50,6.92,4.35),(4.16,3.62,5.47,3.14),(5.18,2.97,6.30,3.92),
        (.82,1.75,7.48,4.65),(2.62,1.22,7.86,5.21),(4.78,1.75,7.14,4.88)
    ]):
        x,z=cos(yaw),sin(yaw)
        start=(-.13,origin,.13)
        elbow=(x*reach*.39,(origin+top)*.5-.13,z*reach*.41)
        shoulder=(x*reach*.74,top-.81,z*reach*.72)
        tip=(x*reach,top,z*reach)
        radius=.165 if index<6 else .113
        bark_parts.append(loft("Tapered oak scaffold limb",
            [(*start,radius*1.29,radius),(*elbow,radius,radius*.84),
             (*shoulder,radius*.59,radius*.46),(*tip,.016,.019)],bark,11))
        for sign in (-1,1):
            end=(tip[0]-sin(yaw)*sign*local.uniform(.49,.98),top+local.uniform(.40,1.01),
                 tip[2]+cos(yaw)*sign*local.uniform(.62,1.05))
            bark_parts.append(loft("Forked secondary twig",[(*shoulder,.078,.066),(*end,.014,.013)],bark,7))
            clusters.append((end,(local.uniform(.87,1.17),local.uniform(.61,.90),local.uniform(.88,1.18))))
        clusters.append((tip,(local.uniform(1.24,1.49),local.uniform(.71,.95),local.uniform(1.05,1.39))))
    for j,part in enumerate(bark_parts):
        uv=part.data.uv_layers.new(name="Bark UV")
        sides=len(part.data.polygons[0].vertices)
        for face in part.data.polygons:
            spans_seam={0,sides-1}.issubset({i%sides for i in face.vertices}) and len(face.vertices)==4
            for loop_id in face.loop_indices:
                index=part.data.loops[loop_id].vertex_index
                u=index%sides
                if spans_seam and u==0:
                    u=sides
                uv.data[loop_id].uv=(u/sides+j*.113,part.data.vertices[index].co.z*.29+j*.23)
    clusters.append(((-.19,7.58,.12),(1.43,.89,1.44)))
    for seed,(at,size) in enumerate(clusters):
        crown_cluster(at,size,seed,local,colors,sunlit)
    if sunlit:
        bpy.context.view_layer.update()
        tilt=Matrix(((1.08,0,.159,0),(0,1,0,0),(0,0,.94,0),(0,0,0,1)))
        for part in bpy.context.scene.objects:
            part.matrix_world=tilt @ part.matrix_world
    finish(name)


def crown_cluster(center,size,seed,local,colors=leaf,sunlit=False):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=1,location=point(*center))
    cluster=bpy.context.object
    cluster.name="Irregular oak foliage"
    cluster.data.materials.append(canopy)
    brightness = []
    for vertex in cluster.data.vertices:
        x,y,z=vertex.co
        ripple=.125*sin(x*7.0+y*2.9+seed)*sin(y*8.3+z*4.2)+.064*sin(11.0*z-5.0*x+seed*.65)
        brightness.append(max(0,min(1,.47+.43*z+ripple*1.9)))
        r=.80+ripple
        vertex.co=(x*size[0]*r,y*size[2]*r,z*size[1]*r)
    cluster.data.update()
    paint = cluster.data.color_attributes.new(name="TreeTint", type="FLOAT_COLOR", domain="POINT")
    for sample, light in zip(paint.data,brightness):
        if sunlit:
            sample.color = (.118+.249*light,.185+.280*light,.056+.078*light,1)
        else:
            sample.color = (.071+.221*light,.123+.248*light,.042+.064*light,1)
    for face in cluster.data.polygons:
        face.use_smooth = True
    # Curved leaves overlap in sprays on the exterior while preserving gaps between the branches.
    sprays=[([],[]) for _ in colors]
    for spray in range(56):
        angle=spray*2.399963+seed*.31
        y=1.0-2.0*(spray+.5)/56
        ring=sqrt(max(0.0,1.0-y*y))
        r=local.uniform(.83,1.06)
        base=Vector((center[0]+cos(angle)*ring*size[0]*r,center[1]+y*size[1]*r,
                     center[2]+sin(angle)*ring*size[2]*r))
        for j in range(2):
            heading=angle+local.uniform(-1.23,1.23)
            pitch=local.uniform(-.67,.55)
            forward=Vector((cos(heading)*cos(pitch),sin(pitch),sin(heading)*cos(pitch)))
            across=forward.cross(Vector((0.0,1.0,0.0))).normalized()
            up=across.cross(forward)
            length=local.uniform(.14,.31)
            height=max(0.0,min(1.0,y*.37+.52+local.uniform(-.26,.27)))
            vertices,faces=sprays[min(len(colors)-1,int(height*len(colors)))]
            start=base+across*((j-.5)*.124)+up*local.uniform(-.07,.09)
            offset=len(vertices)
            for along,width,curl in ((0,0,0),(.37,.38,.008),(.78,.29,.025),(1.0,0,.065),
                                    (.71,-.28,.024),(.33,-.39,.009),(.52,0,.15)):
                position=start+length*(forward*along+across*width+up*curl)
                vertices.append(point(*position))
            for k in range(6):
                faces.append((offset+k,offset+(k+1)%6,offset+6))
    for i,(vertices,faces) in enumerate(sprays):
        if vertices:
            mesh("Oak leaf sprays",vertices,faces,colors[i])


def limestone():
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1)
    rock = bpy.context.object
    rock.name = "Water-worn limestone"
    rock.data.materials.append(slate)
    paint = rock.data.color_attributes.new(name="StoneTint", type="FLOAT_COLOR", domain="POINT")
    for vertex, color in zip(rock.data.vertices,paint.data):
        x, y, z = vertex.co
        band = sin(8.4*z+2.6*x+1.2*sin(y*4.2))
        grain = cos(23.0*x+17.4*y-20.0*z)*sin(24.1*y+8.3*z)
        shell = 1.0+.075*sin(5.3*x+6.2*y-2*z)+.047*band+.012*grain
        vertex.co = (x*1.45*shell+.22*z,y*1.09*shell-.16*z,
                     max(-.28,min(z*.70,.59))+.036*band+.027*x)
        pale = max(0,min(1,.57+.24*z+.10*band+.055*grain))
        color.color = (.19+.39*pale,.225+.39*pale,.27+.36*pale,1)
    for face in rock.data.polygons:
        face.use_smooth = True
    rock.data.update()
    finish("lakeside_limestone")


def shore_gate():
    blue = mat("Dyed blue wool", "384f7e", .92)
    amber = mat("Embroidered wheat", "d4ac5c", .88)
    for material in (blue, amber):
        material.use_backface_culling = False
    for side in (-1,1):
        x = side*3.85
        box("Gate tower plinth",(x,.06,0),(3.14,1.6,2.92),stone[0],.14)
        for course in range(11):
            width = 2.82 - course*.025
            for stripe in range(3):
                width_of_stone = width/3
                box("Split ashlar block",(x+(stripe-1)*width_of_stone,.70+course*.51,0),
                    (width_of_stone-.024,.49,2.48+(stripe%2)*.055),stone[(course+stripe)%4],.041)
        box("Corbelled walkway",(x,6.17,0),(3.13,.35,2.91),cap,.08)
        for z in (-1.1,1.1):
            for offset in (-.94,0,.94):
                box("Stone battlement",(x+offset,6.68,z),(.48,.74,.49),stone[1],.05)
        for front in (-1,1):
            z=front*1.40
            beam("Wrought banner bar",(x-.75,5.29,z),(x+.75,5.29,z),.11,iron)
            polygon=[(x-.56,5.20,z),(x+.56,5.20,z),(x+.49,3.01,z),(x,2.62,z),(x-.49,3.01,z)]
            mesh("Pointed blue wool pennant",[point(*p) for p in polygon],[(0,1,2,3,4)],blue)
            crest=[(x,4.73,z+front*.014),(x+.23,4.33,z+front*.014),
                   (x,3.90,z+front*.014),(x-.23,4.33,z+front*.014)]
            mesh("Embroidered lozenge",[point(*p) for p in crest],[(0,1,2,3)],amber)
    # Keep the full vaulted opening walkable.
    box("Keystone gallery",(0,5.90,0),(5.2,.75,2.12),stone[0],.055)
    for z in (-1.08,1.08):
        arched("Quarried entrance arch",0,.04,z,4.45,3.23,.44,stone[2],opening=True)
    for i in range(14):
        lo,hi=i*pi/14,(i+1)*pi/14
        a=(2.22*cos(lo),3.27+2.22*sin(lo))
        b=(2.22*cos(hi),3.27+2.22*sin(hi))
        vertices=[point(x,y,z) for z in (-1.05,1.05) for x,y in [a,b,(b[0],5.72),(a[0],5.72)]]
        mesh("Vault spandrel",vertices,[(0,1,2,3),(7,6,5,4),(4,5,1,0),(2,6,7,3)],stone[i%4])
    finish("lakeside_shore_gate")


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    if "oak" in sys.argv:
        oak()
        print("ESTATE_OAK_OK")
        return
    hamlet()
    bridge()
    oak()
    limestone()
    shore_gate()
    print("ESTATE_LAKEFRONT_MODELS_OK")


if __name__ == "__main__":
    main()
