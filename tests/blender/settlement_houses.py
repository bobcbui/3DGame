"""Bake the settlement house patterns in metres. Blender -Y is the street frontage."""
import json
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from illustrated_scenery import Sculpture, lantern

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "games/cultivation/assets"
PATTERNS = json.loads((ASSETS / "house_patterns.json").read_text(encoding="utf-8"))
GOLD, INK, PAPER = "daa95e", "513f40", "ffde9c"
STONE, LEDGE = "96938a", "d2bfa5"


def shade(color, factor):
    return "".join(f"{min(255, round(int(color[i:i+2], 16)*factor)):02x}" for i in (0, 2, 4))


def roof(s, z, w, d, rise, style, color, wood):
    # All four slopes share hip edges. The profile flattens towards the eaves.
    hip = {"hip": .30, "spire": .485, "reed": .08, "gable": .025}[style]
    lift = .10 if style == "reed" else (.48 if style == "spire" else .31)

    def at(side, u, t):
        wide = w * (.5 - hip*(1-t))
        h = z + rise*(1-t)**1.65 + lift*(abs(u)**5 if side < 2 else 1)*(.22+.78*t*t)
        if side < 2:
            return (u*wide, (-1 if side == 0 else 1)*d*.5*t, h)
        return ((-1 if side == 2 else 1)*wide, u*d*.5*t, h)

    for side in range(4):
        if side >= 2 and style in ("gable","reed"):
            # The gable end is a timber and plaster wall under the bargeboards.
            for j in range(6):
                a, b = j/6, (j+1)/6
                quad = [at(side,-1,a),at(side,1,a),at(side,1,b),at(side,-1,b)]
                s.surface(quad,[(0,1,2,3) if side==2 else (3,2,1,0)],"dcc7a0")
            s.curve([at(side,0,j/6) for j in range(7)],.085,wood,6)
            continue
        count = max(8, round((w if side < 2 else d) / (.31 if style == "reed" else .42)))
        for i in range(count):
            u, v = (2*i/count-1, 2*(i+1)/count-1)
            tint = shade(color, (.98, 1.04, .94, 1.00, 1.06)[(i+side)%5])
            path = [at(side, u, j/6) for j in range(7)]
            for j in range(6):
                quad = [path[j], at(side, v, j/6), at(side, v, (j+1)/6), path[j+1]]
                order = (3, 2, 1, 0) if side in (0, 3) else (0, 1, 2, 3)
                s.surface(quad, [order], tint)
            if side < 2 or abs(u) < .98:
                s.curve(path, .042 if style == "reed" else .062, shade(tint, 1.22), 6)
        # Tiled roofs have a stepped shadow under the last course.
        if style != "reed":
            lip = [at(side, j/8, .96) for j in range(-8, 9)]
            s.curve(lip, .055, shade(color, .79), 6)
        edge = [at(side, j/8, 1) for j in range(-8, 9)]
        s.curve(edge, .13, wood, 8)
        s.curve([(x, y, h+.065) for x, y, h in edge], .071, shade(color, 1.30), 7)
        # Close the underside of projecting eaves so they read from street level.
        for a, b in zip(edge, edge[1:]):
            soffit = [a, b, (b[0]*.75, b[1]*.68, z-.20), (a[0]*.75, a[1]*.68, z-.20)]
            # A separate back face keeps the normals of the thin soffit independent.
            for face in [(0,1,2,3), (3,2,1,0)]:
                s.surface(soffit, [face], shade(wood, .83))
    for end in (-1, 1):
        for side in (0, 1):
            path = [at(side, end, j/8) for j in range(9)]
            s.curve(path, .105, shade(color, 1.3), 8)
            x, y, h = path[-1]
            if style in ("hip", "spire"):
                s.curve([(x,y,h), (x+end*.19,y*1.025,h+.10), (x+end*.31,y*1.045,h+.41)], .075, GOLD)
    ridge = [at(0, j/8, 0) for j in range(-8,9)]
    s.curve(ridge, .135, shade(color, 1.35), 9)
    if style == "spire":
        s.drum(0,0,[(z+rise,.24),(z+rise+.23,.29),(z+rise+.44,.12),(z+rise+.78,.025)], GOLD, 12)


