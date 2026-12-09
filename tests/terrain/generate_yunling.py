"""Generate the Yunling terrain heightfield and ground masks. Uses only the Python standard library."""
import json
import math
import struct
import zlib
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "games/cultivation/assets"
TRAILS = json.loads((ASSETS / "yunling_trails.json").read_text())
SPRING = json.loads((ASSETS / "sect_spring.json").read_text())
TRAILS.append(SPRING["return_trail"])
SUMMIT = json.loads((ASSETS / "yunling_snow_summit.json").read_text())
BRIDGE = json.loads((ASSETS / "yunling_chain_bridge.json").read_text())
BRIDGE_SEGMENT = tuple((x,z,y) for x,y,z in (BRIDGE["start"], BRIDGE["end"]))
SEGMENTS = [(a, b) for trail in TRAILS for a, b in zip(trail, trail[1:])]
X0, Z0, STEP, NX, NZ = -154, -310, 2, 155, 124
TRAIL_CELL = 16
SEA, BED = -2.1, -7.0
# Half-width and centre of each cross section, ordered north to south.
SHORES = [(-310, 0, -20), (-296, 44, -17), (-282, 89, -8), (-255, 124, -3),
          (-228, 140, -6), (-198, 132, 0), (-172, 113, 8), (-150, 92, 5),
          (-130, 75, 1), (-112, 40, 2), (-96, 17, 0), (-80, 9, 2), (-64, 0, 2)]
PEAKS = [(-83,-178,40,47,48), (-63,-214,40,40,58), (-97,-232,30,35,57),
         (-52,-258,42,32,52), (-13,-277,34,23,43), (48,-256,37,30,52),
         (90,-218,44,44,52), (78,-172,30,41,32), (-42,-145,35,30,25),
         (-94,-272,23,22,77), (-67,-148,30,30,80),
         (-54,-138,14,21,104), (-34,-149,17,24,85), (-95,-183,18,23,67)]


def smooth(a, b, value):
    t = min(1, max(0, (value-a)/(b-a)))
    return t*t*(3-2*t)


def mix(a, b, t):
    return a + (b-a)*t


def shore(x, z, trail_distance):
    for (za, wa, ca), (zb, wb, cb) in zip(SHORES, SHORES[1:]):
        if za <= z <= zb:
            t = (z-za)/(zb-za)
            width = mix(wa, wb, t)
            ripple = min(1, width/28)*(3.3*math.sin(z*.12)+2*math.sin(z*.27+x*.037))
            west = smooth(-32,-53,x)
            skirt = 15*math.exp(-((z+278)/18)**2) + 26*math.exp(-((z+139)/29)**2) + 9*math.exp(-((z+124)/10)**2)
            central = width-abs(x-mix(ca,cb,t))+ripple
            mainland = central+west*skirt
            previous = central+(skirt if x < -35 else 0)
            # The southern ridges end at two offset headlands with an inlet between them.
            headland = -20
            for cx,cz,rx,rz,lean in [(-69,-133,25,29,.36),(-43,-130,19,27,-.28)]:
                across,along = x-cx-lean*(z-cz),z-cz
                radius = math.hypot(across/rx,along/rz)
                headland = max(headland,(1-radius)*min(rx,rz)+.85*math.cos(z*.46+x*.29))
            # Keep the original coast margin at the historic stair and switchback bearings.
            blended = mix(previous,max(mainland,headland),smooth(5,15,trail_distance))
            return min(blended,z-Z0,-64-z)
    return -20


