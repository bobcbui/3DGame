"""Original moon bridge stonework and houses for the harbor night district."""

import json
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from estate_garden_workshops import plants, pot
from estate_harbor_town import brass, cedar, endgrain, export, glass, iron, lime, oak, rope, roof, shade
from estate_harbor_town import timber, window, window_box
from estate_inn_warehouse import board_paints, canvas, cask, crate, rounded_door
from estate_market_gallery import hanging_ivy, wall_roof
from estate_roofs_library import chalk
from estate_woodland import OAK_BARK, bark_tube, foliage
import estate_craft as craft
from princess_estate import arched, beam, box, ellipse, finish, loft, mat, mesh, point


ochre_canvas = mat("Honey woven market canvas","b88c45",.94)
green_canvas = mat("Faded sage market canvas","526f58",.93)
for material in (ochre_canvas,green_canvas):
    material.use_backface_culling=False
stone = [mat("Canal limestone bridge ashlar "+c,c,.91)
         for c in ("87939c","99a6aa","a4adb2","b4b8b0")]
rock = [mat("Weathered crescent slate "+c,c,.92)
        for c in ("5c7883","778e97","899999","658691","a0aba5")]
moss = [mat("Plant growth on the crescent ledges "+c,c,.94)
        for c in ("55784f","66874f","7e9958")]
crest_leaves = [mat("Crescent crest foliage " + tint,tint,.84,glow=.042)
                for tint in ("3d644e","4e7855","63915a","7b9f60","88ac66","52794d")]
market_ashlar = [mat("Blue-gray hand dressed market stone "+c,c,.91)
                 for c in ("8996a0","a0a9ad","a7aea9","75858f")]
market_slate = [mat("Split blue slate shingle "+c,c,.82)
                for c in ("456581","587a91","608097","385773")]
leaf_colors = [mat("Layered leaf of the market oak "+c,c,.81,glow=.037)
               for c in ("385e4a","4e7547","67924f","81ab5b","95b568","608a49")]
for paint in leaf_colors:
    paint.use_backface_culling=False
hydrangea_petals = [mat("Canal hydrangea corolla "+c,c,.81,glow=.026)
                    for c in ("668dc6","83a7e3","a8bdec","a99bc9","b8a5db","dcd4eb")]
for paint in hydrangea_petals:
    paint.use_backface_culling=False
quay_leaves = mat("Silver green leaves beside the Moon Bridge path", "64844d", .85)
quay_petals = mat("Oyster white petals beside the Moon Bridge path", "e6e4d5", .79, glow=.045)
quay_disk = mat("Old gold stamens in the riverside daisies", "d9a24b", .84)
towpath_oak = mat("Weathered towpath oak", "947458", .87)
towpath_cap = mat("Grey exposed endgrain of the towpath bollard", "a78e71", .89)
towpath_hemp = [mat("Strand of weathered towpath hemp " + tint, tint, .94)
                 for tint in ("ab865c", "bf9b71", "c5a47a")]
lamp_copper = mat("Dark patinated copper on Moon Street", "5b4332", .53, .56)
lamp_trim = mat("Worn copper beads on Moon Street", "856344", .57, .44)
lamp_glass = mat("Moonbridge lantern glass", "b18356", .34, .03)


def slate_courses(x,y,z,w,d,h,tiles,camber=0.0):
    rng=random.Random(round(7041+w*91+d*117+h*11))
    vertices,faces,slots=[],[],[]
    count=max(3,round(math.hypot(w*.50,h)/.32))
    columns=max(4,round(d/.41))
    for side in (-1,1):
        normal=Vector((h*side,0,w*.50)).normalized()
        for row in range(count):
            foot=(row-.10)/count
            head=min(1.0,(row+1.12)/count)
            offset=.50*(row%2)
            for col in range(columns+(row%2)):
                low=-d*.5+(col-offset)*d/columns
                left=max(-d*.5,low)+.012+rng.uniform(-.006,.006)
                right=min(d*.5,low+d/columns)-.012+rng.uniform(-.006,.006)
                if right-left<.08:
                    continue
                cut=min(.055,(right-left)*.19)
                lip=rng.uniform(.048,.071)
                drift=rng.uniform(-.064,.052)/count
                start=len(vertices)
                rim=((left,foot+.14/count,lip-.007),(left+cut,foot+drift,lip),
                     (right-cut,foot-drift,lip+.006),(right,foot+.16/count,lip-.001),
                     (right-.008,head,.024),(left+.009,head,.026))
                for across,along,relief in rim+tuple(
                        (u,t,r-.032) for u,t,r in rim[:4]):
                    lift = h * along - 4 * camber * along * (1 - along)
                    vertices.append(point(x+side*w*.5*(1.0-along),y+lift,z+across)+normal*relief)
                skin=((0,5,4,3,2,1),(0,1,7,6),(1,2,8,7),(2,3,9,8),(0,6,5),(3,4,9))
                faces.extend(tuple(start+j for j in (face if side>0 else face[::-1])) for face in skin)
                slots.extend([rng.choices(range(4),weights=(49,27,9,15))[0]]*len(skin))
    tilework=mesh("Overlapped hand-split slate with rounded lower edges",vertices,faces,tiles[0])
    for material in tiles[1:]:
        tilework.data.materials.append(material)
    for face,slot in zip(tilework.data.polygons,slots):
        face.material_index=slot


