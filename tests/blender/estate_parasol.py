"""15 · estate parasol spirit. Blender 4.5 blender-launcher.exe -b
--factory-startup --python tests/blender/estate_parasol.py

Same Y-up metres, +Z forward, palette and crown pivot as estate_fauna.grove.
Arms and feet move separately. The face stays on the stalk as the cap tilts.
"""
from math import cos, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import SPECIES, DEST, parts, joint, pivot, sweep, blender, rgb

NAME, PALETTE = SPECIES[15-10]
assert NAME == "parasol"
SCARLET, CREAM, ROOT = PALETTE.split()
RUBY, PETAL, HONEY, INK = "ac243b", "fff8df", "ffbb5b", "2c1929"


def rings(part, n, layers, sample, surface="Coat", base=None, end=None):
    """Paint a continuous sheet. Optional centre vertices close the two ends."""
    buf = parts[part]

    def vertex(p, paint):
        v = Vector(blender(Vector(p)-buf.origin))
        buf.vertices.append(v)
        buf.paint.extend((*(rgb(paint) if isinstance(paint,str) else paint),1.))
        return len(buf.vertices)-1

    def face(*indices):
        buf.faces.append(indices)
        buf.surfaces.append(surface)
        for k in indices:
            x,y,z = buf.vertices[k]
            buf.uv.extend((.58*z+.18*x,.53*x-.36*y))

    if base:
        top = vertex(*base)
    for i,layer in enumerate(layers):
        first = len(buf.vertices)
        for j in range(n):
            vertex(*sample(layer,tau*j/n,j))
        for j in range(n):
            a,b = first+j, first+(j+1)%n
            if i:
                face(a-n,a,b,b-n)
            elif base:
                face(top,a,b)
    if end:
        bottom = vertex(*end)
        for j in range(n):
            face(first+j,bottom,first+(j+1)%n)


def project(part, start, direction):
    """Sample the sculpted surface once, before adding paint or eyes."""
    buf = parts[part]
    tree = BVHTree.FromPolygons(buf.vertices,buf.faces)
    axis = Vector(blender(direction))
    def hit(point, rise):
        origin = Vector(blender(Vector(point)-buf.origin))
        p = tree.ray_cast(origin-axis*start,axis)[0]
        assert p is not None, (part,point)
        return Vector((p.x,p.z,-p.y))+buf.origin-Vector(direction)*rise
    return hit


def brim(a):
    return .030*cos(3*a+.34)+.016*sin(5*a-.66)+.009*cos(8*a)+.014*cos(a)