def moulding(s, x, y, z, width, depth, height, color):
    """A front-facing timber fillet with a broad face, sloped lip and flat back."""
    cut = min(width*.16, height*.16, depth*.32)
    def section(distance, inset):
        a,b = width*.5-inset, height*.5-inset
        return [(x-a,distance,z-b),(x+a,distance,z-b),(x+a,distance,z+b),(x-a,distance,z+b)]
    s.rings([section(y+depth*.5,0),section(y-depth*.5+cut,0),section(y-depth*.5,cut)],color)


def window(s, x, y, z, width, wood, variant):
    moulding(s,x,y,z,width,.14,1.46,INK)
    moulding(s,x,y-.08,z,width-.18,.07,1.27,PAPER)
    for i in (-1,0,1):
        moulding(s,x+i*width*.32,y-.145,z,.055,.055,1.29,wood)
    for k in (-.50,-.33,.34,.50):
        moulding(s,x,y-.15,z+k,width-.13,.055,.047,wood)
    if variant:
        pts = [(x+u,y-.18,z+v) for u,v in [(0,.33),(.26,0),(0,-.33),(-.26,0),(0,.33)]]
        s.curve(pts,.028,wood,5)
    s.box(x,y-.11,z-.78,width+.24,.29,.11,wood)


def door(s, x, y, base, wood, accent):
    s.box(x,y,base+1.38,2.04,.19,2.76,INK)
    for side in (-1,1):
        cx = x+side*.45
        s.box(cx,y-.13,base+1.33,.86,.14,2.58,wood)
        s.box(cx,y-.21,base+.60,.68,.055,.81,shade(wood,1.17))
        s.box(cx,y-.21,base+1.93,.66,.055,.84,accent)
        for k in (-.21,0,.21):
            moulding(s,cx+k,y-.25,base+1.93,.033,.033,.82,GOLD)
        s.bulb(x+side*.14,y-.29,base+1.16,.064,.048,.068,GOLD,8)
    s.box(x,y-.09,base+2.78,2.32,.31,.17,wood)


def front(s, width, depth, base, story, height, palette, variant, side):
    y, wood = -depth/2-.035, palette["wood"]
    bays = 3 if width < 10 else 5
    for i in range(bays):
        x = width*((i+.5)/bays-.5)
        if side==0 and story == 0 and i == bays//2:
            door(s,x,y,base,wood,palette["accent"])
        elif side and (i+story+side)%3==0:
            for sign in (-1,1):
                s.rod((x,y-.04,base+.46),(x+sign*width/bays*.43,y-.04,base+height-.3),.065,wood,n=5)
        elif side and i%3==1:
            s.box(x,y,base+height*.54,1.13,.15,1.42,shade(wood,1.19))
            for dz in (-.46,.46):
                s.box(x,y-.11,base+height*.54+dz,1.20,.10,.10,wood)
        else:
            window(s,x,y,base+height*.54,min(1.75,width/bays*.75),wood,variant)
    for i in range(bays+1):
        x = width*(i/bays-.5)
        s.box(x,y+.02,base+height/2,.18,.21,height,wood)
        s.box(x,y-.055,base+height-.23,.42,.34,.21,shade(wood,1.14))
        # Cantilever brackets carry the lintel out towards the eave. Keep their
        # ends behind the fascia so the walkable footprint stays the same.
        if i == 0 or i == bays or (side == 0 and i in (1, bays-1)):
            top = base + height
            s.rod((x,y-.08,top-.49),(x,y-.43,top-.16),.085,shade(wood,.91),.069,n=6)
            s.box(x,y-.24,top-.12,.27,.58,.12,shade(wood,1.22))
    s.box(0,y,base+.34,width,.16,.13,wood)


def facade(s, width, depth, base, story, height, palette, variant, side):
    first = len(s.points)
    front(s,width,depth,base,story,height,palette,variant,side)
    if side:
        turn = math.pi*side/2
        c, t = round(math.cos(turn)), round(math.sin(turn))
        s.points[first:] = [(x*c-y*t,x*t+y*c,z) for x,y,z in s.points[first:]]


