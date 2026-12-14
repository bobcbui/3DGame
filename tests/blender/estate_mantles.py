"""Blender 4.5. Elite field marks in the local coordinates of the four original rigs."""
from pathlib import Path
import sys
import bpy
from math import sin, pi
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import DEST, GOLD, MILK, SNOW, SIDES, joint, parts, pivot, gem, quill, oval, sweep
from sculpt_beasts import rgb


def stag():
    # Banded barding following the stag's tapered rib cage. The deep
    # shoulder scallops stop clear of the independently swinging legs.
    for s in SIDES:
        for z, x, h, w in [(-.24,.20,.90,.13),(-.08,.22,.92,.14),(.10,.235,.93,.15),(.29,.246,.96,.165)]:
            for trim in (True, False):
                bow = s*(x if trim else x+.014)
                r = w if trim else w*.85
                y = h if trim else h+.017
                sweep([(s*.045,y+.205,z,.036,.016),(s*x*.84,y+.157,z,r,.053),
                       (bow,y+.068,z,r,.046),(bow*1.04,y-.064,z-.026,r*.8,.043),
                       (bow,y-.155,z-.081,.012,.015)],
                      GOLD if trim else "164751", MILK if trim else "20b49e",axis=2,surface="Horn")
            oval((s*(x+.065),h+.073,z),(.019,.026,.026),MILK,finish="Horn")
        sweep([(s*.25,.982,.27,.046),(s*.206,.966,.459,.041),(s*.102,.918,.579,.038),
               (0,.867,.614,.039)],"73412f",GOLD,surface="Horn",axis=1)
        for j in range(3):
            quill((s*.24,.97,.31-j*.1),(s*.34,1.20-j*.02,.15-j*.1),
                  .046,"0a755e","87f1cf",flat=.69)
    gem((0,.86,.635),.102,"12c3d6")


def wolf():
    # Inset each crystal into the original lowered shoulder, loin or croup.
    # Crosswise facets catch sky light; the narrow tips keep their painted ice cap.
    def shard(root, tip, width, depth, axis=0):
        a,b=Vector(root),Vector(tip)
        def ice(_,u,n,p):
            shade=round(u*4)
            dark=("172544","233476","244bb4","328ac3","a3f3fa")[shade]
            lit=("43508a","4668bb","4eaff6","88efff","eaffff")[shade]
            return rgb(dark).lerp(rgb(lit),min(1,max(0,.40+n.y*.62+n.z*.73)))
        rings=[(0,.62),(.32,1),(.53,.98),(.74,.78),(1,.012)]
        sweep([(*a.lerp(b,u),width*r,depth*r) for u,r in rings],
              "1d2b75",surface="Runes",cuts=1,sides=6,axis=axis,pattern=ice)

    for z,y,peak,lean,r in [(.37,.87,1.208,.108,.082),(.235,.845,1.35,.205,.108),
                            (.065,.802,1.216,.256,.087),(-.123,.78,1.081,.182,.066),
                            (-.294,.811,1.153,.205,.074),(-.478,.816,1.026,.19,.061)]:
        shard((0,y,z),(0,peak,z-lean),r*.81,r)
    for s in SIDES:
        for z,y,x,peak,lean,r in [(.36,.796,.294,1.091,.14,.063),(.245,.742,.387,1.19,.21,.084),
                                  (.066,.739,.365,1.073,.252,.077),(-.134,.723,.275,.958,.20,.056),
                                  (-.31,.75,.308,1.036,.247,.062)]:
            shard((s*.126,y,z),(s*x,peak,z-lean),r*.75,r)

    # Guard locks bridge the saddle and crystal sockets. Broader, paler locks fan
    # down and out from the throat, stopping above the foreleg pivots.
    def lock(a,b,c,r,tone,tip,axis=1):
        sweep([(*a,r*.65,r*.53),(*b,r,r*.58),(*c,.002,.002)],tone,tip,
              cuts=2,sides=7,axis=axis)
    for s in SIDES:
        for z,x,y,r in [(.281,.246,.862,.098),(.141,.255,.806,.087),
                        (-.060,.215,.786,.066),(-.27,.213,.816,.059),(-.406,.232,.818,.045)]:
            lock((s*(x-.103),y-.01,z+.103),(s*x,y,z),
                 (s*(x+.043),y+.056,z-.16),r,"324565","778cb0")
        for i in range(3):
            y=.907-i*.071
            lock((s*.105,y,.523),(s*(.258+i*.008),y-.020,.418-i*.022),
                 (s*(.33,.373,.348)[i],y-(.075,.10,.144)[i],(.232,.194,.235)[i]),.089-i*.005,
                 ("3e5272","708799","a3afb4")[i],("90a6c7","c7d2d3","eae5dd")[i])
        lock((s*.077,.833,.531),(s*.172,.688,.491),(s*.253,.566,.375),.098,
             "92a8af","e8e4d9",0)
        lock((s*.047,.826,.547),(s*.108,.655,.531),(s*.152,.497,.434),.103,
             "b9baa6","f2e8d3",0)
    lock((0,.793,.596),(0,.595,.54),(0,.434,.449),.093,"c4c7ae","fff5d7",0)

    # The brow shard is authored in WolfMask space, clear of the gold eyes.
    joint("FrostMark")
    shard((0,.542,.28),(0,.511,.474),.039,.046)
    for s in SIDES:
        shard((s*.017,.519,.359),(s*.086,.573,.297),.016,.024,2)