def trail_sample(x, z, segment):
    (ax, az, ah), (bx, bz, bh) = segment
    dx, dz = bx-ax, bz-az
    t = min(1, max(0, ((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz)))
    return (x-ax-t*dx)**2 + (z-az-t*dz)**2, mix(ah, bh, t)


@lru_cache(None)
def nearby_segments(column, row):
    x, z = (column+.5)*TRAIL_CELL, (row+.5)*TRAIL_CELL
    distances = [math.sqrt(trail_sample(x,z,seg)[0]) for seg in SEGMENTS]
    # Across a tile, the gap between two distances can change by at most its diagonal.
    # Four extra metres cover every segment eligible for the hairpin grade blend.
    limit = min(distances) + TRAIL_CELL*math.sqrt(2) + 4
    return [seg for seg,d in zip(SEGMENTS,distances) if d <= limit]


def closest_trail(x, z):
    segments = nearby_segments(math.floor(x/TRAIL_CELL),math.floor(z/TRAIL_CELL))
    samples = [trail_sample(x,z,seg) for seg in segments]
    nearest, grade = min(samples)
    if nearest < 36:
        # Blend neighbouring grades so the inside of a hairpin has no vertical seam.
        neighbors = [(math.exp(-(d-nearest)*.35), y) for d,y in samples if d-nearest < 16]
        grade = sum(w*y for w,y in neighbors) / sum(w for w,_ in neighbors)
    return nearest**.5, grade


def spring_x(z):
    return 8 + 2.8*math.sin((-196-z)*.115)


def spring_basin(x, z, height):
    pool = SPRING['pool']
    px, pz = pool['center']
    rx, rz = pool['radii']
    radius = math.hypot((x-px)/rx, (z-pz)/rz)
    bed = pool['level']-3.35 + 4.35*smooth(.2,1.06,radius)
    # A shingle tongue at the eastern entrance shelves into the swimming hole.
    east = smooth(.44,.86,(x-px)/rx)*(1-smooth(.28,.85,abs(z-pz)/rz))
    bed = mix(bed, pool['level']-.18+3.9*(radius-.96),east*smooth(.55,.85,radius))
    height = mix(bed, height, smooth(1.08,1.75,radius))
    source = SPRING['brook'][0]
    if source[1] < z < source[1]+5:
        head = math.hypot(x-source[0],z-source[1])
        height = mix(source[2]-.40,height,smooth(1.4,5.5,head))
    rows = SPRING['brook'] + SPRING['falls']
    station_z=z-.88*max(-2,min(2,x+94))*smooth(-194,-198,z)
    for a,b in zip(rows, rows[1:]):
        if b[1] <= station_z <= a[1]:
            t = (station_z-a[1])/(b[1]-a[1])
            lateral = abs(x-mix(a[0],b[0],t))
            width = mix(a[3],b[3],t)
            # Model the lip and the sloping rock under the water ribbon.
            across = (x-mix(a[0],b[0],t))/max(width,.35)
            # A sinuous dark channel runs between gravel shelves. Even the deepest
            # midstream samples stay shallow enough to wade on this mountain path.
            thalweg = math.exp(-((across+.29*math.sin(z*.22))/.65)**2)
            bar = (.5+.5*math.cos((z+145)*.38))*(1-smooth(.2,.95,abs(across-.42)))
            depth = .29 + .45*thalweg - .14*bar
            floor = mix(a[2],b[2],t) - (depth if z >= -197 else 1.55)
            if z > -190:
                # Build a continuous hillside under the seaward bank before cutting
                # the channel so that the meltwater cannot hang above a low valley.
                apron = floor+1.1-.12*lateral-.035*lateral*lateral
                head = smooth(source[1]+2,source[1]-4,z)
                height = mix(height,max(height,apron),head*(1-smooth(10,18,lateral)))
            bank = floor + 1.9*smooth(width+.30, width+2.65, lateral)
            height = mix(bank,height,smooth(width+.75,width+4.65,lateral))
            break
    return height


def limestone_summits(x, z, floor):
    # Elliptical buttresses with an off-centre crown and a broken bench below it.
    # The coordinates are metres in the walkable survey, including the eastern cirque.
    for cx,cz,rx,rz,yaw,base,rise in [
        (-80,-166,19,11,.40,35,50), (-89,-177,13,19,-.55,37,56),
        (-35,-138,16,9,-.54,41,56), (-20,-153,8,14,-.63,19,46),
        (-103,-259,18,10,.32,31,48), (43,-250,27,16,-.77,25,33),
        (64,-250,19,15,-.46,22,42), (76,-258,19,16,-.25,20,30),
        (104,-221,19,22,.68,20,33), (-22,-199,14,16,-.46,13,31)]:
        dx,dz = x-cx,z-cz
        if max(abs(dx),abs(dz)) > 1.9*max(rx,rz):
            continue
        u = (dx*math.cos(yaw)+dz*math.sin(yaw))/rx
        v = (dz*math.cos(yaw)-dx*math.sin(yaw))/rz
        edge = (abs(u+.15*v)**3.1 + abs(v)**3.1)**(1/3.1)
        edge += .065*math.sin(v*7.3+.8*u) + .045*math.sin(6*u-4*v)
        if edge >= 1.72:
            continue
        apron = .29*(1-smooth(.77,1.72,edge))
        bench = .29*(1-smooth(.62,1.10,edge))
        crown = .42*(1-smooth(.30,.76,edge+.15*v))
        summit = base+rise*(apron+bench+crown)-2.5*u-1.4*v
        floor = mix(floor,max(floor,summit),1-smooth(1.06,1.72,edge))
    return floor


def snow_ridge(x, z, height, distance, grade):
    # A southwest rib carries the approach, while oblique rock benches turn
    # towards the bridge. Grade the switchbacks into one continuous landform.
    dx,dz = x+54,z+140
    extent = math.hypot(dx/26,dz/24)
    if extent >= 1.35:
        return height
    blend = 1-smooth(.72,1.35,extent)
    u,v = dx+.23*dz,dz-.16*dx
    r = math.hypot(u*1.08,v*.94)
    crest = 98.5-.35*r-.018*r*r
    crest += smooth(4,13,r)*(1.15*math.sin(.26*u+.13*v)+.65*math.sin(.38*v-.12*u))
    face = smooth(2,13,-v)
    crest += face*(1.6*smooth(-.9,.8,math.sin(.48*v+.19*u)) -
                   3.1*math.exp(-((u-1.8*math.sin(v*.19)-2)/2.6)**2))
    # Two oblique rock ribs frame a snow-filled chute above the bridge.
    shoulder = smooth(3,12,-v)*(1-smooth(19,29,-v))
    crest += shoulder*(3.6*math.exp(-((u+7+.30*v)/3.1)**2) +
                       2.7*math.exp(-((u-9+.18*v)/3.8)**2) -
                       2.0*math.exp(-((u+.22*v)/3.0)**2))
    # The pine summit ends in a long stone prow. A much narrower fin behind
    # the shrine catches the light and shelters the north-facing snow chute.
    sx,sz = x+72.3,z+152.7
    ledge = (abs((sx+.28*sz)/10.5)**3.5 + abs((sz-.18*sx)/4.4)**3.5)**(1/3.5)
    bench = 84.5 + .14*sx + .55*math.sin(.51*sx)
    crest = mix(crest,bench,1-smooth(.60,1.48,ledge))
    fx,fz = x+38.9,z+154.6
    along,across = fx*.72+fz*.69, fz*.72-fx*.69
    # A tilted shelf beside the shrine breaks the skyline above a saddle.
    ledge = max(abs((along+1.7)/12.6),abs((across-.20*along)/5.3))
    crown = 13.8*(1-smooth(.44,1.12,ledge)) + 3.0*(1-smooth(.34,.90,abs(along+4.5)/7))
    crest += crown*(1-smooth(1.02,1.30,ledge))
    sx,sz=x+49.5,z+156.3
    crest -= 8.4*math.exp(-((sx+.34*sz)/4.7)**2-(sz/6.3)**2)
    chute = math.exp(-((across+5.2+.13*along+.7*math.sin(.28*along))/2.45)**2)
    crest -= 5.2*chute*(1-smooth(4,14,abs(along)))
    # Interpolate the neighboring trail elevations inside the hairpin. Choosing
    # one segment on each side of its bisector would leave a vertical cut.
    if distance < 8:
        nearby = [trail_sample(x,z,seg) for seg in nearby_segments(math.floor(x/TRAIL_CELL),math.floor(z/TRAIL_CELL))]
        weighted = [(1/(d2+1)**1.75,y) for d2,y in nearby if d2 < 256]
        mean = sum(w*y for w,y in weighted)/sum(w for w,y in weighted)
        road = mix(grade,mean,smooth(2.2,5.6,distance))
        crest = mix(road,crest,smooth(2.3,8,distance))
    # Keep the shrine foot level, with a natural shelf that rounds into the slope.
    sx,sz = SUMMIT['shrine']
    foot = math.hypot(x-sx,z-sz)
    crest = mix(crest,SUMMIT['shrine_level'],1-smooth(3.0,6.2,foot))
    # The narrow ridge from the trail endpoint to the lookout remains walkable.
    lx,lz = SUMMIT['lookout']
    side,deck = trail_sample(x,z,((-54,-140,98),(lx,lz,97.55)))
    # The west rim breaks into shale while a tapering cornice curls east.
    # Keep the strip under the player's feet continuous through both edges.
    nose = smooth(-142,-147,z)
    east = smooth(lx-1,lx+3,x)
    rim = math.sqrt(side) - nose*(.87*east+.42*math.sin(.92*x+.57*z))
    crest = mix(crest,deck,1-smooth(1.60,4.3,rim))
    crest -= nose*(1-east)*smooth(1.9,4.5,rim)*(1-smooth(4.5,7.5,rim))*1.9
    return mix(height,crest,blend)


def south_face(x, z, height, trail_distance, bridge_distance):
    # Rounded lower spurs support the snow ridge. Cut gullies between them
    # and break the cliff into dipping bands instead of a single coastal wall.
    weight = (smooth(-176,-146,z)*(1-smooth(-105,-99,z))*
              smooth(-126,-105,x)*(1-smooth(-25,-14,x)))
    weight *= smooth(6.5,19,trail_distance)*smooth(7,18,bridge_distance)
    if weight <= 0:
        return height
    spurs = []
    for cx,cz,rx,rz,rise,lean in [
        (-88,-154,24,32,66,-.37), (-67,-141,17,31,80,.30),
        (-50,-147,18,37,96,-.10), (-33,-144,15,28,63,-.31),
    ]:
        along = z-cz
        across = x-cx-lean*along-2.1*math.sin(along*.16)
        extent = math.hypot(across/rx,along/rz)
        spurs.append(rise*(1-smooth(.14,1.30,extent)))
    # The two lower foothills overlap the exposed face in front of the snow ridge.
    for cx,cz,rx,rz,rise,lean in [(-77,-127,24,23,44,.53),(-40,-122,19,21,34,-.35)]:
        across = x-cx-lean*(z-cz)
        extent = math.hypot(across/rx,(z-cz)/rz)
        spurs.append(rise*(1-smooth(.26,1.07,extent)))
    crown = max(spurs)
    toe = smooth(5,25,crown)*(1-smooth(73,92,crown))
    shoulder = math.sin(.154*x-.082*z) + .35*math.cos(.25*z+.083*x)
    bedding = .137*crown+.081*x-.044*z+.61*math.sin(x*.11-z*.097)
    ledges = 2.65*(smooth(-.40,.94,math.sin(bedding))-.45)
    relief = 1.9*shoulder+ledges
    return mix(height,2.2+crown+relief*toe,weight)


def landscape(x, z):
    d, grade = closest_trail(x,z)
    margin = shore(x,z,d)
    if margin <= -5:
        return BED, 1000
    ridge = max(h*math.exp(-1.45*(((x-cx)/w)**2+((z-cz)/d)**2))
                for cx,cz,w,d,h in PEAKS)
    undulation = math.sin(.19*x+.12*z)+.62*math.sin(.32*z-.07*x)+.34*math.sin(.43*x-.11*z)
    height = 3.7+ridge+undulation*(.45+.052*ridge)+2.4*math.sin(z*.08+x*.043)
    # Curved spurs and their lee-side gullies break up the round valley walls.
    for cx,cz,vx,vz,length,width,rise in [
        (56,-249,.78,.63,39,9,13), (75,-219,.83,-.55,33,7,9),
        (-27,-278,.86,-.51,34,8,11), (-91,-177,-.88,.47,31,7,10),
        (77,-178,.35,.94,26,6,8)]:
        dx, dz = x-cx, z-cz
        along, across = dx*vx+dz*vz, dz*vx-dx*vz
        if abs(along) >= length or abs(across) >= width*3:
            continue
        bend = across - 2.1*math.sin(along*.10)
        crest = math.exp(-abs(bend/width)**1.35)
        gully = .50*math.exp(-((bend-1.38*width)/(.59*width))**2)
        height += rise*(crest-gully)*(1-smooth(.12,1,abs(along)/length))*smooth(3,12,margin)
    # Keep the existing ravine open below the suspension bridge and its two landings.
    bridge_distance = math.sqrt(trail_sample(x,z,BRIDGE_SEGMENT)[0])
    height = mix(height,limestone_summits(x,z,height),smooth(4,13,bridge_distance))
    # A broken basalt shelf behind the plunge pool holds the spring above the valley.
    crest = 22.6+(.15*(-196-z))+1.3*math.cos(x*.22)
    shelf = smooth(31,13,abs(x-8))*smooth(-192,-198,z)*smooth(-245,-231,z)
    height = mix(height, max(height,crest), shelf)
    pool = math.hypot((x-8)/23,(z+177)/19)
    height = mix(-6.1+.65*pool, height, smooth(.70,1.18,pool))
    # The waterfall cuts through an amphitheatre. Successive shallow ledges step
    # into the pool on the flanks while the central chute stays clear.
    flank = smooth(3.9,8.3,abs(x-8))*(1-smooth(12,26,abs(x-8)))
    across = min(abs(x-8),22)
    front = -195 + .39*across + 1.35*math.sin(x*.47)
    wall = -4.3 + 3.9*smooth(front+8,front+4,z) + 6.0*smooth(front+3,front+.3,z)
    wall += 7.7*smooth(front-1.1,front-4.1,z) + 8.0*smooth(front-4.8,front-7.7,z)
    height = mix(height,wall,flank*smooth(-212,-203,z)*(1-smooth(front+6,front+13,z)))
    # A gently sloping shingle bar on the sunny bank lets players wade in.
    # Blend out before the eastern waypoint and the waterfall's rock terraces.
    beach = smooth(-5,2,x)*(1-smooth(17,24,x))*smooth(-167,-163,z)*(1-smooth(-156,-151,z))
    shore_z = -160.7 + .8*math.sin(x*.32) + .5*math.sin(x*.72)
    height = mix(height, SEA+.32*(z-shore_z)+.07*math.sin(x+z*.61), beach)
    if -231 <= z <= -194:
        channel = smooth(7,2,abs(x-spring_x(z)))*smooth(-231,-225,z)
        channel_floor = 22.4+.12*(-196-z)
        height = mix(height, channel_floor if z<=-196 else mix(channel_floor,-5.6,(z+196)/2), channel)
    # A weathered spur splits the exposed face above the eastern switchbacks.
    # The wide lower bench and oblique gullies meet the trail below at grade.
    if 15 < x < 108 and -267 < z < -151:
        u = (x-56) + .33*(z+213)
        along = (z+211) - .23*(x-56)
        flank = smooth(12,24,x)*(1-smooth(91,108,x))*smooth(-267,-252,z)*(1-smooth(-216,-195,z))
        shelf_height = 11 + 17*(1-smooth(1,27,abs(u+5+.17*along)))
        shelf_height += 6*(1-smooth(3,17,abs(u-3+.10*along))) - .19*along
        shelf_height -= 5*math.exp(-((u+3*math.sin(along*.13)-7)/3.8)**2)
        height = mix(height,max(height,shelf_height),flank*(1-smooth(20,48,abs(along)))*smooth(3.5,12,d))
    # An asymmetric shoulder carries the monastery above the ravines on either side.
    shoulder = ((x+73+.12*(z+216))/49)**2 + ((z+216)/43)**2
    upland = 7+(55+2.5*undulation)*math.exp(-shoulder)
    height = mix(height, max(height,upland), smooth(-17,-44,x))
    # Foundations and their viewing terraces sit level with the hiking trail.
    for sx,sz,level in [(87,-219,41.8),(-16,-262,33.3),(-94,-272,78),(-66,-146,81)]:
        radius = math.hypot(x-sx,z-sz)
        height = mix(level,height,smooth(5.4,12,radius))
    if x < -36 and -282 < z < -151:
        # Give both ridge paths solid shoulders where they span a hollow.
        height = max(height, grade - 0.48*d - 0.033*d*d)
    # Rock under the southern switchbacks carries the ridge down into the valley.
    if x < -25 and -178 < z < -105:
        shoulder_y = 94 - .64*math.hypot(x+54,(z+140)*1.1) - .018*((x+54)**2+(z+140)**2)
        height = max(height, shoulder_y + .85*undulation)
    height = south_face(x,z,height,d,bridge_distance)
    height = mix(grade, height, smooth(2.3,9.5,d))
    height = snow_ridge(x,z,height,d,grade)
    # Grade the populated court gently; level only individual foundations and the west lot.
    court_edge = math.hypot(max(abs(x+62)-14,0), max(abs(z+214)-15,0))
    court = 59 + .072*(z+218) + .024*(x+63)
    height = mix(court, height, smooth(0,6.8,court_edge))
    for cx,cz,hw,hd in [(-61,-202,4.8,2.9),(-71.8,-207.3,1.8,3.6),(-51.1,-207.3,1.8,3.6)]:
        edge = math.hypot(max(abs(x-cx)-hw,0), max(abs(z-cz)-hd,0))
        level = 59 + .072*(cz+218) + .024*(cx+63)
        height = mix(level,height,smooth(0,2.8,edge))
    if x < -36 and -201 < z < -185:
        # Keep the downhill exit smooth where the courtyard meets the southern trail.
        height = mix(height, grade, smooth(-201,-197,z)*(1-smooth(2.2,5.8,d)))
    west = math.hypot(max(abs(x+92.5)-13.2,0), max(abs(z+229)-11.4,0))
    height = mix(60.2,height,smooth(0,6.0,west))
    height = spring_basin(x,z,height)
    # The level shoulder on the east bank remains dry as the stream cuts
    # through adjacent two-metre cells. The final beach meets the old court.
    if -91 < x < -68 and -211 <= z < -132:
        east_shore = smooth(.96,1.07,math.hypot((x+91)/10,(z+207)/7.2))
        height = mix(height,grade,(1-smooth(1.8,3.5,d))*east_shore)
    wx,wz = SPRING['lookout']
    terrace = math.hypot((x-wx)/2.5,(z-wz)/1.85)
    height = mix(60.30,height,smooth(.62,1.7,terrace))
    # The path meets a gradual beach rather than ending at a steep bank.
    if -88 < x < -68 and -216 < z < -199:
        beach = smooth(-88,-84,x)*(1-smooth(-74,-68,x))*(1-smooth(2.5,7.8,abs(z+207.5)))
        ramp = SPRING['pool']['level']+.62*(x+82.3)+.44*max(0,z+207.0)
        height = mix(height,ramp,beach)
    if -45 < x < -33 and -147 < z < -133:
        for a,b in zip(SPRING['seep'],SPRING['seep'][1:]):
            if a[1] <= z <= b[1]:
                t=(z-a[1])/(b[1]-a[1])
                offset=abs(x-mix(a[0],b[0],t))
                width=mix(a[3],b[3],t)
                bed=mix(a[2],b[2],t)-.36
                height=mix(bed+.75*smooth(width,width+1.9,offset),height,smooth(width+.35,width+2.4,offset))
                break
    foreshore = smooth(5,15,d)*smooth(-174,-142,z)*smooth(-17,-42,x)*(1-smooth(-114,-101,z))
    return mix(BED,height,smooth(-5,mix(7,22,foreshore),margin)), d


def png(name, rows, channels):
    def chunk(kind, data):
        return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))
    header = struct.pack('>2I5B',NX,NZ,8,2 if channels==3 else 6,0,0,0)
    (ASSETS/name).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',header)+
                              chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes(row) for row in rows),9))+chunk(b'IEND',b''))


