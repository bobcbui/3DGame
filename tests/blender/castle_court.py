"""Bake the stone arcades and furnished court behind the island castle."""
from math import cos, pi, sin, tau
import json
import random
import bpy
from mathutils import Matrix

from princess_estate import out, box, beam, ellipse, loft, arched, gable, mat, finish, point, mesh
from princess_estate import wood, wood_light, dark


def courtyard(ashlar, trim, cedar, oak):
    plan = json.loads((out / "villa_layout.json").read_text(encoding="utf-8"))
    layout = plan["district"]
    front, back = plan["keep_back"], layout["back"]
    width = plan["keep_width"] * .5
    inner, height = layout["garden_half"], layout["wall_height"]
    doors = layout["doorways"]
    labels = [mat("Court flagstone " + str(i), paint, .87) for i, paint in
              enumerate(("81929c", "a6b1b3", "b7b9ae", "ad9c87"))]
    jade = mat("Painted orchard joinery", "3f6b56", .83)
    merlot = mat("Woven dining upholstery", "87515b", .93)
    pottery = mat("Cream glazed pottery", "e3e0ce", .29)
    saffron = mat("Woven ochre trim", "d5b777", .83)
    brass = mat("Warm brass fixtures", "947449", .42, .22)
    glow = mat("Hanging amber glass", "ffd395", .46, .05, .66)
    iron = mat("Warm blued iron", "52555b", .51, .56)
    ember = mat("Forge firebed", "f07327", .58, .07, 1.4)
    fruit = [mat("Orchard fruit " + str(i), tint, .58) for i, tint in
             enumerate(("c54750", "e9a13e", "a4b957"))]
    z_mid = (front + back) * .5
    depth = front - back
    box("Continuous court foundation", (0, -.17, z_mid), (2*width, .32, depth), ashlar, .04)
    for j in range(11):
        for k in range(13):
            x = -inner + (j+.5)*2*inner/11
            z = back + (k+.5)*depth/13
            box("Worn court flagstone", (x, .016, z),
                (2*inner/11-.039, .054, depth/13-.038), labels[(j*5+k*3+j*k)%4], .028)
    box("Garden curtain", (0, height*.45, back), (2*width, height*.90, .44), ashlar, .052)
    box("Garden rear coping", (0, height*.90, back), (2*width, .24, .70), trim, .042)
    for n in range(17):
        box("Garden merlon", ((n-8)*2.23, height*.90+.50, back), (1.08, .80, .64), ashlar, .05)
    for side in (-1, 1):
        x = side*(inner+width)*.5
        box("Outer curtain", (side*width, height*.5, z_mid), (.43, height, depth), ashlar, .05)
        box("Oak arcade ceiling", (x, height-.12, z_mid), (width-inner, .26, depth), oak, .05)
        gable("Clay court roof", x, height, z_mid, width-inner+.30, depth+.38, 1.60, False, True, ashlar)
        for j in range(13):
            z = back+(j+.5)*depth/13
            box("Bevelled oak flooring", (x, .012, z), (width-inner-.14,.037,depth/13-.025),
                cedar if j%4 else oak, .012)
        for j in range(5):
            z = back+(j+.5)*depth/5
            box("Adzed arcade ceiling joist", (x, height-.27, z), (width-inner,.20,.21), wood, .027)
    for x, cuts in [(-inner, [doors[0]]), (inner, [doors[2], doors[1]])]:
        start = back
        radius = layout["door_width"]*.5
        for center in cuts:
            end = center-radius
            box("Arcade stone wall", (x,height*.5,(start+end)*.5), (.33,height,end-start), ashlar,.035)
            archway(x, center, radius, height, ashlar, trim, labels[0])
            color = merlot if x<0 else jade if center==doors[2] else labels[0]
            awning(x,center,radius,color,saffron,cedar)
            start = center+radius
        box("Arcade stone wall", (x,height*.5,(start+front)*.5), (.33,height,front-start), ashlar,.035)
    box("Shop dividing wall", ((inner+width)*.5,height*.5,layout["shop_divider"]),
        (width-inner,height,.32), ashlar,.035)

    for x,z,length,paint in [(-15.35,doors[0],4.65,merlot),(15.35,doors[1],3.5,oak),(15.35,doors[2],3.95,jade)]:
        box("Carved counter", (x,.49,z), (.99,.98,length), paint,.048)
        box("Counter top and lip", (x,1.0,z), (1.10,.08,length+.09), wood_light,.027)
        for offset in (-.41,0,.41):
            box("Counter mullion",(x-(.53 if x>0 else -.53),.49,z+offset*length),(.068,.89,.13),wood,.014)

    for x,z in layout["tables"]:
        loft("Dressed trestle", [(x,0,z,.46,.34),(x,.18,z,.42,.29),(x,.69,z,.21,.17),(x,.80,z,.38,.30)],wood,14)
        box("Dining table", (x,.805,z), (2.38,.09,1.27),cedar,.044)
        for side in (-1,1):
            box("Upholstered dining settle",(x,.44,z+side*.89),(1.55,.18,.35),merlot,.044)
            for offset in (-.58,.58):
                box("Seat trestle",(x+offset,.19,z+side*.89),(.17,.38,.36),wood,.018)
                loft("Ivory serving plate",[(x+offset,.857,z+side*.33,.145,.135),
                    (x+offset,.887,z+side*.33,.158,.145)],pottery,14)
        ellipse("Round crusty loaf",(x,.944,z),(.26,.095,.17),cedar,12)
    for offset in (-1.52,-.79,.89,1.52):
        ellipse("Green glass carafe",(-15.3,1.226,doors[0]+offset),(.135,.18,.135),jade,12)
        loft("Carafe mouth",[(-15.3,1.33,doors[0]+offset,.064,.064),
                            (-15.3,1.47,doors[0]+offset,.068,.068)],jade,10)

    forge_z=-23.43
    original = set(bpy.context.scene.objects)
    box("Masonry shop furnace",(17.57,1.09,forge_z),(2.10,2.18,2.13),ashlar,.078)
    box("Forge hood",(17.57,2.53,forge_z),(.91,.96,.84),iron,.051)
    box("Open cinder hearth",(17.57,.94,forge_z-1.08),(1.51,.72,.065),dark,.04)
    box("Luminous ember tray",(17.57,.66,forge_z-1.12),(1.39,.10,.08),ember,.024)
    for n in range(8):
        ellipse("Sooty embers",(17.57+(n-3.5)*.16,.70+.026*(n%3),forge_z-1.161),(.102,.085,.044),ember,8)
    arched("Stone forge arch",17.57,.53,forge_z-1.23,1.43,.36,.19,trim,True)
    center = point(17.57,0,forge_z)
    turn = Matrix.Translation(center) @ Matrix.Rotation(pi*.5,4,"Z") @ Matrix.Translation(-center)
    bpy.context.view_layer.update()
    for piece in set(bpy.context.scene.objects) - original:
        piece.matrix_world = turn @ piece.matrix_world
    forge_z=doors[1]
    loft("Anvil waist",[(15.35,1.042,forge_z+.53,.24,.25),(15.35,1.26,forge_z+.53,.13,.16),
        (15.35,1.43,forge_z+.53,.21,.18)],iron,10)
    box("Anvil face",(15.35,1.47,forge_z+.47),(.52,.13,.72),iron,.038)
    beam("Anvil horn",(15.35,1.45,forge_z+.71),(15.35,1.43,forge_z+1.03),.17,iron)
    beam("Hammer handle",(15.23,1.09,forge_z-1.37),(15.36,1.13,forge_z-.72),.046,cedar)
    box("Hammer head",(15.38,1.18,forge_z-.74),(.25,.11,.12),iron,.023)

    for i,z in enumerate((doors[2]-1.28,doors[2],doors[2]+1.28)):
        box("Fruit crate bottom",(15.33,1.062,z),(.86,.07,1.07),cedar,.019)
        for side in (-1,1):
            box("Ventilated crate rail",(15.33+side*.405,1.17,z),(.063,.23,1.05),wood_light,.018)
            box("Crate end grain",(15.33,1.17,z+side*.50),(.86,.23,.067),wood_light,.018)
        for row in range(4):
            for column in range(3):
                x=15.33+(column-1)*.24+sin(row+column)*.018
                y=1.191+.045*((row+column)%2)
                zz=z+(row-1.5)*.225+cos(i+column)*.021
                ellipse("Orchard fruit",(x,y,zz),(.116,.107,.111),fruit[i],10)
                beam("Fresh fruit stem",(x,y+.09,zz),(x+.017,y+.147,zz),.016,oak,6)
    for y in (1.25,1.99,2.73):
        box("Preserves shelf",(18.56,y,doors[2]),(.58,.13,4.1),cedar,.028)
        for j in range(5):
            ellipse("Ceramic preserve jar",(18.50,y+.235,doors[2]+(j-2)*.68),(.155,.185,.159),
                    pottery if j%2 else jade,12)
    for x,z in ((-12.2,-26.4),(-12.2,-34.0),(12.1,-25.9),(12.1,-34.0)):
        beam("Pendant chain",(x,4.59,z),(x,3.69,z),.042,iron,8)
        loft("Pendant bell cap",[(x,3.47,z,.28,.28),(x,3.61,z,.20,.20),(x,3.71,z,.07,.07)],brass,14)
        loft("Pendant amber glass",[(x,3.14,z,.105,.105),(x,3.30,z,.195,.195),
             (x,3.47,z,.192,.192)],glow,14)
    for z in (-26.4,-30.5):
        x=-18.72
        box("Ribbed dining wall panel",(x,1.49,z),(.18,2.91,3.06),oak,.039)
        for j in range(7):
            box("Panelled oak rail",(x+.109,1.49,z+(j-3)*.39),(.055,2.65,.075),cedar,.014)
        for y in (.43,1.62,2.76):
            box("Dining display shelf",(x+.28,y,z),(.63,.093,2.94),cedar,.027)
            for i in range(5):
                ellipse("Hand-glazed dishes on dining shelves",(x+.36,y+.189,z+(i-2)*.48),(.13,.16,.13),pottery if i%2 else merlot,11)
    garden(layout,ashlar,trim,cedar,labels)
    finish("lakeside_inner_court")