def cap():
    joint("Head",(0,.68,0))
    # The warm rolled lip and the pale gills share the same outer course.
    # Each alternate column dives into a groove on the return to the stalk.
    layers = [
        (.082,1.145,"ff8760"),(.194,1.114,SCARLET),(.309,1.054,"e33740"),
        (.403,.973,"d82a3b"),(.470,.902,"e03736"),(.503,.856,SCARLET),
        (.527,.822,"ff7844"),(.535,.804,"ffae62"),(.531,.787,"f29047"),
        (.517,.775,RUBY),(.505,.769,"fbb55f"),
        (.477,.762,"ffedbc"),(.392,.743,"ffe6ab"),(.270,.714,"ffc77e"),(.142,.696,"d98251")
    ]
    def disc(layer,a,j):
        r,y,c = layer
        f = r/.535
        fold = sin(8*a+.42)+.42*cos(13*a-.25)
        reach = r*(1.+.010*f*fold+.010*sin(3*a))
        x = reach*sin(a)-.035*(1.-f)**2
        z = reach*cos(a)-.022*(1.-f)
        y += f**3*brim(a)
        tone = rgb(c)*(1.+.056*fold*f)
        if c in ("ffedbc","ffe6ab","ffc77e","d98251"):
            depth = .027 if j%2==0 else 0.
            if j%4==2: depth=.020
            y -= depth
            if depth==0.: tone = rgb("c45939")
        return (x,y,z),tone
    rings("Head",48,layers,disc,base=((-.035,1.15,-.022),"ff9762"),
          end=((0,.674,0),"b55839"))
    on_top = project("Head",1.4,(0,-1,0))

    def spot(a,r,w,h,big=True):
        # Broken groups of flush, cream-coloured veil remnants. The radial
        # sweep follows the cap instead of placing floating spheres on it.
        def mark(layer,t,j):
            size,lift,c = layer
            radius = size*(1.+.053*sin(t*3+a)+.079*cos(t*4+a))
            u,v = r+radius*h*cos(t), radius*w*sin(t)
            return on_top((u*sin(a)+v*cos(a),0,u*cos(a)-v*sin(a)),lift),c
        fills = [(.66,.014,PETAL),(.94,.008,CREAM),(1.,-.004,"fcaa61")]
        if not big:
            fills = [(.86,.004,"ffe695"),(1.09,-.004,"ff9c4e")]
        rings("Head",10 if big else 6,fills,mark,
              base=(on_top((r*sin(a),0,r*cos(a)),.018 if big else .008),PETAL))

    for i,(r,w,h) in enumerate([
        (.325,.074,.067),(.414,.050,.039),(.354,.078,.047),
        (.426,.048,.033),(.314,.069,.059),(.375,.045,.047),
        (.409,.072,.055),(.314,.051,.044),(.395,.083,.055)
    ]):
        a = tau*i/9-.055
        spot(a,r,w,h)
        spot(a+.27,.435 if i%2==0 else .273,.020,.016,False)
    for a in (.72,2.41,4.01,5.69):
        spot(a,.183,.026,.019,False)

    # Amber dew nests beneath the gills. One emissive surface on the cap
    # allows the pose to brighten all spores with one material.
    for j in range(0,48,4):
        a = tau*j/48
        length = .055 if j%8 else .031
        y = .747+.68*brim(a)
        x,z = .458*sin(a),.458*cos(a)
        def spore(layer,angle,k):
            d,w,c = layer
            r = w*length
            return (x+r*sin(angle),y-d*length,z+r*cos(angle)),c
        rings("Head",6,[(.29,.40,"ffdd77"),(.61,.37,"fffdea")],spore,
              "Runes",base=((x,y+.02,z),"ffab49"),end=((x,y-length,z),"ffeda3"))


def stalk():
    joint()
    # A continuous flared stalk with a soft, lobed veil at the hip.
    def shape(layer,a,j):
        y,x,z,c = layer
        fold = cos(7*a+.47)
        hem = max(0.,min(1.,(.432-y)/.090,(y-.245)/.050))
        r = 1.+hem*fold*.048
        # Keep the root low around each hip when it stretches uphill, but
        # arch it over the gap so a full stride reads from either side.
        y += max(0.,.258-y)*.79*cos(a)**2
        return (r*x*sin(a),y-.013*hem*fold,r*z*cos(a)),rgb(c)*(1.+.075*hem*fold)
    rings("Body",22,[
        (.760,.126,.139,"f2b66a"),(.689,.162,.148,"e99456"),
        (.638,.214,.181,"ecb572"),(.586,.236,.211,"fae0ad"),
        (.513,.237,.215,CREAM),(.458,.218,.195,"ffe8bc"),
        (.412,.205,.172,"f3cd9a"),(.357,.217,.188,"ffedc1"),
        (.304,.251,.209,"ffda90"),(.282,.245,.200,"ee954f"),
        (.258,.205,.160,"c06c3d"),(.217,.194,.134,"bd7446"),(.184,.174,.114,"954c38")
    ],shape,base=((0,.786,0),HONEY),end=((0,.242,0),"873335"))
    on_face = project("Body",.42,(0,0,-1))

    def lens(x,y,w,h,rows,center,lift,n=16):
        def lid(layer,a,j):
            f,d,c = layer
            px = x+w*f*cos(a)
            py = y+h*f*sin(a)
            if w>.035:
                py += (px-x)*(.10 if x>0 else -.10)
                if f>.73: py -= .005*f*sin(a)*abs(cos(a))
            tint = rgb(c)
            if c=="57ffb1":
                tint = tint.lerp(rgb("136872"),.50+.46*sin(a))
            return on_face((px,py,0),d),tint
        rings("Body",n,rows,lid,"Eye",base=(on_face((x,y,0),lift),center))

    for s in (-1,1):
        x,y = s*.101,.527
        lens(x,y,.047,.058,[(.32,.008,"142535"),(.39,.008,"16544b"),
             (.52,.007,"57ffb1"),(.74,.006,"57ffb1"),(.81,.005,"145452"),
             (.84,.005,INK),(1.,.002,INK),(1.04,-.004,"95412c")],INK,.009)
        lens(x-.010,y+.022,.009,.010,[(1.,.013,PETAL)],"ffffff",.014,8)
        lens(x+.010,y-.028,.006,.005,[(1.,.013,"acffed")],PETAL,.014,6)
        for i in range(2):
            lens(s*(.143+.023*i),.463+i*.008,.008,.005,
                 [(1.,.002,"dd713b")],"eb6647",.003,6)
    sweep([(*on_face((.041*v,.455+.012*v*v,0),.003),.0045-.0035*v*v)
           for v in (-1,-.5,0,.5,1)],"723332",sides=6,cuts=1,axis=1)