def serpent():
    # The fin moves with the animated neck. Light edge, dark membrane,
    # overlapping emerald feathers framing the snake's eyes.
    for s in SIDES:
        for j in range(6):
            u=j/5
            end=(s*(.29+.15*sin(.75*pi*u)),.14+.638*u,.11-.07*u)
            a=(s*.043,.29+u*.13,.17)
            quill(a,end,.093,"063453","58e3b1",bow=(0,.032,-.03),flat=.26,axis=1)
            quill((a[0],a[1],a[2]+.024),(end[0],end[1],end[2]+.017),
                  .017,"3fcc9e",MILK,bow=(0,.032,-.03),axis=1)
        quill((s*.109,.607,.32),(s*.23,.838,.183),.054,"0db987",GOLD)
    gem((0,.655,.349),.055,"45e49b")


def crane():
    for s in SIDES:
        for i in range(6):
            x=s*(.142+i*.014)
            z=.084-i*.085
            quill((x,1.05,z),(s*(.40-i*.021),.74+i*.092,z-.62),.105,
                  "2062ae","90edff",bow=(s*.067,.025,.0),flat=.33,axis=1)
        for j in range(3):
            quill((s*.061,1.01,-.22),(s*(.29-j*.067),1.36+j*.064,-.87-j*.15),.068,
                  "4978c1","cbfaff",bow=(s*.04,-.116,0))
        sweep([(s*.123,1.106,.255,.018),(s*.149,1.05,.288,.018),
               (s*.115,.967,.292,.014),(0,.911,.29,.016)],"164684",GOLD,axis=2,surface="Horn")
    gem((0,.904,.303),.077,"2ae7ff")


if __name__=="__main__":
    selected=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    for recipe in (stag,wolf,serpent,crane):
        if selected and recipe.__name__ not in selected: continue
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        parts.clear()
        joint("Mantle")
        recipe()
        parent=pivot("Regalia")
        for name, piece in parts.items():
            piece.emit(parent,name)
        if recipe is wolf:
            for part in parent.children:
                for face in part.data.polygons:
                    if part.data.materials[face.material_index].name=="Runes":
                        face.use_smooth=False
                part.data.update()
        bpy.ops.export_scene.gltf(filepath=str(DEST/("mantle_"+recipe.__name__+".glb")),
            export_format="GLB", export_animations=False, export_yup=True,
            export_vertex_color="MATERIAL", export_texcoords=recipe is wolf)
        print("MANTLE",recipe.__name__,flush=True)
