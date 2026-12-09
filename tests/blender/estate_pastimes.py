"""Original field equipment, specimen furniture and articulated fishing tackle."""
import math
import sys
from pathlib import Path
import bpy
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import princess_estate as a
from princess_estate import beam, box, ellipse, finish, loft, mat, mesh, point

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
oak, brass, steel = a.wood_light, a.gold, a.iron
jade = mat("Bottle-green enamel","4c7c76",.38,.16)
cream = mat("Ivory stoneware","f2dfb5",.3)
blue = mat("Underglaze indigo","477590",.31)
linen = mat("Ochre sailcloth","dbac58",.85)
reed = mat("Split cane","bb905c",.58)
leaf = mat("Garden foliage","718649",.84)
pink = mat("Rose petals","d88691",.68)
rune = mat("Turquoise mineral inlay","6de5ca",.32,.14,.48)

def pennant():
    loft("Turned ash standard",[(0,y,0,r,r) for y,r in [(0,.10),(.16,.12),(.23,.072),(2.38,.041),(2.55,.025)]],oak,16)
    beam("Banner arm",(0,2.32,0),(.83,2.32,0),.04,brass)
    for i in range(7):
        x=i*.112
        coords=[point(x+u,2.26-v*(.63-.20*(i/7)),.046*math.sin((x+u)*8)+v*.035) for u,v in [(0,0),(.115,0),(.115,1),(0,1)]]
        mesh("Woven pennant panel",coords,[(0,1,2,3)],jade if i%3 else linen)
    ellipse("Brass finial",(0,2.49,0),(.082,.12,.082),brass)
    finish("outing_standard")

def bell():
    loft("Cast bell",[(0,y,0,r,r) for y,r in [(.22,.30),(.245,.34),(.29,.31),(.33,.28),(.49,.22),(.67,.17),(.705,.09)]],brass,36)
    for h,r in [(.25,.34),(.36,.272),(.60,.20)]: loft("Turned moulding",[(0,h,0,r,r),(0,h+.025,0,r+.006,r+.006)],a.wood,36)
    ellipse("Pendulum",(0,.18,0),(.08,.082,.08),steel)
    beam("Bell hanger",(0,.69,0),(0,.91,0),.045,steel)
    finish("outing_bell")

def suspended_tackle():
    # The rail spans the coach arch's two piers. Each tether ends on a bell's hinge.
    beam("Oiled oak bell yoke",(-3.66,3.32,0),(3.66,3.32,0),.19,oak,12)
    for i,tint in enumerate((linen,jade,mat("Violet bell ribbon","987fb8",.66))):
        x=(i-1)*1.16
        box("Forged yoke strap",(x,3.32,0),(.16,.29,.27),steel,.024)
        beam("Twisted bell tether",(x,3.21,0),(x,2.335,0),.032,reed,10)
        for h in (2.37,3.16):
            ellipse("Bronze tether ferrule",(x,h,0),(.065,.052,.05),brass,14)
        box("Note colour tag",(x,2.87,.035),(.145,.26,.035),tint,.017)
    finish("outing_bell_rail")
    red=mat("Vermilion float lacquer","e15b42",.38)
    loft("Painted float keel",[(0,y,0,r,r) for y,r in [(-.15,.012),(-.09,.048),(-.008,.061),(.018,.061)]],cream,18)
    loft("Scarlet cork",[(0,y,0,r,r) for y,r in [(.018,.061),(.068,.049),(.09,.019)]],red,18)
    beam("Quill indicator",(0,.075,0),(0,.23,0),.014,cream,10)
    ellipse("Marker tip",(0,.225,0),(.021,.031,.021),red,14)
    finish("outing_float")

def rune_stone():
    loft("Fractured blue slate",[(0,0,0,.52,.41),(.04,.14,.01,.57,.43),(.02,.78,-.015,.37,.24),(-.07,1.22,0,.23,.18),(-.11,1.36,.015,.055,.085)],mat("Weathered slate","475b63",.93),8,False)
    for side in (-1,1):
        for start,end in [((0,.38,.255),(side*.20,.68,.245)),((side*.20,.68,.245),(0,1.01,.195))]:
            beam("Carved diamond inlay",start,end,.037,rune,8)
    ellipse("Seal jewel",(0,.69,.25),(.065,.11,.027),brass)
    finish("outing_runestone")

