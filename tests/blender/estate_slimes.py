"""Island slimes. Blender 4.5, metre scale, faces +Z with Y up in Godot.

The flexible skirt is part of the closed bell. Only the top ornament pivots
separately. Marks and eyes use the bell's rest space in slime.gdshader.
"""
import sys
from math import pi, sin, cos
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import DEST, SIDES, joint, parts, pivot, section, oval, sweep
from sculpt_beasts import blender, rgb, smooth

STYLES = [
    ("dew_slime", "16777a 38c897 b9ed63", .53, .89, 6),
    ("tide_slime", "4843b6 218adf 5de8ec", .57, .84, 8),
    ("ember_slime", "822a5c e2493a ffb245", .60, .94, 5),
]


def bell(colors, width, height, petals):
    low, mid, top = map(rgb, colors.split())
    mesh = parts["Body"]
    profile = [(0,.001),(.006,.52),(.05,.857),(.152,.99),(.30,.984),
               (.59,.877),(.832,.652),(.97,.337),(1,.001)]
    sides, rings = 48, 25
    for k in range(rings):
        v = k/(rings-1)
        y, radius = section(profile,v)
        for i in range(sides):
            a = i*2*pi/sides
            wave = cos(a*petals+.28*sin(3*a))
            pulse = (1-smooth(y*2.02))*smooth(y*14)
            r = width*radius*(1+.078*wave*pulse)
            p = Vector((r*sin(a),height*y-.032*wave*pulse,.91*r*cos(a)-.06*y*y))
            mesh.vertices.append(Vector(blender(p)))
            # A dark contact band and a reflected wave winding under the bell.
            t = y+.052*sin(a*3+.27)+.021*sin(a*8-.9)
            color = low.lerp(mid,smooth(t*1.91)).lerp(top,smooth((t-.45)*1.8))
            color *= .79+.21*smooth(y*5.)
            mesh.paint.extend((*color,1))
            if k:
                j = (i+1)%sides
                b = (k-1)*sides
                mesh.faces.append((b+i,b+j,b+j+sides,b+i+sides))
                mesh.surfaces.append("Coat")
                u0, u1 = i/sides, (i+1)/sides
                prior = (k-1)/(rings-1)
                mesh.uv.extend((u0,prior,u1,prior,u1,v,u0,v))
    mesh.faces.extend([tuple(reversed(range(sides))),tuple(range((rings-1)*sides,rings*sides))])
    mesh.surfaces.extend(["Coat","Coat"])
    mesh.uv.extend([0.,0.]*2*sides)


def blade(a, start, reach, rise, width, arch, base, tip, crease=None):
    """Swept leaf with a contrasting midrib and a slightly folded edge."""
    x,y,z=start
    def at(t, ridge=0.):
        length=reach*t
        return (x+sin(a)*length,y+rise*t+arch*4*t*(1-t)+ridge,z+cos(a)*length)
    shape=[(0,.14),(.28,.76),(.51,1.),(.78,.712),(1,.017)]
    axis=0 if abs(cos(a))>.60 else 2
    sweep([(*at(t),width*w,width*w*.236) for t,w in shape],base,tip,sides=10,cuts=3,axis=axis)
    if crease:
        sweep([(*at(t,.226*w*width),.009*w) for t,w in shape],crease,tip,sides=6,cuts=3,axis=axis)


def sprig(y):
    joint("Crown",(0,y,-.05))
    sweep([(0,y-.06,-.053,.033),(-.047,y+.081,-.06,.024),
           (-.013,y+.215,-.077,.015)],"338155","cced6a",sides=10)
    blade(1.84,(-.031,y+.069,-.058),.445,.135,.149,.097,"288654","ccea5f","edffc8")
    blade(-1.32,(-.032,y+.086,-.055),.305,.289,.138,.061,"238760","93de52","e4f4aa")
    blade(-2.71,(-.016,y+.093,-.048),.285,.255,.106,.054,"198b64","cee963")
    # Five white tepals circle a warm yellow centre at the leaf fork.
    for i in range(5):
        a=2*pi*i/5+.11
        sweep([(-.041,y+.077,.016,.014),(-.041+.074*sin(a),y+.077+.074*cos(a),.029,.047,.023),
               (-.041+.117*sin(a),y+.077+.117*cos(a),.056,.016,.012)],
              "ffe4a5","fffceb",sides=9,cuts=3,axis=2)
    oval((-.041,y+.076,.056),(.052,.052,.031),"ffc04d",n=14)
    oval((.235,y+.328,-.14),(.043,.051,.045),"b1ffdd",n=10)


def tide(y):
    for s in SIDES:
        # Soft trailing pectoral fins and a pair of pearls.
        for j in range(3):
            blade(s*(2.16+.246*j),(s*.48,.412-.046*j,-.016),
                  .36-.027*j,.174-.115*j,.104-.006*j,.047,"2953b9","9ef5f7","72ddea")
        oval((s*.662,.546,-.144),(.039,.045,.039),"d0faff",n=10)
    joint("Crown",(0,y,-.04))
    # Asymmetric curl of foam, like a breaking wave above the forehead.
    sweep([(-.044,y-.07,-.083,.157,.124),(-.151,y+.094,-.087,.116,.093),
           (-.097,y+.254,-.091,.083,.071),(.051,y+.340,-.086,.063,.051),
           (.194,y+.309,-.064,.045,.046),(.253,y+.218,-.022,.004,.006)],
          "3170cd","adfcff",sides=16,cuts=5,axis=2)
    oval((.081,y+.17,-.022),(.091,.091,.091),"a4f7f2",n=16)
    for i in range(6):
        a=i*pi/3+.09
        blade(a,(.0,y-.037,-.04),.234,.082,.083,.013,"3457ad","88ffeb")


def ember(y):
    joint("Crown",(0,y,-.06))
    # Split dark petals around a glowing, twisting flame. Two offset tiers.
    for i in range(7):
        a=i*2*pi/7+.2
        blade(a,(0,y-.071,-.067),.364,.208+.122*sin(a*2),.139,-.013,
              "392547","bc4b48","ffbc62")
        blade(a+.25,(0,y-.044,-.059),.216,.232+.08*cos(3*a),.078,-.009,
              "a13639","ffac3d")
    sweep([(0,y-.006,-.074,.117),(.061,y+.114,-.06,.146,.103),
           (.007,y+.24,-.055,.094),(-.068,y+.36,-.069,.069),
           (-.045,y+.47,-.10,.036),(.053,y+.57,-.11,.002)],
          "d63c2d","ffdf6d",sides=12,cuts=3)
    for s in SIDES:
        for j in range(2):
            x=s*(.278-.151*j)
            z=.027-.135*j
            h=y+.305+j*.171
            sweep([(x,h-.054,z,.002),(x,h,z,.037),(x+.01,h+.083,z,.002)],
                  "f86826","ffe593",sides=5,cuts=1)


def build(style, trim):
    name, colors, width, height, petals=style
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    parts.clear()
    joint()
    bell(colors,width,height,petals)
    trim(height)
    root=pivot("IslandSlime")
    for part,buf in parts.items():
        buf.emit(root,part)
    bpy.ops.export_scene.gltf(
        filepath=str(DEST/(name+".glb")),export_format="GLB",
        export_animations=False,export_yup=True,export_vertex_color="MATERIAL",
        export_cameras=False,export_lights=False,export_texcoords=False)


if __name__=="__main__":
    for style,trim in zip(STYLES,[sprig,tide,ember]):
        build(style,trim)