def color_mix(a,b,t):
    return tuple(mix(x,y,t) for x,y in zip(a,b))


def heightfield():
    samples = [[landscape(X0+i*STEP,Z0+j*STEP) for i in range(NX)] for j in range(NZ)]
    heights = [[round((h+8)*256)/256-8 for h,_ in row] for row in samples]
    pigments, packed = [], []
    for j in range(NZ):
        colors, codes = [], []
        for i in range(NX):
            h = heights[j][i]
            dx = (heights[j][min(NX-1,i+1)]-heights[j][max(0,i-1)])/4
            dz = (heights[min(NZ-1,j+1)][i]-heights[max(0,j-1)][i])/4
            slope = math.hypot(dx,dz)
            x,z = X0+i*STEP,Z0+j*STEP
            grass = color_mix((145,180,92),(89,148,106),smooth(4,47,h))
            strata = .5+.5*math.sin(h*.15+.075*x-.039*z+.74*math.sin(x*.07-z*.10))
            rock = color_mix((105,125,131),(158,165,150),strata)
            color = color_mix(grass,rock,max(smooth(.42,1.08,slope),.52*smooth(41,68,h)))
            if abs(x+92.5) <= 11.7 and abs(z+229) <= 10.2:
                color = color_mix((147,169,102), (161,180,111), .5+.5*math.sin(x*.16+z*.08))
            snow = smooth(75,92,h + 2.6*math.sin(z*.31+x*.09))*(1-.38*smooth(.8,2,slope))
            color = color_mix(color,(223,232,224),snow)
            color = color_mix((180,174,130),color,smooth(-1.5,2.2,h))
            trail_color = color_mix((187,163,112),(191,197,203),smooth(77,91,h))
            color = color_mix(trail_color,color,smooth(1.15,2.6,samples[j][i][1]))
            grain = 1+.035*math.sin(x*.78+z*.13)+.025*math.cos(z*.55)
            colors.append(tuple(min(1,c*grain/255) for c in color)+(1,))
            code = round((h+8)*256)
            codes.extend((code>>8,code&255,min(255,round(samples[j][i][1]*4))))
        pigments.append(colors)
        packed.append(codes)
    png("yunling_heights.png",packed,3)
    # Godot spatial shaders previously consumed the linear vertex pigment.
    def linear_byte(value):
        linear = value/12.92 if value <= .04045 else ((value+.055)/1.055)**2.4
        return round(255*linear)
    paint = [bytes(linear_byte(c) for pixel in row for c in pixel[:3]) for row in pigments]
    png("yunling_pigment.png",paint,3)
    shelter = terrain_shelter(heights)
    masks = []
    for j,row in enumerate(heights):
        line = bytearray()
        for i in range(len(row)):
            x,z = X0+i*STEP,Z0+j*STEP
            # Protect authored approaches and water levels, releasing the outer slopes to the seed.
            influence = smooth(5,21,samples[j][i][1])*smooth(2,12,row[i])
            for cx,cz,rx,rz in [(-74,-215,43,32),(-63,-154,32,32),(8,-187,28,45),
                                 (-94,-272,12,12),(87,-216,11,12),(-16,-259,13,12)]:
                radius = math.hypot((x-cx)/rx,(z-cz)/rz)
                influence *= smooth(1,1.45,radius)
            line.extend(round(v*255) for v in (shelter[j][i],brook_gravel(x,z),corner_wear(x,z),influence))
        masks.append(line)
    png("yunling_ground_masks.png",masks,4)