def archway(x, center, radius, height, ashlar, trim, slate):
    soffit=3.08
    for i in range(14):
        a,b=i*pi/14,(i+1)*pi/14
        pa=(center+cos(a)*(radius+.037),1.39+sin(a)*(radius+.033))
        pb=(center+cos(b)*(radius+.037),1.39+sin(b)*(radius+.033))
        frame=[pa,pb,(pb[0],soffit+.08),(pa[0],soffit+.08)]
        vertices=[point(x+depth,y,z) for depth in (-.18,.18) for z,y in frame]
        mesh("Segmented arcade arch",vertices,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(2,3,7,6)],
             trim if i in (6,7) else slate)
    box("Arcade header",(x,(height+soffit)*.5,center),(.35,height-soffit,2*radius),ashlar,.041)
    for side in (-1,1):
        box("Arcade stone foot",(x,.65,center+side*(radius+.062)),(.52,1.30,.25),trim,.030)


def awning(x, z, radius, cloth, accent, support):
    cloth.use_backface_culling = False
    accent.use_backface_culling = False
    sign = 1 if x > 0 else -1
    edge = x-sign*.96
    span=radius+.22
    for i in range(9):
        a,b=z-span+2*span*i/9,z-span+2*span*(i+1)/9
        fabric=accent if i%3==1 else cloth
        shape=[point(x,3.64,a),point(x,3.64,b),point(edge,3.21,b),point(edge,3.21,a)]
        mesh("Striped arcade awning",shape,[(0,1,2,3)],fabric)
        hem=[point(edge,3.22,a),point(edge,3.22,b),point(edge,3.11,b),
             point(edge-sign*.044,3.04,(a+b)*.5),point(edge,3.11,a)]
        mesh("Scalloped cloth edge",hem,[(0,1,2,3,4)],fabric)
    for z1 in (z-span,z+span):
        beam("Oak awning strut",(x,3.10,z1),(edge,3.20,z1),.068,support)
    beam("Front awning rod",(edge,3.23,z-span),(edge,3.23,z+span),.058,support)