def lower_walls(width,depth,door_x,bay_x,variant):
    rng=random.Random(1712+variant)
    box("Mortared side walls and backing",(0,1.55,0),(width,3.10,depth),stone[1],.061)
    for row in range(7):
        y=.18+row*.425
        brick=.68+.095*math.sin(row*2.1)
        edges=[-width*.50]
        x=-width*.50+brick*(.55 if row%2 else 1.0)
        while x<width*.50-.18:
            edges.append(x)
            x+=brick*rng.uniform(.79,1.24)
        edges.append(width*.50)
        openings=[]
        if y<2.51:
            openings.append((door_x,.79 if y<1.84 else .62))
        if .53<y<2.26:
            openings.append((bay_x,.52))
        for left,right in zip(edges,edges[1:]):
            intervals=[(left,right)]
            for center,radius in openings:
                cut_left,cut_right=center-radius,center+radius
                intervals=[segment for a,b in intervals for segment in
                           ((a,min(b,cut_left)),(max(a,cut_right),b)) if segment[1]-segment[0]>.09]
            for a,b in intervals:
                box("Rough split limestone wall block",((a+b)*.50,y+rng.uniform(-.014,.014),
                    depth*.50+.021),(b-a-.017,.411,rng.uniform(.091,.137)),
                    rng.choice(market_ashlar),.032)
        for edge in (-1,1):
            for side in (-1,1):
                box("Interlocked corner quoins",(edge*(width*.50+.014),y,
                    side*(depth*.50-(.204 if row%2 else .083))),
                    (.24,.396,.33 if row%2 else .21),market_ashlar[(row+edge)%3],.036)


def leaded_diamonds(x,y,z,w,h):
    for pane in (-.162,.162):
        cx=x+pane*w
        points=[(cx,y+h*.224,z),(cx-w*.145,y+h*.352,z),
                (cx,y+h*.482,z),(cx+w*.145,y+h*.352,z)]
        for a,b in zip(points,points[1:]+points[:1]):
            timber("Dark diamond leading in the upper window lights",a,b,.027,.022,oak)


def deck_grade(x, marks):
    for (a,y),(b,yy) in zip(marks,marks[1:]):
        if x<=b:
            return y+(yy-y)*min(1.,max(0.,(x-a)/(b-a)))
    return marks[-1][1]


def arch_core(marks):
    vertices,faces=[],[]
    half=13.188
    for i in range(75):
        x=-half+2*half*i/74
        low=-3.58+2.78*math.sqrt(max(0.0,1.0-(x/8.92)**2))
        top=deck_grade(x,marks)-.122
        vertices.extend(point(x,y,z) for y,z in
                        ((top,-3.01),(top,3.01),(low,3.01),(low,-3.01)))
    for i in range(74):
        for side in range(4):
            j=(side+1)%4
            faces.append((4*i+side,4*i+j,4*(i+1)+j,4*(i+1)+side))
    faces.extend(((3,2,1,0),(296,297,298,299)))
    mesh("Continuous load bearing inner stone vault",vertices,faces,stone[0])