def terrain_shelter(heights):
    # Integrate the visible horizon once at bake time. The same samples are
    # shared across tile edges, so the ambient shade follows the entire valley.
    directions = [(1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1),(0,-1),(1,-1)]
    shade = []
    for j,row in enumerate(heights):
        line = []
        for i,h in enumerate(row):
            blocked = 0.0
            for dx,dz in directions:
                slope = 0.0
                for step in (2,5,10,20):
                    x,z = i+dx*step,j+dz*step
                    if 0 <= x < NX and 0 <= z < NZ:
                        slope = max(slope,(heights[z][x]-h)/(STEP*step*math.hypot(dx,dz)))
                blocked += slope/math.sqrt(1+slope*slope)
            line.append(blocked/len(directions))
        shade.append(line)
    return shade


def brook_gravel(x,z):
    rows = SPRING['brook']+SPRING['falls']
    for a,b in zip(rows,rows[1:]):
        if b[1] <= z <= a[1]:
            t = (z-a[1])/(b[1]-a[1])
            width = mix(a[3],b[3],t)
            return 1-smooth(width*.5,width+1.5,abs(x-mix(a[0],b[0],t)))
    return 0


def corner_wear(x,z):
    if not (-96<x<-28 and -214<z<-118):
        return .5
    result=0.0
    trail=SPRING['return_trail']
    for a,b,c in zip(trail,trail[1:],trail[2:]):
        dx,dz=x-b[0],z-b[1]
        distance=math.hypot(dx,dz)
        if distance>4.7:
            continue
        ab,bc=math.dist(a[:2],b[:2]),math.dist(b[:2],c[:2])
        ux,uz=(b[0]-a[0])/ab,(b[1]-a[1])/ab
        vx,vz=(c[0]-b[0])/bc,(c[1]-b[1])/bc
        turn=ux*vz-uz*vx
        inside=((ux+vx)*dz-(uz+vz)*dx)*.5*turn
        result+=max(-1,min(1,inside))*(1-smooth(1.2,4.7,distance))
    return .5+.5*max(-1,min(1,result))



if __name__ == "__main__":
    heightfield()