def garden(layout,ashlar,trim,cedar,stone):
    planting=mat("Leaf mould and moss","67764f",.96)
    bloom=mat("Courtyard blossom","d299b5",.78)
    cyan=mat("Still fountain water","448c93",.28,.16)
    ripple=mat("Fountain ripple","a4cfc5",.39,.13)
    lawn_tones=[mat("Park grass "+color,color,.93) for color in ("547345","72974b","8eaa58")]
    flowers=[mat("Park perennial "+color,color,.83) for color in ("e0a4bf","eacd8c","dfddd6")]
    rng=random.Random(2105)
    for x,z,rx,rz in layout["lawns"]:
        lawn(x,z,rx,rz,trim,lawn_tones,flowers,rng)
    for x in (-3.35,.0,3.08):
        ivy(x,layout["back"]+.24,lawn_tones,cedar,rng)
    for x,z in layout["planters"]:
        box("Carved raised garden bed",(x,.285,z),(2.22,.57,2.22),ashlar,.07)
        box("Raised flower soil",(x,.58,z),(1.97,.044,1.97),planting,.027)
        for n in range(18):
            a=n*2.39
            sx=x+cos(a)*.83
            sz=z+sin(a)*.79
            top=.82+.089*(n%3)
            beam("Flower stem",(sx,.60,sz),(sx+.026,top,sz),.025,planting,6)
            ellipse("Courtyard blossom",(sx+.026,top,sz),(.078,.030,.079),bloom,8)
    for x,z in ((4.65,-27.5),(-4.62,-35.6)):
        for side in (-1,1):
            box("Carved stone bench foot",(x,.22,z+side*.79),(.58,.44,.23),stone[1],.043)
        for j in range(4):
            box("Varnished oak bench slat",(x-.35+j*.224,.462,z),(.185,.075,2.12),cedar,.016)
        box("Garden seat back",(x+(.43 if x>0 else -.43),.77,z),(.108,.32,2.12),wood_light,.024)
    x,z=layout["fountain"]
    loft("Fountain dressed stone plinth",[(x,0,z,1.83,1.83),(x,.17,z,1.83,1.83),
        (x,.30,z,1.70,1.70)],stone[1],34)
    for y,rad,thick,paint in [(.49,1.61,.19,trim),(.445,.69,.011,ripple),
                             (.445,1.11,.012,ripple),(.445,1.37,.012,ripple)]:
        vertices=[point(x+cos(a)*(rad+cos(b)*thick),y+sin(b)*thick*.76,z+sin(a)*(rad+cos(b)*thick))
            for a in [i*tau/36 for i in range(36)] for b in [i*tau/8 for i in range(8)]]
        polygons=[(u*8+v,((u+1)%36)*8+v,((u+1)%36)*8+(v+1)%8,u*8+(v+1)%8)
            for u in range(36) for v in range(8)]
        mesh("Fountain stone and water ring",vertices,polygons,paint,True)
    loft("Reflecting fountain surface",[(x,.434,z,1.50,1.50),(x,.440,z,1.50,1.50)],cyan,34)
    loft("Turned fountain spindle",[(x,.44,z,.26,.26),(x,.68,z,.20,.20),(x,1.24,z,.13,.13),
        (x,1.38,z,.38,.38),(x,1.47,z,.39,.39)],trim,22)
    for n in range(7):
        a=n*tau/7
        stones=[(x+cos(a)*(.20+t*.80),1.48-1.02*t*t,z+sin(a)*(.20+t*.80)) for t in (0,.2,.4,.6,.8,1)]
        for first,last in zip(stones,stones[1:]):
            beam("Water ribbon",first,last,.024,ripple,7)


