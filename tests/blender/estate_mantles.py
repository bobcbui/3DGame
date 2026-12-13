"""Blender 4.5. Elite field marks in the local coordinates of the four original rigs."""
from pathlib import Path
import sys
import bpy
from math import sin, pi

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import DEST, GOLD, MILK, SNOW, SIDES, joint, parts, pivot, gem, quill, oval, sweep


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
    # Blue crystal veins taper out towards the tail.
    for j in range(7):
        z=.34-j*.136
        y=.90+.055*sin(z*9.-.48)
        r=.103-.007*j
        height=.38-.038*j
        for s in SIDES:
            sweep([(s*.126,y-.14,z+.06,r*.54),(s*.184,y-.035,z,r*.76),
                   (s*(.235+height*.14),y+height*.27,z-.058,r*.61),
                   (s*(.26+height*.24),y+height*.58,z-.19,.001)],
                  "3830aa","76fbff",surface="Runes",cuts=2,sides=6)
        sweep([(0,y-.12,z+.014,r),(0,y+.048,z,r),(0,y+height*.67,z-.055,r*.77),
               (0,y+height,z-.158,.001)],"3e38ba","a6fdff",surface="Runes",cuts=2,sides=6)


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
    for recipe in (stag,wolf,serpent,crane):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        parts.clear()
        joint("Mantle")
        recipe()
        parent=pivot("Regalia")
        for name, piece in parts.items():
            piece.emit(parent,name)
        bpy.ops.export_scene.gltf(filepath=str(DEST/("mantle_"+recipe.__name__+".glb")),
            export_format="GLB", export_animations=False, export_yup=True,
            export_vertex_color="MATERIAL", export_texcoords=False)
        print("MANTLE",recipe.__name__,flush=True)