def bridge_shell():
    plan=Path(__file__).resolve().parents[2]/"games/princess/assets/estate_harbor_plan.json"
    rows=json.loads(plan.read_text(encoding="utf-8"))["moon_street"]["bridge"]
    start, end=rows[0][0], rows[-1][0]
    crest=rows[len(rows)//2][2]
    marks=[(26.376*(row[0]-start)/(end-start)-13.188,row[2]-crest) for row in rows]
    arch_core(marks)
    for x in (-11.05,11.05):
        box("Submerged cut-stone abutment footing",(x,-4.045,0),(4.23,1.17,5.98),stone[0],.041)
    for side in (-1,1):
        for j in range(31):
            a,b=[math.pi*(j+f)/31 for f in (.025,.975)]
            inner=8.92
            ring=[(r*math.cos(t),-3.58+h*math.sin(t)) for t,r,h in
                  ((a,inner,2.78),(b,inner,2.78),(b,inner+.48,3.21),(a,inner+.48,3.21))]
            face=side*(3.067+.034*math.sin(j*1.67))
            vertices=[point(x,y,z) for z in (face-side*.34,face) for x,y in ring]
            mesh("Individually jointed pale bridge voussoir",vertices,
                 [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],stone[j%4])
        for x in (-11.40,11.40):
            for j in range(6):
                y=-3.83+(j+.5)*.47
                box("Dressed abutment quoins",(x,y,side*3.02),(1.08,.452,.23),stone[(j+1)%4],.043)
        for j in range(13):
            x=(j-6)*2.03
            y=deck_grade(x,marks)-.19
            box("Rounded projecting stone band above the bridge arch",(x,y,side*3.034),(2.015,.165,.23),stone[3],.036)
        for x in (-8.88,8.88):
            hanging_ivy(x,side*3.12,deck_grade(x,marks)-.09,1.71,418+round(x*27+side))
    export("atlas_moonbridge_single_vault")


def railing():
    for x in (-1.39,1.37):
        box("Stone parapet upright",(x,.41,0),(.22,.78,.43),stone[2],.037)
        box("Projected squared base below a bridge upright",(x,.122,0),(.29,.244,.53),stone[1],.033)
    box("Broad smooth handrail coping",(0,.836,0),(2.985,.18,.55),stone[3],.043)
    box("Low inner sill below the open masonry railing",(0,.17,0),(2.983,.223,.41),stone[1],.036)
    for x in (-.48,.48):
        box("Small chisel-marked rectangular baluster",(x,.444,0),(.231,.509,.39),stone[2],.027)
    export("atlas_moonbridge_open_stone_rail")


def quay_coping():
    box("Rounded ashlar coping with a splayed upper edge",(0,-.025,0),
        (1.00,.25,.67),stone[2],.044)
    box("Projecting lower fillet under the ashlar coping",(0,-.139,0),
        (1.0,.072,.589),stone[1],.024)
    export("atlas_moonbridge_quay_coping")


def mooring_post(driven=False):
    grain = [(0,-.18,0,.184,.176),(-.009,.04,0,.185,.168),(0,.40,-.01,.151,.160),
             (.005,.81,-.006,.149,.153),(.008,.849,0,.137,.139)]
    if driven:
        grain = [(-.028,-2.38,.024,.165,.169),(-.019,-1.42,.016,.177,.175),
                 (0,-.46,.004,.185,.178)] + grain
        driven_bollard(grain)
        return
    loft("Weathered oak bollard",grain,oak,11,False)
    loft("Rounded sawn oak endgrain",
        [(.007,.837,0,.136,.139),(.009,.861,0,.133,.135)],endgrain,11,False)
    wraps=[]
    for i in range(77):
        fraction=i/76
        angle=math.tau*fraction*3.17
        wide=.162+.015*math.sin(angle*1.76)
        wraps.append((math.cos(angle)*wide,.386+fraction*.224,math.sin(angle)*wide,.043,.039))
    loft("Three turns of heavy twisted hemp",wraps,rope,7)
    loft("Loose end tucked into the mooring knot",
        [(.139,.435,-.117,.044,.042),(.198,.495,-.096,.052,.048),
         (.201,.536,-.006,.050,.046),(.16,.484,.046,.039,.037)],rope,8)
    export("atlas_moonbridge_mooring_post")


def driven_bollard(grain):
    sides = 16
    body = loft("Oak driven into the stone embankment",grain,towpath_oak,sides,True)
    uv = body.data.uv_layers.new(name="Along the oak grain")
    for face in body.data.polygons:
        sectors = {v % sides for v in face.vertices}
        last_segment = 0 in sectors and sides-1 in sectors
        for corner in face.loop_indices:
            row, sector = divmod(body.data.loops[corner].vertex_index,sides)
            u = 1.0 if last_segment and sector == 0 else sector/sides
            uv.data[corner].uv = (u,grain[row][1])
    loft("Dressed cap with worn corners",[(.008,.835,0,.139,.138),(.009,.861,0,.13,.133)],towpath_cap,16)
    for phase, yarn in enumerate(towpath_hemp):
        helix = []
        for i in range(146):
            t = i/145
            angle = t*math.tau*3.03
            braid = t*math.tau*37+phase*math.tau/3
            radius = .171+math.cos(braid)*.019
            helix.append((math.cos(angle)*radius,.36+t*.266+math.sin(braid)*.019,
                          math.sin(angle)*radius,.018,.018))
        loft("Braided hemp following the three mooring wraps",helix,yarn,6)
    loft("Hemp end tucked beneath the lower wrap",
         [(.172,.40,.031,.028,.026),(.214,.435,.08,.032,.027),(.202,.493,.105,.030,.028),
          (.158,.51,.125,.022,.020)],towpath_hemp[1],8)
    export("atlas_moonbridge_driven_bollard")


def quay_path_rock():
    rng = random.Random(87025)
    angles = (-.11,.47,1.06,1.67,2.25,2.76,3.24,3.79,4.46,5.07,5.77)
    layers = ((-.17,1.02,.89,.04,.01),(.13,1.08,.96,.0,.0),(.47,1.02,.81,-.055,.015),
              (.69,.73,.64,-.13,.018),(.744,.38,.41,-.19,.025))
    vertices = []
    for level, (y, width, depth, x_shift, z_shift) in enumerate(layers):
        for i, angle in enumerate(angles):
            edge = .83+.17*math.sin(i*5.91)+.13*math.cos(i*2.17)
            x = x_shift + math.cos(angle)*width*edge
            z = z_shift + math.sin(angle)*depth*edge
            tilt = -.13*x+.085*z
            vertices.append(point(x,y+tilt+rng.uniform(-.049,.048)*(1.0+level*.11),z))
    part = mesh("Rounded bedding planes and chipped corners on a riverside boulder",vertices,[],market_ashlar[2])
    poly = bmesh.new()
    poly.from_mesh(part.data)
    bmesh.ops.convex_hull(poly,input=list(poly.verts),use_existing_faces=False)
    for vertex in list(poly.verts):
        if not vertex.link_faces: poly.verts.remove(vertex)
    bmesh.ops.dissolve_limit(poly,angle_limit=.19,verts=list(poly.verts),edges=list(poly.edges))
    bmesh.ops.recalc_face_normals(poly,faces=list(poly.faces))
    edges = [edge for edge in poly.edges if edge.is_manifold and edge.calc_face_angle()>.36]
    bmesh.ops.bevel(poly,geom=edges,offset=.026,segments=2,affect="EDGES",clamp_overlap=True)
    bmesh.ops.recalc_face_normals(poly,faces=list(poly.faces))
    poly.to_mesh(part.data)
    poly.free()
    finish("atlas_moonbridge_path_boulder",combine=False)


def quay_daisies():
    rng = random.Random(33971)
    grasses, leaf_faces, petals, petal_faces = [], [], [], []
    for index in range(32):
        heading = rng.random()*math.tau
        radius = rng.uniform(.03,.297)
        x, z = math.cos(heading)*radius,math.sin(heading)*radius
        side = Vector((-math.sin(heading),0,math.cos(heading)))
        base = Vector((x,-.014,z))
        lift = rng.uniform(.095,.285)
        tip = base+Vector((math.cos(heading)*lift*.42,lift,math.sin(heading)*lift*.42))
        middle = base.lerp(tip,.56)+Vector((0,lift*.17,0))
        width = rng.uniform(.011,.024)
        first = len(grasses)
        grasses.extend(point(*v) for v in (base-side*width*.35,base+side*width*.35,
                       middle+side*width,middle-side*width,middle+Vector((0,.009,0)),tip))
        leaf_faces.extend(tuple(first+i for i in face) for face in ((0,1,4),(0,4,3),(1,2,4),(3,4,5),(4,2,5)))
    for index in range(7):
        turn = index*2.399963
        x, z = math.cos(turn)*rng.uniform(.08,.29),math.sin(turn)*rng.uniform(.08,.29)
        height = rng.uniform(.16,.32)
        tip = Vector((x, height, z))
        loft("Wiry daisy stem",[(x*.66,-.025,z*.63,.007,.007),(x*.91,height*.55,z*.85,.008,.008),
             (x,height,z,.004,.004)],quay_leaves,5)
        ellipse("Raised pollen disk",tuple(tip),(.023,.012,.023),quay_disk,9)
        count = 8+index%2
        for j in range(count):
            angle = turn+j*math.tau/count
            along = Vector((math.cos(angle),rng.uniform(-.17,.24),math.sin(angle)))
            across = Vector((-math.sin(angle),0,math.cos(angle)))
            length = rng.uniform(.053,.077)
            first = len(petals)
            for travel, width, lift in ((.17,0,0),(.54,.22,.028),(.87,.19,.019),(1,0,-.03),
                                        (.83,-.20,.013),(.52,-.21,.025),(.64,0,.082)):
                petals.append(point(*(tip+length*(along*travel+across*width+Vector((0,lift,0))))))
            petal_faces.extend((first+6,first+i,first+(i+1)%6) for i in range(6))
    mesh("Soft leaves and narrow blades at the path edge",grasses,leaf_faces,quay_leaves,True)
    mesh("Folded daisy petals in white and pearl",petals,petal_faces,quay_petals,True)
    export("atlas_moonbridge_quay_daisies")


def moon_lamp(hanging=False):
    zero = -.94 if hanging else 0.0

    def seam(y, radius, cut):
        a = radius - cut
        return [point(x, zero + y, z) for x, z in ((-a, -radius), (a, -radius), (radius, -a), (radius, a),
                (a, radius), (-a, radius), (-radius, a), (-radius, -a))]

    def rim(name, courses, paint):
        verts = [v for y, radius, cut in courses for v in seam(y, radius, cut)]
        faces = [tuple(range(8))]
        for i in range(len(courses)-1):
            for j in range(8):
                n = (j+1) % 8
                faces.append(((i+1)*8+j,(i+1)*8+n,i*8+n,i*8+j))
        faces.append(tuple(reversed(range(len(verts)-8,len(verts)))))
        mesh(name,verts,faces,paint)

    rim("Stepped copper base and glass seat", ((0,.213,.031),(.038,.214,.032),(.071,.173,.022),
        (.105,.153,.019),(.133,.147,.017)),lamp_copper)
    rim("Thin copper bead above the foot", ((.102,.163,.018),(.123,.163,.018),(.137,.150,.016)),lamp_trim)
    bottom = seam(.132,.148,.017)
    top = seam(.522,.212,.021)
    verts = []
    for i in (0,2,4,6):
        verts.extend((bottom[i],bottom[i+1],top[i+1],top[i]))
    panes = mesh("Four amber glass panes with local flame coordinates",verts,
                 [(i+3,i+2,i+1,i) for i in range(0,len(verts),4)],lamp_glass)
    uv = panes.data.uv_layers.new(name="Pane coordinates")
    for loop in panes.data.loops:
        uv.data[loop.index].uv = ((0,0),(1,0),(1,1),(0,1))[loop.vertex_index % 4]
    for x in (-1,1):
        for z in (-1,1):
            beam("Tapered forged frame with round edges",(x*.142,zero+.134,z*.142),
                 (x*.205,zero+.524,z*.205),.040,lamp_copper,7)
    rim("Overhanging hammered finial roof", ((.514,.215,.024),(.537,.259,.033),(.568,.26,.033),
        (.588,.229,.026),(.655,.162,.024),(.705,.083,.014),(.743,.047,.011)),lamp_copper)
    rim("Polished bead around the roof hem", ((.541,.259,.033),(.555,.263,.034),(.570,.255,.028)),lamp_trim)
    loft("Forged finial and suspension stem",[(0,zero+y,0,r,r) for y,r in
         ((.72,.049),(.762,.049),(.807,.038),(.847,.019),(.873,.008))],lamp_copper,12)
    if hanging:
        ring=[]
        for i in range(25):
            t=math.tau*i/24
            ring.append((.005,zero+.889+math.sin(t)*.054,math.cos(t)*.045,.012,.012))
        loft("Round suspension link",ring,lamp_copper,7)
    export("atlas_moonbridge_hanging_lantern" if hanging else "atlas_moonbridge_copper_lamp")


def tilted_counter(x,z,tone):
    box("Open timber stall serving sill",(x,1.02,z+.32),(3.42,.165,.57),cedar,.034)
    for sign in (-1,1):
        px=x+sign*1.52
        box("Inset plank stall support",(px,.53,z+.38),(.18,.961,.26),oak,.024)
        timber("Rough oak corner brace below the stall ledge",(px,.59,z+.38),
               (px-sign*.51,.94,z+.38),.143,.137,oak)
        box("Pegged oak upright at the canopy wall",(px,1.40,z+.11),(.17,2.74,.20),oak,.028)
        timber("Outrigger that supports the canvas",(px,2.59,z+.11),(px,2.18,z+1.18),.136,.148,oak)
        timber("Short strut beneath the canopy arm",(px,1.89,z+.15),(px,2.22,z+.91),.122,.12,cedar)
    box("Recess behind displays in the stall",(x,1.72,z-.06),(3.34,1.38,.135),shade,.028)
    stall_canopy(x,z,tone)
    textile_panel("Loosely hung curtain behind the serving sill",x,2.29,z+.24,3.24,1.13,tone)
    textile_panel("Corner of the linen draped over the worktop",x+.39,1.105,z+.64,1.63,.40,canvas)
    for i in range(5):
        box("Spaced planks of the stall lower shelf",(x,.274,z+.12+i*.099),
            (3.28,.081,.089),cedar,.012)
    crate(x+.62,.315,z+.37,.52,.32,.42)


def stall_canopy(x,z,tone):
    vertices,faces=[],[]
    columns,slope_rows,hem_rows=49,13,5
    for row in range(slope_rows+hem_rows):
        along=min(row/(slope_rows-1),1.0)
        hem=max(0.0,(row-slope_rows+1)/hem_rows)
        for col in range(columns):
            u=col/(columns-1)
            folds=.044*math.sin(u*math.tau*3.74+along*.77)+.02*math.sin(u*math.tau*7.2)
            lip=.208+.075*math.sin(u*math.pi*8)**2
            y=2.824-.597*along-.078*math.sin(along*math.pi)+folds*along-hem*lip
            vertices.append(point(x+(u-.50)*3.74,y,z+along*1.20+hem*(.024+folds*.60)))
    for row in range(slope_rows+hem_rows-1):
        for col in range(columns-1):
            p=row*columns+col
            faces.append((p,p+1,p+1+columns,p+columns))
    mesh("Unbroken canvas with stitched folds and a scalloped front hem",vertices,faces,tone,True)


def textile_panel(title,x,y,z,width,height,tone):
    verts,faces=[],[]
    for j in range(8):
        v=j/7
        for i in range(30):
            u=i/29
            crease=math.sin(u*math.tau*5.2+v*1.29)+.41*math.sin(u*math.tau*2.3-v*3.34)
            depth=.092*crease*(.24+.76*v)
            drop=height*(v+.076*crease*v*v)
            side=width*(u-.50)*(1.0-.065*v)
            verts.append(point(x+side,y-drop,z+depth))
    for j in range(7):
        for i in range(29):
            p=j*30+i
            faces.append((p,p+1,p+31,p+30))
    mesh(title,verts,faces,tone,True)


def night_house(name,tone,variant):
    w,d=(8.0,6.60) if variant<2 else (7.65,6.20)
    z=d*.5
    door_x=(2.72 if variant==0 else -2.68) if variant<2 else 1.94
    bay_x=(1.12 if variant==0 else -1.13) if variant<2 else -1.91
    box("Splayed stone footing",(0,-.41,0),(w+.23,1.00,d+.29),chalk[2],.07)
    lower_walls(w,d,door_x,bay_x,variant)
    box("Exposed plaster upper masonry",(0,4.23,-.015),(w+.28,2.42,d+.48),lime[0],.064)
    for end in (-1,1):
        contact=end*(z+.22)
        for x in (-w*.499,-w*.24,0.0,w*.24,w*.499):
            box("Dark exposed half-timber post",(x,4.22,contact),(.21,2.32,.21),oak,.026)
        for y in (3.05,3.31,5.43):
            box("Oiled oak floor tie at the upper storey",(0,y,contact),(w+.34,.225,.232),cedar,.028)
        if end<0:
            before = set(bpy.context.scene.objects)
            for x in (-w*.28,w*.28):
                window(x,4.20,-contact+.09,1.14,1.31,False)
                craft.planter(x,3.53,-contact+.31,1.41)
                window(x,1.62,z+.14,.97,1.04,False)
            craft.turn_since(before)
            continue
        for x in (-w*.29,w*.27):
            window(x,4.26,contact+.105,1.19,1.46,True)
            leaded_diamonds(x,4.26,contact+.23,1.19,1.46)
            if x<0.0 or variant==2:
                window_box(x,3.48,contact+.31,1.60,136+variant*25+round(x))
        for x in (-w*.46,w*.47):
            timber("Old timber lintel corner brace",(x,5.26,contact+.042),
                   (x*.52,3.38,contact+.047),.159,.168,oak)
    for x in (-w*.425,-w*.22,0,w*.22,w*.425):
        timber("Bracket under the projecting upper floor",(x,2.78,z+.05),
               (x,3.17,z+.43),.153,.171,oak)
    rounded_door(door_x,.079,z+.087,1.17,1.53)
    box("Rounded blue limestone threshold",(door_x,.072,z+.233),(1.56,.16,.69),market_ashlar[1],.044)
    if variant<2:
        counter=-1.42 if variant==0 else 1.43
        tilted_counter(counter,z+.16,tone)
        crate(counter+1.24,0,z+.91,.58,.48,.52)
        cask(counter-1.13,z+1.02,.68)
        window(bay_x,1.44,z+.127,.73,1.10,False)
        leaded_diamonds(bay_x,1.44,z+.252,.73,1.10)
        window_box(bay_x,.77,z+.34,.89,361+variant*31)
        planter_x=3.54 if variant==0 else -3.51
        plants(planter_x,.065,z+.58,29,(.37,.51,1.07),755+variant,(6,7))
    else:
        arched("Blue-hour leaded window in the stone wall",bay_x,.79,z+.07,1.15,1.49,.20,glass)
        window_box(bay_x,.61,z+.30,1.62,864)
        timber("Iron lamp bracket from the recessed doorway",
               (door_x-.91,2.61,z+.047),(door_x-.91,2.54,z+.63),.10,.11,iron)
        roof(door_x,2.59,z+.25,2.91,1.79,1.12,market_slate,tile_courses=slate_courses)
    wall_roof(0,5.53,-.09,w+.93,d+.96,2.20+(variant==2)*.48,market_slate,slate_courses)
    roof(2.11 if variant==2 else -1.77,6.21,z*.37,3.29,3.41,1.40,market_slate,lime[0],slate_courses)
    box("Limestone flue above the slate roof",(2.83,6.51,-.85),(.74,2.38,.79),chalk[2],.052)
    box("Chip-faced chimney coping",(2.83,7.64,-.85),(1.02,.197,1.01),chalk[1],.047)
    for x,y in ((-w*.48,5.22),(-w*.06,3.75),(w*.48,3.59)):
        hanging_ivy(x,z+.39,y,2.30 if abs(x)>2.0 else 1.29,847+variant*87+round(x*9))
    pot(door_x+.92,z+.70,.36,.49,761+variant*83)
    craft.finial(-w*.421,7.74+(variant==2)*.48,-.09,.71)
    for side in (-1,1):
        before=set(bpy.context.scene.objects)
        for a in (-1.52,1.52):
            window(a,4.26,w*.50+.175,1.10,1.36,False)
            craft.planter(a,3.56,w*.50+.45,1.33)
            window(a,1.53,w*.50+.129,.972,1.32,False)
            craft.awning(a,2.68,w*.50+.14,1.95)
        craft.turn_since(before,side*math.pi/2)
    export(name)


def well():
    for row in range(3):
        for j in range(15):
            a=(j+.042+.5*(row%2))*math.tau/15
            b=(j+.958+.5*(row%2))*math.tau/15
            start=.018+.241*row
            verts=[point(math.cos(t)*r,y,math.sin(t)*r) for y in (start,start+.225)
                   for t,r in ((a,.98),(b,.98),(b,1.23),(a,1.23))]
            mesh("Staggered ashlar of the old well",verts,
                 [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],chalk[(j+row)%4])
    loft("Dark water visible inside the well",[(0,.22,0,.965,.965),(0,.26,0,.96,.96)],shade,28)
    for x in (-.93,.93):
        box("Stone well post shoe",(x,.82,0),(.35,.16,.40),chalk[1],.035)
        box("Pegged oak upright under the well roof",(x,1.66,0),(.199,1.71,.211),oak,.023)
        timber("Diagonal well post bracket",(x,1.89,.08),(x*.58,2.48,.08),.128,.127,cedar)
    beam("Well winding axle",(-1.08,1.88,.02),(1.08,1.88,.02),.184,endgrain,12)
    for x in (-.16,-.08,0,.08,.16):
        loft("Twisted rope wound round the well shaft",[(x-.029,1.88,.02,.103,.107),
             (x+.030,1.88,.02,.105,.105)],rope,16)
    beam("Rope to the brass-banded bucket",(0,1.86,.14),(0,.91,.186),.041,rope,9)
    loft("Tapered well bucket",[(0,.45,.17,.132,.132),(0,.50,.17,.138,.138),
         (0,.775,.17,.187,.185),(0,.795,.17,.177,.176),(0,.765,.17,.137,.140),
         (0,.52,.17,.116,.117)],board_paints[1],18)
    loft("Bronze rim on the well bucket",[(0,.745,.17,.190,.189),(0,.782,.17,.192,.190)],brass,18)
    wall_roof(0,2.49,0,2.79,2.22,.80,market_slate,slate_courses)
    plants(-1.11,.095,.36,27,(.30,.40,.69),616,(6,7))
    export("atlas_lantern_lane_roofed_well")


def verge():
    rng=random.Random(520471)
    for i in range(7):
        x=(i-3)*.49+rng.uniform(-.13,.13)
        z=.19*math.cos(x*1.5)+rng.uniform(-.17,.18)
        ellipse("Worn blue limestone among the roots",(x,.07,z),
                (.31+rng.random()*.14,.16+rng.random()*.17,.27+rng.random()*.18),
                market_ashlar[i%4],9)
        plants(x+.13,.047,z-.29,15,(.38,.32,1.45),700+i*29,(6,7))
        plants(x-.13,.035,z+.32,13,(.37,.35,1.28),531+i*11,())
    export("atlas_lantern_lane_stone_verge")


def lane_oak():
    rng=random.Random(665731)
    trunk=[(0,-.29,0,.51),(0,.27,0,.41),(-.15,1.62,.05,.31),(-.17,2.86,.21,.23),
           (.06,4.02,.20,.17),(.29,5.52,.09,.101),(.05,6.91,-.10,.034)]
    bark_tube("Forking curved oak of the market yard",trunk,OAK_BARK,.48,17)
    for i in range(5):
        theta=i*math.tau/5+rng.uniform(-.27,.27)
        a,b=math.cos(theta),math.sin(theta)
        bark_tube("Root flare under the oak",[(a*.19,.32,b*.20,.155),(a*.59,.067,b*.72,.11),
            (a*.96,-.13,b*1.05,.039)],OAK_BARK,float(i),9)
    tufts=[]
    limbs=((.25,3.4,6.2,2.83),(1.18,3.2,5.68,2.61),(2.01,2.86,6.16,3.73),
           (2.94,2.97,5.10,2.53),(3.83,3.12,5.81,3.03),(4.75,2.48,6.81,4.18),
           (5.71,2.64,6.69,3.92),(.82,1.83,7.47,4.51),(3.35,1.46,7.61,4.88))
    for i,(theta,reach,height,fork) in enumerate(limbs):
        direction=Vector((math.cos(theta),0,math.sin(theta)))
        side=Vector((-direction.z,0,direction.x))
        start=Vector((.03,fork,.12))
        bend=start+direction*(reach*.45)+Vector((0,(height-fork)*.39,0))
        tip=direction*reach+side*.16+Vector((0,height,.13))
        radius=.158 if i<6 else .114
        bark_tube("Swept tapering side branch",[(*start,radius*1.35),(*bend,radius),
            (*(bend.lerp(tip,.55)),radius*.55),(*tip,.021)],OAK_BARK,i*1.79,11)
        for j in range(4):
            base=bend.lerp(tip,.34+j*.19)
            fan=base+side*(-1 if j%2 else 1)*rng.uniform(.49,.89)
            fan+=direction*rng.uniform(.13,.46)+Vector((0,rng.uniform(.40,.93),0))
            bark_tube("Small fork carrying a spray of oak leaves",[(*base,.052),
                (*(base.lerp(fan,.56)),.037),(*fan,.009)],OAK_BARK,i+j*3.7,7)
            tufts.append((*fan,rng.uniform(.71,1.18),rng.uniform(.48,.71),rng.uniform(.78,1.18),71))
    tufts.extend(((.08,7.82,-.16,1.18,.68,1.19,112),(-.34,7.43,.86,1.04,.69,1.08,81)))
    foliage(tufts,leaf_colors,leaf_scale=.54)
    export("atlas_lantern_lane_oak")


def canal_hydrangeas():
    rng=random.Random(98741)
    leaf_verts,leaf_faces,leaf_slots=[],[],[]
    bloom_verts,bloom_faces,bloom_slots=[],[],[]
    for i in range(12):
        bearing=i*2.399963
        height=rng.uniform(.46,1.13)
        spread=rng.uniform(.21,.91)
        top=Vector((math.cos(bearing)*spread,height,math.sin(bearing)*spread*.66))
        root=Vector((top.x*.18,-.08,top.z*.17))
        bend=root.lerp(top,.47)+Vector((-.08,0,.075))
        loft("Branching hydrangea stem",
            [(*root,.021,.020),(*bend,.016,.014),(*top,.0085,.008)],leaf_colors[0],6)
        for j in range(5):
            angle=bearing+(j%2)*math.pi+(j-2)*.51
            span=rng.uniform(.23,.41)
            forward=Vector((math.cos(angle),rng.uniform(.02,.53),math.sin(angle))).normalized()
            side=Vector((-math.sin(angle),0,math.cos(angle)))
            at=root.lerp(top,.24+j*.109)+forward*.033
            tip=at+forward*span
            normal=side.cross(forward).normalized()
            if normal.y<0:
                normal=-normal
            center=at.lerp(tip,.47)+normal*span*.12
            start=len(leaf_verts)
            outline=[(0,0),(.18,.24),(.26,.29),(.38,.39),(.46,.35),(.55,.37),
                     (.64,.29),(.80,.16),(1.,0),(.81,-.18),(.65,-.27),(.51,-.39),
                     (.41,-.33),(.29,-.35),(.18,-.23)]
            leaf_verts.append(point(*center))
            leaf_verts.extend(point(*(at+(forward*u+side*v)*span)) for u,v in outline)
            leaf_faces.extend((start,start+1+j,start+1+(j+1)%len(outline)) for j in range(len(outline)))
            leaf_slots.extend([rng.randrange(1,5)]*len(outline))
        crown=rng.uniform(.17,.235)
        shade=0 if i%4 else 3
        for floret in range(39):
            azimuth=floret*2.399963+bearing
            rise=.94-1.26*floret/38
            lateral=math.sqrt(1.0-rise*rise)
            normal=Vector((math.cos(azimuth)*lateral,rise,math.sin(azimuth)*lateral))
            center=top+Vector((normal.x*crown,normal.y*crown*.79,normal.z*crown))
            tangent=Vector((-math.sin(azimuth),0,math.cos(azimuth)))
            up=tangent.cross(normal).normalized()
            size=rng.uniform(.040,.061)
            turn=rng.uniform(0,math.pi*.5)
            for lobe in range(4):
                angle=turn+math.pi*.5*lobe
                axis=tangent*math.cos(angle)+up*math.sin(angle)
                across=normal.cross(axis)
                start=len(bloom_verts)
                bloom_verts.append(point(*(center+axis*size*.48+normal*size*.26)))
                outline=((.055,0),(.36,-.37),(.80,-.42),(1.,-.19),(.99,.21),(.74,.44),(.32,.36))
                bloom_verts.extend(point(*(center+(axis*x+across*y+normal*x*x*.15)*size))
                                   for x,y in outline)
                bloom_faces.extend((start,start+1+j,start+1+(j+1)%len(outline)) for j in range(len(outline)))
                bloom_slots.extend([shade+rng.choices(range(3),weights=(29,46,25),k=1)[0]]*len(outline))
    for name,vertices,faces,slots,palette in (
            ("Serrated broad hydrangea leaves",leaf_verts,leaf_faces,leaf_slots,leaf_colors),
            ("Four lobed hydrangea florets",bloom_verts,bloom_faces,bloom_slots,hydrangea_petals)):
        part=mesh(name,vertices,faces,palette[0],True)
        for paint in palette[1:]:
            part.data.materials.append(paint)
        for face,index in zip(part.data.polygons,slots):
            face.material_index=index
    plants(0,.025,0,22,(.82,.61,1.09),8691,(6,7))
    export("atlas_moonbridge_canal_hydrangeas")


def crescent_rock():
    # The thick crest and curled tip share one closed rock shell.
    profile = [(-15.1,-3.1,-3.4,-2.9,8.8),(-15.7,3.75,-2.0,2.28,8.47),
               (-14.10,8.55,-.33,5.82,8.06),(-11.31,12.17,1.44,8.94,7.32),
               (-7.48,15.16,4.27,10.69,6.76),(-2.81,17.31,7.62,12.38,6.07),
               (2.12,17.53,10.53,13.23,5.28),(6.82,16.95,12.62,12.87,4.46),
               (11.18,15.63,14.46,11.93,3.63),(14.56,13.20,16.53,10.35,2.56),
               (17.13,10.42,17.77,8.77,1.36),(18.62,7.62,18.72,7.36,.16)]
    rng = random.Random(94052)
    sections = 48
    resolution = 7
    steps = (len(profile) - 1) * resolution
    vertices, faces, slots = [], [], []
    for i in range(steps + 1):
        ox, oy, ix, iy, depth = crest_section(profile, i / resolution)
        for j in range(sections):
            turn = math.tau * j / sections
            edge = math.cos(turn)
            scale = .5 + .5 * edge
            shelves = .26 * math.sin(i*.179 + math.sin(turn*2.3)*1.70)
            fracture = (.22*math.sin(turn*11.0+i*.31)+.15*math.sin(turn*17.0-i*.49))
            chip = .15*math.sin(turn*23.0+i*1.33)*math.sin(turn*3.0-i*.27)
            relief = (shelves+fracture+chip)*min(1.0,depth*.57)
            x = ix+(ox-ix)*scale+relief*.73
            y = iy+(oy-iy)*scale+relief*.89
            z = (depth+relief)*math.sin(turn)+.51*math.sin(i*.093)
            vertices.append(point(x,y,z))
    for i in range(steps):
        for j in range(sections):
            nxt = (j + 1) % sections
            faces.append((i*sections+j,i*sections+nxt,(i+1)*sections+nxt,(i+1)*sections+j))
            rim = math.cos(math.tau*(j+.5)/sections)
            patch = math.sin(i*.76+j*.88)*.065+math.sin(i*.23-j*.45)*.069
            moss_on_top = rim>.79+patch and resolution*3<i<resolution*10
            slots.append(len(rock)+rng.randrange(len(moss)) if moss_on_top else (i//7+j//6)%len(rock))
    faces.extend((tuple(reversed(range(sections))),tuple(range(steps*sections,(steps+1)*sections))))
    slots.extend((0,3))
    arch = mesh("Folded rim, eroded underside and solid foot of the limestone crescent",vertices,faces,rock[0],True)
    for paint in rock[1:] + moss:
        arch.data.materials.append(paint)
    for poly, slot in zip(arch.data.polygons, slots):
        poly.material_index=slot
    canopy = []
    for i in range(37):
        walk = 2.75 + i*.200
        x, y, _, _, depth = crest_section(profile,walk)
        thickness = min(1.0,depth*.45)
        for front in (-1,1):
            if front>0 and i%3==1: continue
            spread = depth*front*rng.uniform(.10,.39)
            canopy.append((x+rng.uniform(-.32,.34),y+rng.uniform(.28,.70)*thickness,spread,
                           rng.uniform(.70,1.26)*thickness,rng.uniform(.67,1.17)*thickness,
                           rng.uniform(.73,1.21)*thickness,35))
    foliage(canopy,crest_leaves,leaf_scale=.54,rng=rng)
    finish("atlas_moon_crescent_overhang",combine=False)


def crest_section(profile, distance):
    index = min(len(profile)-2,int(distance))
    t = distance-index
    bounds = [profile[max(0,index-1)],profile[index],profile[index+1],profile[min(len(profile)-1,index+2)]]
    return tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)
                 for a,b,c,d in zip(*bounds))


def fall_source_ledge():
    stations = ((-2.38,-1.87,2.67),(-1.63,.16,3.21),(-1.04,.79,3.54),(.31,1.04,3.91),
                (2.28,1.18,3.97),(4.62,.87,3.22))
    vertices, faces = [], []
    profile = (-1.0,-.80,-.59,-.40,-.20,0.0,.20,.40,.59,.80,1.0)
    count = len(profile)
    for layer in (0,1):
        for rank,(x,y,width) in enumerate(stations):
            for col,span in enumerate(profile):
                shoulder = max(0.0,abs(span)-.63)*1.48
                wobble = .12*math.cos(rank*1.73+col*.79)*math.sin(col*.71)
                height = y+shoulder+wobble if layer else y-1.49-wobble*.4
                vertices.append(point(x+wobble*.81,height,span*(width+wobble*.73)))
    deck_size = len(stations)*count
    for layer in (0,1):
        for row in range(len(stations)-1):
            for col in range(count-1):
                a = layer*deck_size+row*count+col
                boundary = (a,a+1,a+count+1,a+count)
                faces.append(boundary if layer else boundary[::-1])
    outline = [*range(count),*[i*count+count-1 for i in range(1,len(stations))],
               *range(deck_size-2,deck_size-count-1,-1),*[i*count for i in range(len(stations)-2,0,-1)]]
    for a,b in zip(outline,outline[1:]+outline[:1]):
        faces.append((a,b,b+deck_size,a+deck_size))
    part = mesh("Solid fractured rock sill under the top of the waterfall",vertices,faces,rock[1])
    bed = bmesh.new()
    bed.from_mesh(part.data)
    bmesh.ops.recalc_face_normals(bed,faces=list(bed.faces))
    edge_breaks = [edge for edge in bed.edges if edge.is_manifold and edge.calc_face_angle()>.42]
    bmesh.ops.bevel(bed,geom=edge_breaks,offset=.074,segments=2,affect="EDGES",clamp_overlap=True)
    bed.to_mesh(part.data)
    bed.free()
    finish("atlas_moon_fall_source_ledge",combine=False)


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    assets=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if assets==["flowers"]:
        canal_hydrangeas()
    elif assets==["quay"]:
        quay_coping()
        mooring_post()
    elif assets==["foreground"]:
        mooring_post(driven=True)
        quay_path_rock()
        quay_daisies()
    elif assets==["headland"]:
        crescent_rock()
        fall_source_ledge()
    elif assets==["bridge"]:
        bridge_shell()
    elif assets==["lighting"]:
        moon_lamp()
        moon_lamp(hanging=True)
    else:
        if "market" not in assets:
            bridge_shell()
            railing()
            moon_lamp()
            moon_lamp(hanging=True)
            quay_coping()
            mooring_post()
            mooring_post(driven=True)
            quay_path_rock()
            quay_daisies()
            canal_hydrangeas()
            crescent_rock()
            fall_source_ledge()
        night_house("atlas_lantern_lane_ochre_house",ochre_canvas,0)
        night_house("atlas_lantern_lane_sage_house",green_canvas,1)
        night_house("atlas_moonbridge_bank_house",None,2)
        well()
        verge()
        lane_oak()