def fish(name,color,fin_color,wide):
    coat=mat(name+" pearlescent scales",color,.33,.17)
    fin=mat(name+" fins",fin_color,.54)
    verts=[];faces=[]; sides=18
    for z,w,h in [(-.50,.015,.04),(-.41,.043,.055),(-.27,.089,.12),(-.06,.14,.185),(.16,.145,.175),(.31,.105,.135),(.405,.043,.065),(.44,.009,.015)]:
        for k in range(sides):
            t=k*math.tau/sides
            verts.append(point(w*wide*math.cos(t),h*math.sin(t),z))
    for ring in range(7):
        for k in range(sides): faces.append((ring*sides+k,ring*sides+(k+1)%sides,(ring+1)*sides+(k+1)%sides,(ring+1)*sides+k))
    mesh("Tapered flank",verts,faces,coat,True)
    for s in (-1,1):
        ellipse("Luminous iris",(s*.10*wide,.043,.307),(.033,.041,.043),brass)
        ellipse("Pupil",(s*.126*wide,.043,.316),(.017,.024,.026),a.black)
        for j in range(6):
            z=-.22+j*.073
            ellipse("Lateral speckle",(s*.128*wide,.02+.025*math.sin(j),z),(.012,.022,.022),fin,10)
        coords=[point(0,0,-.43),point(0,s*.19,-.69),point(.025,s*.09,-.65),point(.015,0,-.55)]
        mesh("Forked tail",coords,[(0,1,2),(0,2,3)],fin)
        mesh("Pectoral fin",[point(s*.105,0,.10),point(s*.28,-.075,-.04),point(s*.14,-.06,-.09)],[(0,1,2)],fin)
    mesh("Dorsal fin",[point(0,.145,.06),point(0,.29,-.12),point(0,.11,-.24)],[(0,1,2)],fin)
    finish(name)

def furniture():
    for x in (-.86,.86):
        for z in (-.36,.36):
            box("Cabinet foot",(x,.24,z),(.13,.48,.13),oak,.025)
            beam("Brass mullion",(x,.50,z),(x,1.32,z),.037,brass)
    for h in [.48,1.31]:
        for z in (-.36,.36): box("Aquarium rim",(0,h,z),(1.87,.075,.09),oak,.025)
        for x in (-.87,.87): box("End trim",(x,h,0),(.105,.075,.76),oak,.025)
    box("Slate bed",(0,.48,0),(1.75,.11,.68),jade,.035)
    glass=mat("Low iron glass","91c7c5",.14)
    glass.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value=.15
    glass.diffuse_color=(.48,.77,.74,.15)
    for z in [-.35,.35]: box("Glazed panel",(0,.90,z),(1.74,.78,.012),glass,.001)
    for x in [-.87,.87]: box("Glass end",(x,.90,0),(.012,.78,.70),glass,.001)
    for i in range(8):
        x=-.73+(i%4)*.068; z=.18*math.cos(i)
        beam("Aquatic stems",(x,.52,z),(x+.055,.71+.13*math.sin(i),z),.020,leaf)
    finish("outing_aquarium")
    for x in [-.68,.68]: box("Gilt upright",(x,0,0),(.085,.85,.11),oak,.021)
    for y in [-.40,.40]: box("Moulded walnut rail",(0,y,0),(1.43,.086,.11),oak,.02)
    for y in [-.358,.358]: box("Gold slip",(0,y,.045),(1.33,.017,.023),brass,.005)
    box("Linen backing",(0,0,0),(1.32,.73,.035),linen,.01)
    finish("outing_photo_frame")