def limbs(s,label):
    joint("Arm"+label,(s*.205,.478,0))
    sweep([(s*.151,.479,0,.038,.046),(s*.225,.460,.018,.071,.075),
           (s*.286,.469,.048,.063,.059),(s*.333,.503,.084,.073,.069),
           (s*.379,.549,.114,.044,.042),(s*.405,.588,.125,.004,.009)],
          "bf3641","ffed9f",belly="782a3e",sides=10,cuts=2,axis=1)
    sweep([(s*.279,.47,.072,.029),(s*.299,.492,.120,.035),
           (s*.332,.540,.159,.003)],SCARLET,HONEY,sides=7,cuts=2,axis=1)
    key = "Fore"+label
    joint(key,(s*.137,.345,0))
    sweep([(s*.118,.338,0,.033,.040),(s*.128,.304,0,.061,.073),
           (s*.134,.240,.013,.067,.072),(s*.148,.172,-.002,.060,.060),
           (s*.154,.104,.014,.055,.056),(s*.153,.069,.018,.035,.039)],
          "dfa56c",ROOT,belly="9b4234",sides=9,cuts=1)
    joint(key+"Foot",(s*.153,.096,.020))
    def boot(layer,a,j):
        y,x,z,shift,c = layer
        return (s*(.153+.012*cos(a))+x*sin(a),y,shift+z*cos(a)),c
    rings(key+"Foot",12,[
        (.148,.053,.059,.011,"ffa555"),(.137,.068,.074,.012,"ffbc65"),
        (.117,.070,.079,.019,SCARLET),(.091,.086,.106,.034,SCARLET),
        (.066,.094,.120,.044,"df3439"),(.039,.094,.120,.043,RUBY),
        (.024,.089,.113,.042,"a33339"),(.006,.080,.103,.041,"682e35"),
        (0.,.060,.082,.042,"692732")
    ],boot,base=((s*.153,.150,.016),ROOT),end=((s*.153,0.,.042),"753339"))


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    stalk()
    cap()
    limbs(-1,"L")
    limbs(1,"R")
    root = pivot("Wildling")
    for key,piece in parts.items():
        if key.endswith("Foot"):
            leg = key[:-4]
            piece.emit(bpy.data.objects[leg],key)
            bpy.data.objects[key].location = blender(piece.origin-parts[leg].origin)
        else:
            piece.emit(root,key)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(NAME+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",export_texcoords=True)


if __name__=="__main__":
    build()