def lawn(x,z,rx,rz,trim,greens,flowers,rng):
    # The shallow stone rim stays close to paving height, so the lawn is walkable.
    loft("Low limestone lawn edging",[(x,.057,z,rx,rz),(x,.117,z,rx-.021,rz-.029)],trim,32)
    loft("Shaped turf",[(x,.117,z,rx-.13,rz-.13),(x,.132,z,rx-.15,rz-.15)],greens[0],32)
    sprays=[([],[]) for _ in greens]
    for i in range(270):
        angle=rng.uniform(0,tau)
        radius=rng.random()**.5*.96
        px=x+cos(angle)*(rx-.16)*radius
        pz=z+sin(angle)*(rz-.16)*radius
        for blade in range(3):
            a=angle+blade*2.39
            xx,zz=cos(a),sin(a)
            height=rng.uniform(.055,.158)*(1.35 if radius>.66 else 1.0)
            w=rng.uniform(.016,.029)
            vertices,faces=sprays[(i//4+blade)%3]
            first=len(vertices)
            vertices.extend([point(px-zz*w,.121,pz+xx*w),point(px+zz*w,.121,pz-xx*w),
                             point(px+xx*.037,.121+height*.60,pz+zz*.037),
                             point(px+xx*.085,.121+height,pz+zz*.085)])
            faces.extend([(first,first+1,first+2),(first+1,first+3,first+2),
                          (first+2,first+1,first),(first+2,first+3,first+1)])
        if i%9==0 and radius>.45:
            height=rng.uniform(.22,.41)
            beam("Perennial stem",(px,.13,pz),(px+.035,height,pz+.021),.012,greens[0],5)
            for n in range(5):
                a=n*tau/5+angle
                ellipse("Garden petal",(px+.035+cos(a)*.041,height,pz+.021+sin(a)*.04),
                        (.031,.017,.034),flowers[i//9%3],7)
    for (vertices,faces),paint in zip(sprays,greens):
        mesh("Curved lawn blades",vertices,faces,paint)


def ivy(x,z,greens,wood,rng):
    stems=[]
    for i in range(10):
        y=.19+i*.235
        stems.append((x+sin(i*.61)*.27,y,z+.045))
    for a,b in zip(stems,stems[1:]):
        beam("Climbing ivy vine",a,b,.024,wood,5)
    for i,(px,y,pz) in enumerate(stems):
        for side in (-1,1):
            for leaf in range(3):
                dx=side*(leaf*.155+.13)
                rise=rng.uniform(.065,.22)
                cy=y+rise+leaf*.055
                vx=px+dx
                vz=pz+rng.uniform(.042,.105)
                vertices=[point(vx-.092,cy,vz),point(vx,cy-.105,vz),point(vx+.086,cy,vz),
                          point(vx+side*.076,cy+.161,vz-.013),point(vx,cy+.039,vz+.035)]
                faces=[(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
                mesh("Faceted ivy leaf",vertices,faces+[tuple(reversed(face)) for face in faces],greens[(i+leaf)%3],True)