def tackle():
    loft("Wrapped grip",[(0,z,0,r,r) for z,r in [(0,.037),(.04,.041),(.28,.031),(.34,.023),(.56,.018)]],a.wood,20)
    for k in range(8):
        h=.035+k*.03
        loft("Grip binding",[(0,h,0,.038,.038),(0,h+.009,0,.037,.037)],reed,16)
    ellipse("Line spool",(.044,.28,.025),(.066,.071,.053),steel)
    beam("Reel crank",(.08,.28,.026),(.15,.32,.03),.014,brass)
    finish("outing_rod_grip")
    loft("Bamboo tip",[(0,0,0,.019,.019),(0,.36,0,.012,.012),(0,.6,0,.009,.009)],reed,14)
    loft("Ferrule",[(0,0,0,.022,.022),(0,.042,0,.019,.019)],brass,14)
    finish("outing_rod_tip")

def cargo():
    for i in range(5): box("Slatted base",(-.35+i*.175,.05,0),(.165,.075,.59),oak,.015)
    for x in [-.40,.40]:
        for z in [-.27,.27]: box("Corner strap",(x,.25,z),(.065,.50,.065),steel,.01)
    for h in [.12,.29]:
        for z in [-.28,.28]: box("Crate board",(0,h,z),(.84,.11,.06),oak,.012)
        for x in [-.39,.39]: box("End board",(x,h,0),(.06,.11,.56),oak,.012)
    for x in [-.19,.2]:
        loft("Porcelain urn",[(x,y,0,r,r) for y,r in [(.09,.09),(.15,.15),(.31,.17),(.43,.13),(.48,.065),(.55,.068),(.56,.083)]],cream,24)
        loft("Painted cobalt band",[(x,.36,0,.16,.16),(x,.38,0,.154,.154)],blue,24)
    finish("outing_porcelain")
    loft("Woven flower basket",[(0,y,0,r,r*.72) for y,r in [(0,.16),(.09,.24),(.25,.27),(.29,.26)]],oak,22)
    for i in range(11):
        x=.24*math.sin(i*2.4); z=.16*math.cos(i*2.4); h=.44+.17*(i%3)/2
        beam("Cut stem",(x*.55,.19,z*.55),(x,h,z),.012,leaf)
        for k in range(5):
            t=k*math.tau/5
            ellipse("Rose petal",(x+.035*math.cos(t),h,z+.035*math.sin(t)),(.049,.032,.045),pink if i%3 else cream,12)
        ellipse("Flower centre",(x,h+.018,z),(.029,.027,.029),brass,10)
    finish("outing_flowers")

def drinking_stag():
    # Bend the continuous neck at the withers while retaining the original head, coat and hoof geometry.
    import sculpt_beasts as beasts
    from mathutils import Matrix
    beasts.SPECIES = "stag"
    root = beasts.pivot("FieldStag")
    beasts.quadruped(root, True)
    body = next(part for part in root.children if part.name.startswith("Flanks"))
    body.shape_key_add(name="Basis")
    pose = body.shape_key_add(name="Drinking")
    pivot = point(0, .80, .24)
    for vertex in body.data.vertices:
        t = min(1, (vertex.index // 48) / 50) if vertex.index < 51*48 else float(vertex.index != 51*48)
        blend = beasts.smooth((t-.41)/.36)
        pose.data[vertex.index].co = pivot + Matrix.Rotation(1.48*blend, 3, "X") @ (vertex.co - pivot)
    bpy.ops.export_scene.gltf(filepath=str(a.out / "outing_stag.glb"), export_format="GLB",
                              export_morph=True, export_animations=False, export_vertex_color="MATERIAL")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

if "--tackle-only" in sys.argv:
    suspended_tackle()
    print("ESTATE_TACKLE_OK")
    sys.exit(0)
drinking_stag()
if "--deer-only" in sys.argv:
    print("ESTATE_STAG_OK")
    sys.exit(0)
pennant()
bell()
suspended_tackle()
rune_stone()
fish("outing_sunfish","709f98","efd099",1)
fish("outing_river_trout","607f89","b67565",.82)
furniture()
tackle()
cargo()
a.horse()
print("ESTATE_PASTIME_MODELS_OK")