def balcony(s, width, depth, base, wood, accent):
    y = -depth*.5
    s.box(0,y-.53,base,width+.25,1.35,.22,wood)
    for side in (-1,1):
        x = side*(width/2-.16)
        s.rod((x,y,base-1.03),(x,y-1.08,base-.11),.11,wood,n=7)
        s.box(x,y-.60,base+.88,.11,1.16,.13,wood)
    for i in range(15):
        x = (i/14-.5)*(width-.22)
        s.box(x,y-1.12,base+.49,.10,.13,.94,wood)
    for h in (.28,.92):
        s.box(0,y-1.12,base+h,width+.13,.16,.11,accent if h<.4 else wood)


def awning(s, width, depth, base, accent, variant):
    y = -depth/2
    span = width*.81
    for i in range(9):
        x0, x1 = span*(i/9-.5), span*((i+1)/9-.5)
        tint = accent if i % 2 == variant else "f6dfab"
        pts = [(x,y-v,base+h) for v,h in [(0,3.22),(.78,3.10),(1.75,2.83)] for x in (x0,x1)]
        hem = [(x0,y-1.75,base+2.60),((x0+x1)/2,y-1.75,base+2.47),(x1,y-1.75,base+2.60)]
        s.surface(pts+hem,[(0,2,3,1),(2,4,5,3),(4,6,7,8,5)],tint)
    for x in (-span*.5,span*.5):
        s.rod((x,y-.06,base+2.02),(x,y-1.74,base+2.85),.07,INK,n=6)


def workshop(s, w, d, wood, tile):
    # A single pitched smith's bay shelters the bellows and anvil beside the door.
    x, y = -w*.31,-d*.5
    for k in range(12):
        a,b = x-1.85+k*.31,x-1.85+(k+1)*.31
        s.surface([(a,y,3.55),(b,y,3.55),(b,y-1.96,2.89),(a,y-1.96,2.89)],
                  [(3,2,1,0)],shade(tile,1+.045*(k%3)))
        s.rod((a,y,3.55),(a,y-1.96,2.89),.051,shade(tile,1.23),n=6)
    for cx in (x-1.65,x+1.65):
        s.box(cx,y-1.80,1.47,.18,.20,2.94,wood)
    s.box(x,y-1.80,2.87,3.76,.24,.20,wood)
    s.drum(x,y-.99,[(0,.47),(.65,.41),(.74,.47)],"77583e",10)
    s.box(x,y-.99,.90,.85,.39,.34,"626870")
    s.rod((x-.36,y-.99,.97),(x-.86,y-.99,1.0),.18,"6f7482",.045)
    s.box(x+.89,y-.57,.46,.55,.64,.82,"996a46")


def cloth_rack(s,w,d,wood,accent):
    for i,color in enumerate([accent,"e7be82","849c91"]):
        x,y = w*.38-i*.48,-d*.5-1.22
        pts = [(x+k*.10,y-.035*math.cos(k*2),z-.04*math.sin(k))
               for z in (3.74-i*.13,4.89) for k in range(5)]
        for k in range(4):
            face=(k,k+1,k+6,k+5)
            for side in (face,face[::-1]):
                s.surface(pts,[side],color)
    s.box(w*.29,-d*.5-1.24,4.93,1.95,.13,.13,wood)


def build(key, p, variant):
    s = Sculpture()
    w,d = p["width"]*(1+.065*variant),p["depth"]
    wood, accent = p["wood"], p["accent"]
    tile = shade(p["tile"], 1+.11*variant)
    base = 1.40 if key == "stilt" else .30
    if key == "stilt":
        for x in (-w*.43,0,w*.43):
            for y in (-d*.42,d*.42):
                s.drum(x,y,[(-1.70,.25),(.08,.26),(.22,.21),(base,.17)],wood,10)
        for x in (-w*.43,w*.43):
            s.rod((x,-d*.42,-.22),(x,d*.42,1.28),.11,wood)
    else:
        s.box(0,0,-.76,w+.30,d+.30,2.03,STONE,.10)
    s.box(0,0,base-.10,w+.42,d+.42,.23,LEDGE)
    steps = 8 if key == "stilt" else 2
    for i in range(steps):
        h = (i+1)*base/steps
        s.box(0,-d/2-(steps-i)*.31,h/2-.06,2.46,.43,h+.12,shade(LEDGE, .91 if i%2 else 1))
    floors = p["storeys"] + int(variant and key=="inn")
    for story in range(floors):
        height = 3.56 if story == 0 else 3.03
        if story==1 and key=="inn":
            # A narrower upper hall rises out of a broad, tiled lower skirt.
            roof(s,base-.16,w+1.3,d+1.30,1.08,"hip",tile,wood)
            w,d = w*.82,d*.79
            base += .73
        if story and key == "tower":
            roof(s,base-.18,w+1.36,d+1.32,1.23,"hip",tile,wood)
            w,d = w*.85,d*.85
            base += .90
        s.box(0,0,base+height/2,w,d,height,p["wall"],.05)
        for side in range(4):
            facade(s,w if side%2==0 else d,d if side%2==0 else w,base,story,height,p,variant,side)
        if story and key in ("inn","tower","weaver"):
            balcony(s,w,d,base+.02,wood,accent)
        if story==0 and key in ("shop","weaver"):
            awning(s,w,d,base,accent,variant)
        if story==0 and key=="forge":
            workshop(s,w,d,wood,tile)
        if story==1 and key=="weaver":
            cloth_rack(s,w,d,wood,accent)
        if story==0 and key=="bamboo":
            for col in (-1,1):
                for unit in range(3):
                    x,y = col*(w*.5-.11*unit),-d*.5-.09*(unit%2)
                    s.drum(x,y,[(.28,.11),(3.83,.083)],"ad935d",8)
                    for knot in range(5):
                        h = .61+knot*.62+unit*.06
                        s.drum(x,y,[(h,.115),(h+.058,.113)],"826d4e",8)
        if story==0 and key in ("inn","shop","weaver","tower"):
            for side in (-1,1):
                lantern(s,side*w*.37,-d/2-.56,base+2.88)
                s.box(side*w*.37,-d/2-.32,base+3.37,.14,.79,.14,wood)
        s.box(0,0,base+height-.08,w+.42,d+.40,.26,wood)
        s.box(0,0,base+height+.045,w+.48,d+.45,.095,shade(wood,1.32))
        base += height
    roof(s,base+.16,w+1.63,d+1.72,p["rise"],p["roof"],tile,wood)
    if key == "forge":
        x,y = w*.32,d*.17
        s.box(x,y,4.31,1.04,1.12,8.62,"ae8068",.09)
        for i in range(9):
            s.box(x,y,5.5+i*.36,1.09,1.18,.085,"d3a888")
        s.box(x,y,8.54,1.34,1.41,.22,shade(tile,.85))
        s.box(x,y,8.67,.76,.84,.05,INK)
    if key in ("cottage","bamboo"):
        for side in (-1,1):
            x,y = side*w/3,-d/2-.31
            s.box(x,y,1.19,1.60,.49,.36,shade(wood,1.10))
            for i in range(8):
                px = x+(i-3.5)*.18
                h = 1.54+.23*math.sin(i*2.1+side)
                s.rod((px,y,1.34),(px+.08,y,h),.047,"6d874e",.025,n=5)
                s.bulb(px+.08,y,h,.10,.085,.10,("df998e","f9d3a0","91a35f")[i%3],7)
    return s


def market_roof():
    model = Sculpture()
    roof(model,0,12.55,9.52,2.10,"hip","4d7781","855845")
    model.export(ROOT,"cultivation","market_roof",ASSETS/"houses")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    market_roof()
    if "--roof-only" in sys.argv:
        sys.exit(0)
    for key, pattern in PATTERNS.items():
        for variant in range(2):
            build(key, pattern, variant).export(ROOT,"cultivation",f"house_{key}_{variant}",ASSETS/"houses")
