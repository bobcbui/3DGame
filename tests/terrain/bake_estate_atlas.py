"""Bake the estate atlas height, biome and water fields from surveyed control lines."""
from pathlib import Path
import argparse
import json
import struct
import zlib

import numpy as np


CONTENT = Path(__file__).resolve().parents[2] / "content"
TABLES = CONTENT / "tables/source"
MAPS = CONTENT / "maps/source"
WIDTH, DEPTH, SCALE = 1536, 1024, 3.75
MAP_SCALE = 37.5
ORIGIN = np.array([-128., 194.]) - np.array([1018., 566.]) * MAP_SCALE
COAST = [
    (945,-36),(1101,33),(1197,67),(1286,57),(1395,29),(1457,59),(1487,140),
    (1458,204),(1484,277),(1464,327),(1476,380),(1446,422),(1419,451),
    (1458,489),(1439,536),(1405,572),(1421,616),(1393,660),(1422,703),
    (1381,737),(1342,788),(1302,840),(1225,849),(1179,898),(1107,940),
    (1041,960),(978,995),(929,1064),(-44,1064),(-44,-44),
]
LAKE = [
    (800,529),(834,513),(860,494),(913,483),(961,491),(996,478),(1031,483),
    (1063,500),(1094,496),(1123,512),(1144,535),(1168,570),(1140,598),
    (1119,619),(1071,636),(1033,630),(1008,651),(973,637),(929,648),(881,641),
    (846,626),(822,610),(802,582),
]
GLACIER = [
    (521,178),(551,167),(587,158),(620,151),(652,148),(689,159),(729,181),
    (720,204),(687,219),(651,225),(616,221),(590,232),(555,218),(526,204),
]
RIVER_HEAD = [(609,210,144,17),(574,247,104,12)]
RIVER_MOUTH = [
    (568,463,6.5,12),(546,494,5.,12),(555,526,4.1,14),(597,548,3.2,16),
    (644,585,2.6,16),(688,600,1.9,19),(731,619,1.4,21),(775,645,.4,24),
    (819,667,.4,18),(854,651,.4,18),(891,635,.4,16),
]
DELTA = [
    [(1003,629,.4,15),(1051,655,.4,16),(1095,683,.4,18),(1131,726,.4,16),
     (1171,750,.4,16),(1212,764,.4,19),(1264,786,.4,21),(1311,804,.4,21),(1356,828,.4,30)],
    [(1095,683,.4,11),(1148,691,.4,10),(1183,717,.4,11),(1223,743,.4,11),
     (1256,753,.4,11),(1300,747,.4,13),(1373,763,.4,21)],
    [(849,655,.4,13),(873,696,.4,12),(921,702,.4,12),(964,727,.4,12),
     (1012,729,.4,12),(1053,750,.4,13),(1115,767,.4,13),(1184,783,.4,15),(1264,786,.4,16)],
]
RIDGES = [
    (220,76,315,130,55),(404,67,367,130,75),(554,81,305,108,78),
    (720,52,424,115,78),(861,82,469,126,84),(984,61,410,108,76),
    (1126,89,357,113,75),(1269,91,240,99,78),(395,231,138,116,91),
    (469,303,94,95,124),(667,264,173,119,131),(735,322,218,108,138),
    (843,263,220,122,121),(955,252,172,116,130),(1072,315,135,137,98),
    (1195,282,147,116,120),(1323,248,133,87,109),(1286,420,91,94,107),
    (1407,366,114,62,96),(1412,494,89,64,92),(1343,641,74,76,112),
    (591,869,78,119,94),(713,924,142,110,78),(891,926,113,129,74),
    (492,752,56,130,97),(322,498,52,123,122),(210,382,41,120,117),
]
TRACE_ENDINGS = {
    2: (14, []),
    8: (3, []),
    9: (4, [(1247,731),(1265,737),(1290,748)]),
    10: (6, []),
}
TRUNK_CROSSINGS = {0: ("田园河湾长桥", "stone"), 9: ("河口栈道", "timber")}
LANDINGS = [(856,698,2.7,11.),(901,695,2.4,12.),(959,680,2.1,10.),(1040,670,2.4,10.),
            (1153,644,2.7,13.),(1177,748,2.1,10.),(1236,742,2.6,11.),(1248,811,2.4,10.),
            (1305,779,2.6,11.),(1341,778,2.3,9.),(1246,767,2.35,9.),(1077,688,2.3,8.)]


def source_atlas(path):
    text = path.read_text(encoding="utf-8-sig")
    data = json.loads(text[text.index("{"):text.rindex("}")+1])
    ids = {point["id"] for point in data["points"]}
    assert len(ids) == len(data["points"])
    assert all(a in ids and b in ids and a != b for a,b,_ in data["connections"])
    data["metresPerPixel"] = MAP_SCALE
    data["origin"] = ORIGIN.tolist()
    return data


def png(path, pixels):
    height,width,channels = pixels.shape
    assert channels in (3,4)

    def chunk(name, payload):
        return struct.pack(">I", len(payload))+name+payload+struct.pack(">I",zlib.crc32(name+payload))

    scan = np.zeros((height,width*channels+1),dtype=np.uint8)
    scan[:,1:] = pixels.reshape(height,width*channels)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",width,height,8,2 if channels==3 else 6,0,0,0))
                     +chunk(b"IDAT",zlib.compress(scan.tobytes(),7))+chunk(b"IEND",b""))


def mix(a,b,weight):
    return a+(b-a)*weight


def ease(value,start,end):
    t=np.clip((value-start)/(end-start),0,1)
    return t*t*(3-2*t)


def noise(rng,spacing):
    control=rng.random((int(np.ceil(DEPTH/spacing))+2,int(np.ceil(WIDTH/spacing))+2),dtype=np.float32)
    x,y=np.arange(WIDTH+1,dtype=np.float32)/spacing,np.arange(DEPTH+1,dtype=np.float32)/spacing
    xi,yi=x.astype(int),y.astype(int)
    dx,dy=ease(x-xi,0.,1.)[None,:],ease(y-yi,0.,1.)[:,None]
    a=mix(control[yi[:,None],xi],control[yi[:,None],xi+1],dx)
    b=mix(control[yi[:,None]+1,xi],control[yi[:,None]+1,xi+1],dx)
    return mix(a,b,dy).astype(np.float32)


def signed_polygon(points,px,py):
    distance=np.full(px.shape,1e12,dtype=np.float32)
    inside=np.zeros(px.shape,dtype=bool)
    for a,b in zip(points,points[1:]+points[:1]):
        x,z=a
        dx,dz=b[0]-x,b[1]-z
        amount=np.clip(((px-x)*dx+(py-z)*dz)/(dx*dx+dz*dz),0,1)
        distance=np.minimum(distance,(px-x-dx*amount)**2+(py-z-dz*amount)**2)
        if dz:
            inside^=((z>py)!=(b[1]>py))&(px<(dx/dz)*(py-z)+x)
    return np.sqrt(distance)*np.where(inside,1,-1)


def channel(land,level,water,points,kind,depth=7.8,bank_width=19.):
    for a,b in zip(points,points[1:]):
        reach=max(a[3],b[3])+22
        x0,x1=max(0,int(min(a[0],b[0])-reach)),min(WIDTH+1,int(max(a[0],b[0])+reach)+1)
        y0,y1=max(0,int(min(a[1],b[1])-reach)),min(DEPTH+1,int(max(a[1],b[1])+reach)+1)
        y,x=np.mgrid[y0:y1,x0:x1].astype(np.float32)
        dx,dy=b[0]-a[0],b[1]-a[1]
        along=np.clip(((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy),0.,1.)
        distance=np.sqrt((x-a[0]-dx*along)**2+(y-a[1]-dy*along)**2)
        altitude=mix(a[2],b[2],along)
        width=mix(a[3],b[3],along)
        cells=np.s_[y0:y1,x0:x1]
        channel_floor=altitude-mix(depth,.20,ease(distance,0,width))
        bank=altitude+np.maximum(0.,distance-width)*.32+.65
        bed=mix(channel_floor,bank,ease(distance,width,width+1.35))
        land[cells]=mix(land[cells],np.minimum(land[cells],bed),1.0-ease(distance,width,width+bank_width))
        wet=(distance<width+1.35)&((water[cells]==0)|(altitude>=level[cells]))
        level[cells]=np.where(wet,altitude,level[cells])
        water[cells]=np.where(wet,kind,water[cells])


def surveyed_channel(land,level,water,trace,depth,bank_width):
    """Fit one longitudinal water level to each cross section, even at a cascade lip."""
    margin=int(max(row[3] for row in trace)+bank_width+3)
    x0,x1=min(row[0] for row in trace)-margin,max(row[0] for row in trace)+margin+1
    y0,y1=min(row[1] for row in trace)-margin,max(row[1] for row in trace)+margin+1
    y,x=np.mgrid[y0:y1,x0:x1].astype(np.float32)
    nearest=np.full_like(x,np.inf)
    surface=np.zeros_like(x)
    width=np.ones_like(x)
    for a,b in zip(trace,trace[1:]):
        dx,dy=b[0]-a[0],b[1]-a[1]
        along=np.clip(((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy),0,1)
        distance=np.hypot(x-a[0]-dx*along,y-a[1]-dy*along)
        use=distance<nearest
        surface=np.where(use,mix(a[2],b[2],along),surface)
        width=np.where(use,mix(a[3],b[3],along),width)
        nearest=np.minimum(nearest,distance)
    cells=np.s_[y0:y1,x0:x1]
    cross=nearest-width
    bed=surface-mix(depth,.25,ease(nearest,0,width))
    bank=surface+.48+np.maximum(cross,0)*.83
    grade=mix(bed,bank,ease(cross,-.32,1.05))
    blend=1.-ease(cross,1.3,bank_width)
    a=np.asarray(trace[0][:2]); b=np.asarray(trace[1][:2])
    c=np.asarray(trace[-1][:2]); d=np.asarray(trace[-2][:2])
    start_axis=(b-a)/np.linalg.norm(b-a)
    end_axis=(d-c)/np.linalg.norm(d-c)
    ends=np.minimum((x-a[0])*start_axis[0]+(y-a[1])*start_axis[1],
                    (x-c[0])*end_axis[0]+(y-c[1])*end_axis[1])
    blend*=ease(ends,-3.0,2.1)
    # The endpoint cut fades into the connecting spring or main channel.
    middle=(ends>.0)&(cross<1.15)
    land[cells]=mix(land[cells],grade,blend)
    covered=middle&(land[cells]<surface-.025)
    water[cells]=np.where(covered,3,np.where(middle&(water[cells]==3),0,water[cells]))
    level[cells]=np.where(covered,surface,level[cells])


def roads(land,wet,traces):
    source=land.copy()
    pigment=np.zeros_like(land)
    for trace in traces:
        for (ax,ay),(bx,by) in zip(trace,trace[1:]):
            dx,dy=bx-ax,by-ay
            distance=np.hypot(dx,dy)
            if distance<.01:
                continue
            radius=7
            x0,x1=max(0,int(np.floor(min(ax,bx)))-radius),min(WIDTH+1,int(np.ceil(max(ax,bx)))+radius+1)
            y0,y1=max(0,int(np.floor(min(ay,by)))-radius),min(DEPTH+1,int(np.ceil(max(ay,by)))+radius+1)
            y,x=np.mgrid[y0:y1,x0:x1].astype(np.float32)
            along=np.clip(((x-ax)*dx+(y-ay)*dy)/distance**2,0.,1.)
            across=np.hypot(x-ax-dx*along,y-ay-dy*along)
            cells=np.s_[y0:y1,x0:x1]
            coverage=(1.-ease(across,1.0,3.1))*(wet[cells]==0)
            place=coverage>pigment[cells]
            center_x=np.rint(ax+dx*along).astype(np.int32).clip(0,WIDTH)
            center_y=np.rint(ay+dy*along).astype(np.int32).clip(0,DEPTH)
            local=source[cells]
            dst=source[center_y,center_x]
            grade=np.where(wet[center_y,center_x]==0,np.clip(dst-local,-2.5,2.5),0.)
            landing=np.maximum(.95,local+grade*.77)
            land[cells]=np.where(place,mix(local,landing,coverage),land[cells])
            pigment[cells]=np.maximum(pigment[cells],coverage)
    return np.rint(pigment*15).astype(np.uint8)


def moon_route(port):
    plan=port["moon_street"]
    origin=np.array(plan["pixels"])
    route=(plan["west"]+plan["bridge"][1:-1]+plan["east"])
    return [list(origin+np.array(row[:2])/SCALE) for row in route]


def trail_specs(data,highland,port):
    specs=[]
    for index,trace in enumerate(data["roadTraces"]):
        if index in (3,5):
            continue  # The regional plans supply the surveyed southwest and winter approaches.
        if index in TRACE_ENDINGS:
            cut,tail=TRACE_ENDINGS[index]
            trace=trace[:-cut]+tail
        if index==0:
            specs.append(("田园北路","stone",trace[trace.index([230,590]):trace.index([391,602])+1]))
            trace=trace[trace.index([594,579]):]
            at=trace.index([689,547])
            moon=moon_route(port)
            trace[at:at]=[moon[0],moon[-1]]
        if index==1:
            trace=trace[trace.index([220,620]):]
        if index==4:
            start=trace.index([731,420])
            end=trace.index([848,200])
            trace=trace[:start]+[row[:2] for row in highland["main"]]+trace[end+1:]
        name,style=TRUNK_CROSSINGS.get(index,("步道", "stone"))
        specs.append((name,style,trace))
    trails=[("高原步道","stone",[row[:2] for row in route]) for route in highland["branches"]]
    return specs+trails


def highland_relief(land,px,py,plan,medium,detail):
    for x,y,peak,length,width,angle in plan["ridges"]:
        dx,dy=px-x,py-y
        u=dx*np.cos(angle)+dy*np.sin(angle)
        v=-dx*np.sin(angle)+dy*np.cos(angle)
        layers=(medium-.5)*.14+(detail-.5)*.105
        folds=.13*np.sin(u*.41+v*.19)+.057*np.cos(u*.92-v*.17)
        profile=np.hypot(u/length,(v/width)*(1.+folds))+layers
        shoulder=1.-ease(profile,.12,1.13)
        base=land[y,x]*.46+55.
        ribs=(5.6*np.sin(v*.43+u*.075)+2.1*np.cos(u*.77+v*.18))*ease(profile,.22,.68)
        ridge=base+(peak-base+ribs)*shoulder
        land[:]=mix(land,np.maximum(land,ridge),1.-ease(profile,.72,1.12))
    x,y,half_width,reach,drop=plan["gorge"]
    center=x+np.sin((py-y)*.104)*2.1
    slot=(1.-ease(np.abs(px-center),half_width*.31,half_width))*(1.-ease(np.abs(py-y),reach*.62,reach))
    canyon=152.-drop+(medium-.5)*21.+(detail-.5)*6.0
    land[:]=mix(land,np.minimum(land,canyon),slot)


def highland_layout(land,wet,level,px,py,road,plan,points,detail):
    x,y,rx,rz,surface=plan["tarn"]
    shore=np.hypot((px-x)/rx,(py-y)/rz)+(detail-.5)*.11
    basin=mix(surface-5.7,surface+2.0,ease(shore,.45,1.12))
    apron=mix(basin,land,ease(shore,1.05,1.63))
    land[:]=np.where(shore<1.63,apron,land)
    flooded=(shore<1.07)&(land<surface+.03)&(wet==0)
    wet[:]=np.where(flooded,2,wet)
    level[:]=np.where(flooded,surface,level)
    grade_walkways(land,wet,px,py,road,plan["terraces"],[plan["main"]]+plan["branches"],points)


def grade_walkways(land,wet,px,py,road,terraces,routes,points,track_width=(.72,1.92),grade_width=8.5):
    sites={point["id"]:point for point in points}
    for identity,height,rx,rz in terraces:
        site=sites[identity]
        x,y=site["x"],site["y"]
        dist=np.hypot((px-x)/rx,(py-y)/rz)
        mask=(1.-ease(dist,.58,1.68))*(wet==0)
        land[:]=mix(land,height+(.07*(px-x)-.04*(py-y)),mask)

    nearest=np.full_like(land,1000.)
    best=land.copy()
    for route in routes:
        for (x,y,h),(bx,by,bh) in zip(route,route[1:]):
            dx,dy=bx-x,by-y
            reach=max(13,int(np.ceil(grade_width))+2)
            y0,y1=max(0,int(np.floor(min(y,by)))-reach),min(DEPTH+1,int(np.ceil(max(y,by)))+reach+1)
            x0,x1=max(0,int(np.floor(min(x,bx)))-reach),min(WIDTH+1,int(np.ceil(max(x,bx)))+reach+1)
            cells=np.s_[y0:y1,x0:x1]
            a=np.clip(((px[cells]-x)*dx+(py[cells]-y)*dy)/(dx*dx+dy*dy),0.,1.)
            dist=np.hypot(px[cells]-x-dx*a,py[cells]-y-dy*a)
            use=dist<nearest[cells]
            target=h+(bh-h)*a
            best[cells]=np.where(use,target,best[cells])
            nearest[cells]=np.minimum(nearest[cells],dist)
    cut=(1.-ease(nearest,1.75,grade_width))*(wet==0)
    land[:]=mix(land,best,cut)
    track=np.rint(15.*(1.-ease(nearest,*track_width)))*(wet==0)
    road[:]=np.maximum(road,track.astype(np.uint8))


def gorge_crossing(land,span,title="崖边索桥",style="rope",extra_bounds=(864.,893.),sag=1.7):
    path=[]
    for a,b in zip(span,span[1:]):
        steps=max(2,int(np.ceil(np.linalg.norm(np.array(b[:2])-a[:2])*MAP_SCALE/2.5)))
        path.extend([mix(np.array(a,dtype=float),np.array(b,dtype=float),i/steps) for i in range(steps)])
    rows=np.array(path+[span[-1]])
    ground=floor_at(land,rows[:,:2])
    distance=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(rows[:,:2],axis=0),axis=1))*MAP_SCALE]
    t=np.clip((rows[:,0]-span[1][0])/(span[-2][0]-span[1][0]),0.0,1.0)
    deck=rows[:,2]-sag*np.sin(t*np.pi)**2
    support=ground+.043
    grade=np.where((rows[:,0]>=extra_bounds[0])&(rows[:,0]<=extra_bounds[1]),np.maximum(deck,support),support)
    for i in range(1,len(grade)):
        grade[i]=max(grade[i],grade[i-1]-.247*(distance[i]-distance[i-1]))
    for i in range(len(grade)-2,-1,-1):
        grade[i]=max(grade[i],grade[i+1]-.247*(distance[i+1]-distance[i]))
    rise=np.flatnonzero(grade-support>.06)
    first=max(0,rise[0]-1)
    last=min(len(rows),rise[-1]+2)
    rows[:,2]=grade
    return {"name":title,"style":style,"trace":[row[:2] for row in span],"crossings":[rows[first:last].round(3).tolist()]}


def height_at(grid,points):
    nearest=np.floor(points).astype(np.int32)
    x,y=nearest.T
    fx,fy=(points-nearest).T
    return mix(mix(grid[y,x],grid[y,x+1],fx),mix(grid[y+1,x],grid[y+1,x+1],fx),fy)


def floor_at(grid,points):
    # Interpolate the same 4 m triangles used for ground and collision.
    absolute=points*MAP_SCALE+ORIGIN
    corner=np.floor(absolute/4.)*4.
    x,y=((absolute-corner)/4.).T
    heights=[height_at(grid,(corner+offset-ORIGIN)/MAP_SCALE) for offset in ([0,0],[4,0],[0,4],[4,4])]
    a,b,c,d=heights
    return np.where(x+y<=1.,a*(1.-x-y)+b*x+c*y,d*(x+y-1.)+b*(1.-y)+c*(1.-x))


def port_landscape(land,level,wet,px,py,port):
    mx=(px-port["center"][0])*SCALE
    mz=(py-port["center"][1])*SCALE
    town=np.hypot(mx/112.,mz/88.)
    mass=1.-ease(town,.74,1.48)
    town_level=11.8+mz*(-.043)+mx*(-.018)+2.4*np.exp(-((mz+56.)/32.)**2)
    land[:]=mix(land,town_level,mass)
    for first,last in zip(port["causeway"],port["causeway"][1:]):
        ax,ay,ah,ar=first
        bx,by,bh,br=last
        dx,dy=bx-ax,by-ay
        t=np.clip(((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy),0.,1.)
        distance=np.hypot(px-ax-dx*t,py-ay-dy*t)
        radius=mix(ar,br,t)
        grade=mix(ah,bh,t)
        footprint=(1.-ease(distance,radius*.46,radius))*np.where(distance<radius,1.,0.)
        land[:]=mix(land,grade,footprint)
    shore_x,shore_y=port["shore"]
    apron=np.hypot((px-shore_x)/3.1,(py-shore_y)/2.6)
    land[:]=mix(2.35,land,ease(apron,.55,1.2))
    berth=ease(px,shore_x+.95,shore_x+3.25)*(1.-ease(np.abs(py-shore_y),3.4,9.))
    berth*=1.-ease(px,shore_x+14.,shore_x+27.)
    berth_depth=.4-np.maximum(.36,(px-shore_x)*.85)
    land[:]=mix(land,np.minimum(land,berth_depth),berth)
    # The dock spur intersects the lake along an irregular shoreline, with water
    # cut out only where the graded headland has risen above the shallows.
    port_footprint=(town<1.55)|((px>=791)&(px<=873)&(py>=547)&(py<=596))
    wet[:]=np.where(port_footprint&(wet==2)&(land>level+.22),0,wet)


def old_port_relief(land,level,wet,px,py,port):
    old=port["old_town"]
    mx=(px-port["center"][0])*SCALE
    mz=(py-port["center"][1])*SCALE
    distance=np.full_like(land,1e4)
    street=land.copy()
    for (x,z,h),(nx,nz,nh) in zip(old["lane"],old["lane"][1:]):
        dx,dz=nx-x,nz-z
        t=np.clip(((mx-x)*dx+(mz-z)*dz)/(dx*dx+dz*dz),0.,1.)
        reach=np.hypot(mx-x-dx*t,mz-z-dz*t)
        street=np.where(reach<distance,mix(h,nh,t),street)
        distance=np.minimum(reach,distance)
    land[:]=mix(land,street,(1.-ease(distance,3.9,10.8))*(wet==0))

    channel,half,start,end,water=old["canal"]
    walk,near,far,walk_y=old["promenade"]
    run=ease(mz,start-3.,start+3.)*(1.-ease(mz,end-2.,end+3.5))
    distance=np.abs(mx-channel)
    quay=(1.-ease(np.abs(mx-walk),3.0,5.75))*ease(mz,near-8.,near-2.)*(1.-ease(mz,far+1.6,far+7.))
    land[:]=mix(land,walk_y-.019*(mz-6.),quay)
    western_bank=(1.-ease(np.abs(mx-(channel-half-2.25)),3.5,12.5))*run
    land[:]=mix(land,12.28-.020*(mz-6.),western_bank*.96)
    cut=(1.-ease(distance,half-.92,half+1.25))*run
    land[:]=mix(land,np.minimum(land,water-2.34),cut)
    flooded=(cut>.36)&(land<water-.14)
    level[:]=np.where(flooded,water,level)
    wet[:]=np.where(flooded,3,wet)

def old_port_bridge(land,port):
    banks=np.array(port["center"])+np.array(port["old_town"]["crossing"])/SCALE
    grade=floor_at(land,banks)
    t=np.linspace(0.0,1.0,7)
    line=banks[0]+t[:,None]*(banks[1]-banks[0])
    heights=mix(grade[0],grade[1],t)+.91*np.sin(t*np.pi)**2
    span=np.c_[line,heights].tolist()
    return gorge_crossing(land,span,"青渠石桥","stone",(banks[0,0],banks[-1,0]),0.0)


def garden_workshop_relief(land,wet,px,py,detail,port):
    x=(px-port["center"][0])*SCALE
    z=(py-port["center"][1])*SCALE
    garden=port["garden"]
    cx,cz,radius,floor=garden["circle"]
    distance=np.hypot(x-cx,z-cz)
    plaza=(1.-ease(distance,radius+.65,radius+4.1))*(wet==0)
    land[:]=mix(land,floor+.016*(cz-z),plaza)
    gx,gz,rx,rz,crest=garden["shelf"]
    ridge=np.hypot((x-gx)/rx,(z-gz)/rz)
    ridge+=(detail-.5)*.12
    # Leave the lower street frontage and the well clear of the garden's north slope.
    lane_margin=port["night_market"]["garden_slope"]
    edge=(1.-ease(ridge,.73,1.22))*ease(x,-4.2,-2.61)*ease(z,*lane_margin)*(wet==0)
    ledges=11.4+(crest-11.4)*(1.-ease(ridge,.66,.98))
    land[:]=mix(land,np.maximum(land,ledges+(detail-.5)*.24),edge)
    start,end,axis,base,landing=garden["steps"]
    rise=np.clip((x-start)/(end-start),0.,1.)
    stair_foot=(1.-ease(np.abs(z-axis),2.1,4.15))*ease(x,start-2.0,start+.5)
    stair_foot*=1.-ease(x,end-.25,end+2.8)
    # The stair rail and walking ramp share a continuous, recessed rock bed.
    land[:]=mix(land,mix(base,landing,rise)-.27,stair_foot*(wet==0))
    # The lane and both workshop thresholds share a shallow downhill grade.
    street=port["workshops"]
    start,end,middle,width=street["street"]
    lane_edge=(1.-ease(np.abs(z-middle),width+1.9,width+5.4))*ease(x,start-4.,start+.82)
    lane_edge*=1.-ease(x,end-2.,end+4.)
    land[:]=mix(land,10.38-.016*(x+31.)-.024*(z-middle),lane_edge*(wet==0))
    mx,mz,top=street["mill"]
    wheel_edge=np.hypot((x-mx)/12.6,(z-mz)/9.2)+(detail-.5)*.12
    summit=11.04+(top-11.04)*(1.-ease(wheel_edge,.33,.88))
    weight=(1.-ease(wheel_edge,.82,1.23))*(1.-ease(x,-72.4,-68.4))*(wet==0)
    land[:]=mix(land,np.maximum(land,summit),weight)


def library_relief(land,wet,px,py,detail,port):
    x=(px-port["center"][0])*SCALE
    z=(py-port["center"][1])*SCALE
    cx,cz,level=port["library"]["court"]
    shoulder=np.maximum((np.abs(x-cx)-9.3)/4.8,(np.abs(z-cz)-8.0)/5.8)
    apron=(1.-ease(shoulder,-.26,1.0))*(wet==0)
    land[:]=mix(land,level-.13-.018*(z-cz),apron)
    rx,rz,width,depth,top=port["library"]["lookout"]
    side=(x-rx+.25*(z-rz))/width
    run=(z-rz)/depth
    distance=.61*np.hypot(side,run)+.39*np.maximum(np.abs(side),np.abs(run))
    fluting=.039*np.cos(x*.39+z*.12)+.027*np.sin(z*.61-x*.21)
    profile=distance+fluting+(detail-.5)*.085
    crown=1.-ease(profile,.37,.50)
    shelf=1.-ease(profile,.67,.79)
    shoulder=1.-ease(profile,.93,1.18)
    rock=12.7+crown*(top-34.5)+shelf*13.3+shoulder*8.5
    face=(ease(profile,.35,.41)*(1.-ease(profile,.53,.59))+
          ease(profile,.64,.70)*(1.-ease(profile,.79,.84)))
    rock+=face*(1.34*np.sin(z*.47+x*.18)+.94*np.cos(x*.61-z*.12))
    mask=(1.-ease(profile,1.04,1.33))*(wet==0)
    land[:]=mix(land,np.maximum(land,rock),mask)
    # Link the main escarpment to a lower green shoulder under the ruin.
    terrace=np.hypot((x-rx+13.6)/15.0,(z-rz-8.1)/12.4)+(detail-.5)*.074
    ledge=13.4+7.1*(1.-ease(terrace,.74,1.02))+9.0*(1.-ease(terrace,.43,.59))
    blend=(1.-ease(terrace,.92,1.28))*(wet==0)
    land[:]=mix(land,np.maximum(land,ledge),blend)


def inn_quay_relief(land,level,wet,px,py,port):
    x=(px-port["center"][0])*SCALE
    z=(py-port["center"][1])*SCALE
    cx,cz,yard=port["inn_court"]["yard"]
    court=np.maximum((np.abs(x-cx)-13.0)/5.4,(np.abs(z-cz)-8.2)/5.5)
    land[:]=mix(land,yard-.011*(z-cz),(1.-ease(court,-.18,1.0))*(wet==0))

    warehouse=port["warehouse"]
    cx,cz,height=warehouse["quay"]
    reach=warehouse["length"]*.50
    dock_weight=(1.-ease(np.abs(x-cx),3.92,8.3))*(1.-ease(np.abs(z-cz),reach+1.0,reach+7.3))
    land[:]=mix(land,height-.128,dock_weight*(wet==0))
    for access in (warehouse["entry"],warehouse["exit"]):
        distance=np.full_like(land,1e4)
        centre=land.copy()
        for (ax,az,ay),(bx,bz,by) in zip(access,access[1:]):
            dx,dz=bx-ax,bz-az
            t=np.clip(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0.,1.)
            offset=np.hypot(x-ax-dx*t,z-az-dz*t)
            centre=np.where(offset<distance,mix(ay,by,t),centre)
            distance=np.minimum(distance,offset)
        land[:]=mix(land,centre,(1.-ease(distance,2.45,6.50))*(wet==0))

    cx,cz,water=warehouse["basin"]
    edge=cx+.32*np.sin(z*.29)
    along=1.-ease(np.abs(z-cz),21.5,31.9)
    cut=ease(x,edge-.7,edge+2.5)*along*(1.-ease(x,edge+17.5,edge+24.0))
    bed=water-1.84-2.80*ease(x,edge+.70,edge+13.5)
    land[:]=mix(land,np.minimum(land,bed),cut)
    flooded=(cut>.32)&(land<water-.075)
    level[:]=np.where(flooded,water,level)
    wet[:]=np.where(flooded,1,wet)


def moon_relief(land,level,wet,px,py,detail,port):
    plan=port["moon_street"]
    ox,oz=plan["pixels"]
    x=(px-ox)*SCALE
    z=(py-oz)*SCALE

    for bx,bz,rx,rz,height in [(-21.3,.3,16.6,16.5,5.26),(21.4,3.7,18.4,17.1,5.39)]:
        shore=np.hypot((x-bx)/rx,(z-bz)/rz)
        bank=1.-ease(shore,.67,1.24)
        grade=height-.012*(z-bz)+(detail-.5)*.12
        land[:]=mix(land,grade,bank)
        wet[:]=np.where((bank>.22)&(land>level+.36),0,wet)
    for trace in (plan["west"],plan["east"]):
        closest=np.full_like(land,1e4)
        profile=land.copy()
        for (ax,az,ay),(bx,bz,by) in zip(trace,trace[1:]):
            dx,dz=bx-ax,bz-az
            t=np.clip(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0.,1.)
            distance=np.hypot(x-ax-t*dx,z-az-t*dz)
            profile=np.where(distance<closest,mix(ay,by,t),profile)
            closest=np.minimum(closest,distance)
        grade=(1.-ease(closest,2.5,6.93))
        land[:]=mix(land,profile,grade)
        wet[:]=np.where((grade>.27)&(land>level+.40),0,wet)

    channel=np.array(plan["channel"])
    centre=np.interp(z,channel[:,1],channel[:,0])
    width=6.65+2.30*ease(z,-.8,20.7)
    distance=np.abs(x-centre)
    blend=(1.-ease(distance,width-.58,width+2.75))*ease(z,-35.1,-28.1)
    blend*=1.-ease(z,41.0,55.0)
    water=mix(plan["water"],level,ease(z,26.4,54.0)*(wet>0))
    bed=water-2.24+.59*ease(distance,.8,width+.72)
    land[:]=mix(land,np.minimum(land,bed),blend)
    flood=(blend>.30)&(land<water-.09)
    level[:]=np.where(flood,water,level)
    wet[:]=np.where(flood,3,wet)
    moon_quays(land,level,wet,x,z,centre,plan)
    moon_bridge_banks(land,level,wet,x,z,detail,plan)
    moon_bridge_landings(land,level,wet,x,z,plan)

    moon_terraces(land,level,wet,x,z,detail,plan)


def moon_terraces(land,level,wet,x,z,detail,plan):
    for cx,cz,rx,rz,crest,yaw in plan["moon_shelves"]:
        dx,dz=x-cx,z-cz
        u=(dx*np.cos(yaw)+dz*np.sin(yaw))/rx
        v=(-dx*np.sin(yaw)+dz*np.cos(yaw))/rz
        fissure=.122*np.sin(dz*.21+dx*.063)+.063*np.cos(dz*.56-dx*.085)
        bearing=.73*np.hypot(u*(1.+fissure),v)+.27*np.maximum(np.abs(u),np.abs(v))
        contour=bearing+(detail-.5)*.085
        western_face=1.-ease(u,-.19,.29)
        shoulder=mix(.95,.76,western_face)
        shelf=1.-(.69*ease(contour,.54,shoulder)+.31*ease(contour,shoulder,1.12))
        foot=4.7+.011*(x-68.)
        fissured_front=(.58+.42*western_face)*ease(contour,.53,.70)*(1.-ease(contour,.92,1.14))
        fracture=(np.sin(dz*.59+dx*.20)*.78+np.cos(dz*.88-dx*.101)*.45)
        spurs=1.98*np.sin(dz*.33+dx*.151)+.81*np.cos(dz*.71-dx*.201)
        strata=(1.-ease(contour,.87,1.13))*ease(contour,.39,.62)
        height=foot+(crest-foot)*shelf+fracture*strata+spurs*fissured_front+(detail-.5)*1.16*shelf
        mask=(1.-ease(contour,1.0,1.19))*ease(x,41.,61.)*(1.-ease(z,49.,65.))
        land[:]=mix(land,np.maximum(land,height),mask)
        wet[:]=np.where((mask>.16)&(land>level+.34),0,wet)

    for front,center,half_span,crest,bench in plan["ledge_faces"]:
        across=z-center
        face=x-front-.012*across*across+1.33*np.sin(across*.43)+.39*np.cos(across*.87)
        ledge=crest-9.0*(1.-ease(face,-1.55,3.95))+.51*(detail-.5)
        edge=ease(face,-5.6,-1.4)*(1.-ease(face,bench,bench+6.7))
        profile=edge*(1.-ease(np.abs(across),half_span*.68,half_span))
        land[:]=mix(land,np.maximum(land,ledge),profile)

    # Connected summits rise behind the falls; the surveyed channel cuts them below.
    for cx,cz,rx,rz,crest,yaw in plan["summit_ridges"]:
        dx,dz=x-cx,z-cz
        u=(dx*np.cos(yaw)+dz*np.sin(yaw))/rx
        v=(-dx*np.sin(yaw)+dz*np.cos(yaw))/rz
        fold=.095*np.sin(dx*.16+dz*.18)+.047*np.cos(dz*.31-dx*.21)
        radius=np.hypot(u*(1.0+fold),v)+.037*np.sin(dx*.25-dz*.17)*ease(np.abs(u)+np.abs(v),.18,.85)
        profile=1.0-ease(radius,.01,1.05)
        base=22.4+.018*(x-120.0)
        weathered=(detail-.5)*1.75+1.10*np.sin(dz*.32+dx*.19)*ease(radius,.19,.72)
        ridge=base+(crest-base+weathered)*profile
        skirt=(1.0-ease(radius,.87,1.07))*ease(x,86.0,106.0)
        land[:]=mix(land,np.maximum(land,ridge),skirt)
        wet[:]=np.where((skirt>.24)&(land>level+.34),0,wet)

    near=np.full_like(land,np.inf)
    flow=np.zeros_like(land)
    width=np.ones_like(land)
    for (ax,az,ah,aw),(bx,bz,bh,bw) in zip(plan["fall"],plan["fall"][1:]):
        dx,dz=bx-ax,bz-az
        progress=np.clip(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0.,1.)
        distance=np.hypot(x-ax-dx*progress,z-az-dz*progress)
        use=distance<near
        flow=np.where(use,mix(ah,bh,progress),flow)
        width=np.where(use,mix(aw,bw,progress),width)
        near=np.minimum(near,distance)
    notch=1.-ease(near,width*.55,width*.93+1.85)
    land[:]=mix(land,np.minimum(land,flow-1.54-width*.17),notch)

    lip=np.array(plan["fall_lip"])
    start=lip[:,0]
    rock_center=np.interp(x,start,lip[:,1])
    rock_height=np.interp(x,start,lip[:,2])+.32*(detail-.5)
    rock_width=np.interp(x,start,lip[:,3])
    water_edge=flow-.29+.64*ease(near,width*.40,width*.63)
    ledge=(1.-ease(np.abs(z-rock_center),rock_width*.70,rock_width+2.08))
    ledge*=ease(x,start[0]-1.2,start[0]+1.5)*(1.-ease(x,start[-1]-1.0,start[-1]+2.55))
    land[:]=mix(land,np.maximum(land,np.minimum(rock_height,water_edge)),ledge)

    gully=np.array(plan["plunge_gully"])
    axes=gully[:,0]
    center=np.interp(x,axes,gully[:,1])+.56*np.sin(x*.59)
    depth=np.interp(x,axes,gully[:,2])+.74*(detail-.5)
    breadth=np.interp(x,axes,gully[:,3])
    shoulders=1.-ease(np.abs(z-center),breadth*.71,breadth+2.45)
    ends=ease(x,axes[0]-2.5,axes[0]+2.1)*(1.-ease(x,axes[-1]-.2,axes[-1]+2.40))
    land[:]=mix(land,np.minimum(land,depth),shoulders*ends)

    wx,wz,floor,yaw=plan["rock_windows"]
    cross=(x-wx)*np.cos(yaw)-(z-wz)*np.sin(yaw)
    along=(x-wx)*np.sin(yaw)+(z-wz)*np.cos(yaw)
    # Keep the erosion holes rooted on a spur of the hillside between the two basins.
    foot=np.hypot((cross-.25)/12.65,(along+1.25)/9.70)
    ledge=floor-.39+.21*np.sin(cross*.64)-.81*ease(foot,.61,1.0)
    land[:]=mix(land,np.maximum(land,ledge),(1.-ease(foot,.58,1.27))*(wet==0))
    left,right=plan["window_openings"]
    roots=((left[0]-left[1]-3.08,3.95,3.36),(.5*(left[0]+left[1]+right[0]-right[1]),2.66,2.04),
           (right[0]+right[1]+2.86,4.50,2.82))
    for position,radius,rise in roots:
        fold=.36*np.sin(along*.67+position)+.24*np.cos(along*.39)
        width=np.hypot((cross-position-fold)/radius,(along-.90)/8.85)
        terrace=1.-ease(width,.42,1.19)
        crest=floor-.28+rise*(1.-ease(width,.37,.92))+.38*(detail-.5)
        land[:]=mix(land,np.maximum(land,crest),terrace*(wet==0))
    reach=ease(along,-13.4,-6.2)*(1.-ease(along,6.8,12.6))
    for center,radius,_,_ in plan["window_openings"]:
        width=radius-.065
        opening=np.abs(cross-center+.24*np.sin(along*.30))
        corridor=reach*(1.-ease(opening,width*.78,width+1.88))
        worn_floor=floor-.37+.29*np.sin(cross*.52+along*.23)
        land[:]=mix(land,np.minimum(land,worn_floor),corridor)

    for cx,cz,rx,rz,surface in (plan["spring_pool"],plan["plunge_pool"]):
        rim=np.hypot((x-cx)/rx,(z-cz)/rz)+(detail-.5)*.13
        basin=mix(surface-2.31,surface+.57,ease(rim,.35,1.19))
        land[:]=mix(land,basin,1.-ease(rim,.97,1.51))
        filled=(rim<1.04)&(land<surface-.08)
        wet[:]=np.where(filled,3,np.where((rim<1.32)&(land>level+.21),0,wet))
        level[:]=np.where(filled,surface,level)

    # Ease the walking grade beyond both mouths without moving the plunge pool.
    west_exit=(1.-ease(np.abs(cross-left[0]),3.85,7.2))*ease(-along,1.1,3.9)*(1.-ease(-along,9.5,15.8))
    west_grade=floor-.68+.14*np.maximum(-along,0.)
    land[:]=mix(land,np.minimum(land,west_grade),west_exit*(wet==0))
    east_entry=(1.-ease(np.abs(cross-right[0]),3.85,7.2))*ease(along,1.8,3.8)*(1.-ease(along,10.8,17.0))
    east_grade=floor-.37-.28*np.maximum(along,0.)
    land[:]=mix(land,np.maximum(land,east_grade),east_entry*(wet==0))


def moon_quays(land,level,wet,x,z,channel_center,plan):
    west=np.array(plan["west_quay"])
    east=np.array(plan["east_quay"])
    surface=plan["water"]
    abutments=(plan["bridge"][0],plan["bridge"][-1])
    for (bank,sign),(bx,bz,_) in zip(((west,1.0),(east,-1.0)),abutments):
        shore=np.interp(z,bank[:,1],bank[:,0])
        crest=np.interp(z,bank[:,1],bank[:,2])
        distance=(x-shore)*sign
        length=ease(z,bank[0,1]-1.9,bank[0,1]+1.8)
        length*=1.-ease(z,bank[-1,1]-1.5,bank[-1,1]+5.1)
        land_depth=np.interp(z,bank[:,1],bank[:,3]) if sign<0. else 4.6
        landward=1.-ease(-distance,land_depth,land_depth+4.0)
        channelward=1.-ease((x-channel_center)*sign,-4.8,-1.5)
        leave_landfall=ease(np.hypot(x-bx,z-bz),6.1,10.3)
        apron=length*landward*channelward*leave_landfall
        toe=surface-.49-1.25*ease(distance,.3,4.15)
        edge=mix(crest-.03,toe,ease(distance,-.38,2.15))
        land[:]=mix(land,edge,apron)
        flooded=(apron>.30)&(land<surface-.105)
        backfill=(apron>.26)&(land>surface+.13)
        level[:]=np.where(flooded,surface,level)
        wet[:]=np.where(flooded,3,np.where(backfill,0,wet))
    (ax,az,ah),(bx,bz,bh)=plan["east_steps"]
    dx,dz=bx-ax,bz-az
    progress=np.clip(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0.,1.)
    distance=np.hypot(x-ax-dx*progress,z-az-dz*progress)
    stair_bed=(1.-ease(distance,1.38,3.28))*ease(progress,0.,.34)
    land[:]=mix(land,np.minimum(land,mix(ah,bh,progress)-.21),stair_bed)


def moon_bridge_banks(land,level,wet,x,z,detail,plan):
    surface=plan["water"]
    banks=(("west",1.,(-1.15,4.40),(-2.82,2.38),(5.84,10.78),(3.60,6.0),.68,plan["bridge"][0]),
           ("east",-1.,(-.93,3.0),(-1.41,2.74),(9.95,14.44),(2.55,4.56),1.19,plan["bridge"][-1]))
    for bank,bank_sign,reach,approach,end,landing_radius,deep_cut,(foot_x,foot_z,_) in banks:
        marks=np.array(plan["bridge_banks"][bank])
        shore=np.interp(z,marks[:,1],marks[:,0])
        # Move the toe along the surveyed banks without lowering the bridge approaches.
        scallop=(detail-.5)*.48+.23*np.sin(z*.49)+.13*np.sin(z*1.17)
        distance=(x-shore)*bank_sign+scallop
        length=ease(z,*approach)*(1.-ease(z,*end))
        landing=ease(np.hypot(x-foot_x,z-foot_z),*landing_radius)
        cut=ease(distance,*reach)*(1.-ease(distance,8.9,15.4))*length*landing
        depth=.36+deep_cut*ease(distance,.38,5.45)+.08*np.sin(x*.29+z*.38)
        bank_bottom=surface-depth
        land[:]=mix(land,np.minimum(land,bank_bottom),cut)
        flooded=(cut>.18)&(land<surface-.06)
        level[:]=np.where(flooded,surface,level)
        wet[:]=np.where(flooded,3,wet)


def moon_bridge_landings(land,level,wet,x,z,plan):
    rows=plan["bridge"]
    width=plan["bridge_half_width"]
    for first,nearest in ((rows[0],rows[1]),(rows[-1],rows[-2])):
        ax,az,height=first
        dx,dz=np.array(first[:2])-np.array(nearest[:2])
        dx,dz=np.array((dx,dz))/np.hypot(dx,dz)
        along=(x-ax)*dx+(z-az)*dz
        across=np.abs((z-az)*dx-(x-ax)*dz)
        # Leave water below the span while providing a continuous bed through the stone threshold.
        band=(1.-ease(across,width+2.10,width+4.42))*ease(along,-5.90,-2.43)*(1.-ease(along,4.02,9.55))
        ramp=height-.018-.115*np.maximum(0.,along-1.15)
        land[:]=mix(land,ramp,band)
        wet[:]=np.where((band>.36)&(land>level+.27),0,wet)


def market_relief(land,level,wet,px,py,detail,port):
    market=port["market"]
    mx=(px-port["center"][0])*SCALE
    mz=(py-port["center"][1])*SCALE
    x,z=market["gallery"]
    under_gallery=(1.-ease(np.abs(mx-x),15.,18.5))*(1.-ease(np.abs(mz-z),3.8,7.4))
    gallery_level=11.8-.043*z-.018*x
    land[:]=mix(land,gallery_level,under_gallery*(wet==0))
    x,z,rise=market["terrace"]
    approach=ease(mx-x,-3.5,3.5)*(1.-ease(mx-x,10.,17.6))
    terrace_level=11.8-.043*z-.018*mx+rise*approach
    terrace_width=(1.-ease(np.abs(mz-z),4.65,8.9))*ease(mx-x,-8.0,-4.)*(1.-ease(mx-x,10.,17.6))
    land[:]=mix(land,terrace_level,terrace_width*(wet==0))

    x,z,rx,rz,peak=market["ridge"]
    lateral=(py-z)/rz
    shelves=np.hypot((px-x)/rx+(detail-.5)*.105,lateral+(detail-.5)*.128)
    flutes=np.sin((py-z)*1.19+.17*(px-x))+.52*np.cos((py-z)*2.32-.31*(px-x))
    shelves+=.057*np.sin((px-x)*.32+(py-z)*.48)+.024*flutes*ease(shelves,.52,.77)
    summit=1.-(.49*ease(shelves,.52,.65)+.51*ease(shelves,.72,.98))
    outcrop=1.-ease(shelves,.91,1.28)
    plinth=3.35+10.5*(1.-ease(shelves,.66,1.10))
    cut_face=ease(shelves,.49,.68)*(1.-ease(shelves,1.04,1.21))
    mass=plinth+(peak-plinth)*summit+(detail-.5)*3.2+cut_face*flutes*1.9
    land[:]=mix(land,np.maximum(land,mass),outcrop)
    wet[:]=np.where((outcrop>.14)&(land>level+.25),0,wet)
    # Cut a shallow headwater lip into the same cliff field used by collision.
    head,base=market["cascade"]
    dx,dy=base[0]-head[0],base[1]-head[1]
    t=np.clip(((px-head[0])*dx+(py-head[1])*dy)/(dx*dx+dy*dy),0.,1.)
    bed=np.hypot(px-head[0]-dx*t,py-head[1]-dy*t)
    land[:]-=(1.-ease(bed,.68,1.75))*ease(t,.0,.17)*(1.-ease(t,.74,.99))*2.4


def bridge_route(land,level,wet,trace,clearance=1.45):
    path=[]
    for first,last in zip(trace,trace[1:]):
        start,end=np.array(first),np.array(last)
        steps=max(1,int(np.ceil(np.linalg.norm(end-start)/.74)))
        path.extend(start+(end-start)*(i/steps) for i in range(steps))
    path=np.array(path+[trace[-1]])
    x,y=np.rint(path).astype(int).T
    ground=floor_at(land,path)
    water=level[y,x]
    water_body=wet[y,x]
    flooded=(water_body>0)&(ground<water-.59)
    # A string of very small islets between two runs uses one continuous deck.
    edges=np.flatnonzero(np.diff(np.r_[False,flooded,False]))
    spans=[]
    for start,end in zip(edges[::2],edges[1::2]):
        if end-start<2:
            continue
        if spans and start-spans[-1][1]<12:
            spans[-1][1]=end
        else:
            spans.append([start,end])
    distance=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))*SCALE]
    grade=ground+.04
    grade=np.where(flooded,np.maximum(grade,water+clearance),grade)
    # Keep each end level with its approach even if the water grade rises sharply.
    for i in range(1,len(grade)):
        grade[i]=max(grade[i],grade[i-1]-.30*(distance[i]-distance[i-1]))
    for i in range(len(grade)-2,-1,-1):
        grade[i]=max(grade[i],grade[i+1]-.30*(distance[i+1]-distance[i]))
    crossings=[]
    for start,end in spans:
        first=max(0,start-6)
        last=min(len(path)-1,end+6)
        while first>0 and grade[first]-ground[first]>.105:
            first-=1
        while last<len(path)-1 and grade[last]-ground[last]>.105:
            last+=1
        if crossings and first<=crossings[-1][1]+2:
            crossings[-1][1]=max(crossings[-1][1],last)
        else:
            crossings.append([first,last])
    return [[[round(float(path[i,0]),3),round(float(path[i,1]),3),round(float(grade[i]),3)]
             for i in range(first,last+1)] for first,last in crossings]


def country_landscape(land,level,wet,px,py,detail,plan):
    x,y,rx,ry,height,grade,angle=plan["terrace_hill"]
    dx,dy=px-x,py-y
    u=dx*np.cos(angle)+dy*np.sin(angle)
    v=-dx*np.sin(angle)+dy*np.cos(angle)
    reach=np.hypot(u/rx,v/ry)
    hillside=height+grade*u+.075*v
    land[:]=mix(land,np.maximum(land,hillside),(1.-ease(reach,.39,1.09))*(wet==0))
    x,y,rx,ry,surface=plan["pond"]
    shore=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.13
    basin=mix(surface-3.9,surface+2.65,ease(shore,.46,1.31))
    land[:]=mix(land,basin,1.-ease(shore,1.15,1.64))
    water=(shore<1.08)&(land<surface+.04)
    wet[:]=np.where(water,2,wet)
    level[:]=np.where(water,surface,level)
    for way in [plan["ditch"],plan["outlet"]]:
        channel(land,level,wet,way,3,depth=1.68,bank_width=3.9)
        surveyed_channel(land,level,wet,way,1.68,3.7)
    for _,_,x,y,rx,ry,rotation,height,_,_ in plan["plots"]:
        dx,dy=px-x,py-y
        u=dx*np.cos(rotation)+dy*np.sin(rotation)
        v=-dx*np.sin(rotation)+dy*np.cos(rotation)
        reach=np.maximum(np.abs(u)/rx,np.abs(v)/ry)
        land[:]=mix(land,height+.052*v,(1.-ease(reach,.64,1.24))*(wet==0))


def dock_bed(land,px,py,span):
    for a,b in zip(span,span[1:]):
        dx,dy=b[0]-a[0],b[1]-a[1]
        along=np.clip(((px-a[0])*dx+(py-a[1])*dy)/(dx*dx+dy*dy),0,1)
        cross=np.hypot(px-a[0]-dx*along,py-a[1]-dy*along)
        underside=mix(a[2],b[2],along)-.35
        mask=(1.-ease(cross,.74,1.65))*ease(py,span[0][1]-.36,span[0][1]+1.3)
        land[:]=mix(land,np.minimum(land,underside),mask)


def wetland_landscape(land,level,wet,px,py,detail,plan):
    pond_level=.4
    for x,y,rx,ry,height in plan["bluffs"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.25
        rock=(1.-ease(rim,.26,1.10))*.77+(1.-ease(rim,.08,.63))*.23
        land[:]+=rock*height*(wet==0)
    for x,y,rx,ry,height in plan["shelves"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.21
        weight=1.-ease(rim,.54,1.19)
        shoulder=height-.12*rim+(detail-.5)*.25
        land[:]=mix(land,np.maximum(land,shoulder),weight)
        wet[:]=np.where((weight>.20)&(land>level+.24),0,wet)
    for x,y,rx,ry,depth in plan["pools"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.18
        profile=pond_level-mix(depth,.10,ease(rim,.06,.97))
        bank=pond_level+np.maximum(0.,rim-1.)*1.9+.30
        bottom=mix(profile,bank,ease(rim,.91,1.12))
        land[:]=mix(land,bottom,1.-ease(rim,1.02,1.45))
        pool=(rim<1.10)&(land<pond_level+.02)
        wet[:]=np.where(pool,4,wet)
        level[:]=np.where(pool,pond_level,level)
    surveyed_channel(land,level,wet,plan["iris_brook"],1.52,4.3)
    # The exposed gravel bar rises gently to both banks. Only this narrow strip
    # is shallow enough to wade; the rest of the brook keeps its original depth.
    for (x,y,h),(bx,by,bh) in zip(plan["ford"],plan["ford"][1:]):
        dx,dy=bx-x,by-y
        cells=np.s_[min(y,by)-8:max(y,by)+9,min(x,bx)-8:max(x,bx)+9]
        amount=np.clip(((px[cells]-x)*dx+(py[cells]-y)*dy)/(dx*dx+dy*dy),0.,1.)
        across=np.hypot(px[cells]-x-dx*amount,py[cells]-y-dy*amount)
        weight=1.-ease(across,1.18,3.32)
        land[cells]=mix(land[cells],np.maximum(land[cells],mix(h,bh,amount)),weight)
        wet[cells]=np.where((weight>.32)&(land[cells]>pond_level+.16),0,wet[cells])


def coastal_landscape(land,level,wet,px,py,detail,plan):
    sea=.4
    for x,y,rx,ry,height in plan["headlands"]:
        reach=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.14
        shoulders=.68*(1.-ease(reach,.31,1.22))+.32*(1.-ease(reach,.11,.78))
        land[:]+=height*shoulders*(wet==0)
    for x,y,rx,ry,grade in plan["benches"]:
        shore=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.19
        weight=1.-ease(shore,.62,1.27)
        target=grade+(detail-.5)*min(1.44,.25+grade*.024)
        land[:]=mix(land,target,weight)
        wet[:]=np.where((weight>.14)&(land>level+.19),0,wet)
    for x,y,rx,ry,depth in plan["pools"]:
        reach=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.13
        basin=mix(sea-depth,sea+.48,ease(reach,.44,1.16))
        influence=1.-ease(reach,.88,1.37)
        land[:]=mix(land,np.minimum(land,basin),influence)
        flooded=(reach<1.15)&(land<sea+.012)
        wet[:]=np.where(flooded,1,wet)
        level[:]=np.where(flooded,sea,level)


def lake_step_bed(land,level,wet,px,py,plan):
    x,y,inner,length,grade,drop,flatten=plan["stairs"]
    west=(x-px)*SCALE+inner
    lateral=(py-y)*SCALE*flatten
    distance=np.hypot(west,lateral)-inner
    angle=np.arctan2(np.abs(lateral),west)
    cover=(1.-ease(angle,.81,1.18))*ease(distance,-4.2,0.)*(1.-ease(distance,length+1.,length+7.0))
    shore=grade-np.maximum(0.,distance)*drop
    land[:]=mix(land,shore,cover)
    active=cover>.32
    wet[:]=np.where(active&(land>level+.025),0,wet)
    wet[:]=np.where(active&(land<level)&(wet==0),2,wet)


def winter_relief(land,px,py,detail,plan):
    for x,y,summit,sx,sy,angle in plan["massifs"]:
        dx,dy=px-x,py-y
        side=dx*np.cos(angle)+dy*np.sin(angle)
        slope=-dx*np.sin(angle)+dy*np.cos(angle)
        outline=np.hypot(side/sx,slope/sy)+(detail-.5)*.15
        shoulder=1.-ease(outline,.12,1.24)
        spurs=(8.1*np.sin(side*.123+slope*.264)+4.2*np.sin(side*.35-slope*.37))*ease(outline,.23,.83)
        grade=land[y,x]+(summit-land[y,x]+spurs)*shoulder
        land[:]=mix(land,np.maximum(land,grade),1.-ease(outline,.64,1.24))


def winter_shores(land,level,wet,px,py,detail,plan):
    for x,y,rx,ry,grade in plan["shore_shelves"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.17
        weight=1.-ease(rim,.62,1.33)
        target=grade+(detail-.5)*.81
        land[:]=mix(land,target,weight)
        wet[:]=np.where((weight>.18)&(land>level+.24),0,wet)
    surveyed_channel(land,level,wet,plan["stream"],4.6,6.8)
    # The cut right of the overlook gives the ice ribbons a terraced rock bed.
    for a,b in zip(plan["icefall"],plan["icefall"][1:]):
        x,y,h,width=a
        bx,by,bh,bw=b
        dx,dy=bx-x,by-y
        t=np.clip(((px-x)*dx+(py-y)*dy)/(dx*dx+dy*dy),0,1)
        cross=np.hypot(px-x-dx*t,py-y-dy*t)
        bed=mix(h,bh,ease(t,.28,.74))-.42+(detail-.5)*.79
        width=mix(width,bw,t)
        mask=(1.-ease(cross,width*.73,width+3.15))*(wet==0)
        land[:]=mix(land,bed,mask)


def frontier_landscape(land,level,wet,px,py,detail,plan):
    coast,island=plan["stations"]
    dx,dy=island[0]-coast[0],island[1]-coast[1]
    length=np.hypot(dx,dy)
    along=((px-coast[0])*dx+(py-coast[1])*dy)/length**2
    across=np.abs((px-coast[0])*dy-(py-coast[1])*dx)/length
    strait=(1.-ease(across,3.4,12.6))*ease(along,.12,.28)*(1.-ease(along,.72,.88))
    land[:]=mix(land,np.minimum(land,-6.2+(detail-.5)*1.8),strait)
    sea=(strait>.30)&(land<.3)
    level[:]=np.where(sea,.4,level)
    wet[:]=np.where(sea,1,wet)
    for x,y,rx,ry,height in plan["geology"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.13
        land[:]+=height*(1.-ease(rim,.24,1.16))*(wet==0)
    for x,y,rx,ry,height in plan["shelves"]:
        rim=np.hypot((px-x)/rx,(py-y)/ry)+(detail-.5)*.14
        weight=1.-ease(rim,.55,1.32)
        land[:]=mix(land,height+(detail-.5)*.32,weight)
        wet[:]=np.where((weight>.21)&(land>level+.16),0,wet)
    for x,y,rx,ry,height,depth in plan["springs"]+plan["salt_pans"]:
        reach=np.hypot((px-x)/rx,(py-y)/ry) if x<1000 else np.maximum(np.abs(px-x)/rx,np.abs(py-y)/ry)
        rim=reach+(detail-.5)*.08
        bed=mix(height-depth,height+.91,ease(rim,.60,1.17))
        land[:]=mix(land,bed,1.-ease(rim,1.08,1.42))
        in_water=(rim<1.14)&(land<height+.014)
        level[:]=np.where(in_water,height,level)
        wet[:]=np.where(in_water,2 if x<1000 else 4,wet)


def frontier_station_terraces(land,level,wet,px,py,stations):
    coast,island=stations
    dx,dy=island[0]-coast[0],island[1]-coast[1]
    length=np.hypot(dx,dy)
    for side,(x,y,height) in enumerate(stations):
        approach=((px-x)*dx+(py-y)*dy)/length*(1 if side==0 else -1)
        across=np.abs((px-x)*dy-(py-y)*dx)/length
        back=(-7.3,-4.15) if side==0 else (-5.1,-3.15)
        pad=ease(approach,*back)*(1.-ease(approach,.52,1.68))*(1.-ease(across,1.72,3.75))
        land[:]=mix(land,height,pad)
        wet[:]=np.where((pad>.38)&(land>level+.21),0,wet)


def frontier_gorge(land,level,wet,px,py,detail,plan):
    x,y,rim,length,bed,surface=plan["gorge"]
    center=x+1.7*np.sin((py-y)*.119)
    lateral=np.abs(px-center)
    ends=1.-ease(np.abs(py-y),length*.76,length)
    profile=(1.-ease(lateral,rim*.38,rim))*ends
    floor=bed+(detail-.5)*4.1+np.abs(py-y)*.13
    land[:]=mix(land,np.minimum(land,floor),profile)
    in_ravine=(lateral<rim*.36)&(ends>.82)&(land<surface)
    level[:]=np.where(in_ravine,surface,level)
    wet[:]=np.where(in_ravine,3,wet)


def fields(data,port,highland,ruins,river,woodland,country,wetlands,coastal,winter,frontier):
    rng=np.random.default_rng(79483)
    py,px=np.mgrid[0:DEPTH+1,0:WIDTH+1].astype(np.float32)
    broad,medium,detail=noise(rng,74),noise(rng,22),noise(rng,6)
    coast=signed_polygon(COAST,px,py)+(medium-.5)*10.
    land=6.5+(broad-.5)*21.+(medium-.5)*7.8+(detail-.5)*4.
    ridges=np.zeros_like(land)
    for x,y,h,sx,sy in RIDGES:
        profile=((px-x)/sx)**2+((py-y)/sy)**2
        ridges=np.maximum(ridges,np.exp(-profile*1.9)*h)
    crest=1.0-np.abs(2*medium-1.)
    land+=ridges*(.91+(broad-.5)*.37)+((crest-.49)*34.+(detail-.5)*18.)*ease(ridges,20.,90.)
    highland_relief(land,px,py,highland,medium,detail)
    winter_relief(land,px,py,detail,winter)
    shore=.4+np.maximum(coast,0)*.63+(broad-.5)*5.3
    land=mix(shore,land,ease(coast,1.,27.))
    land=np.where(coast<=0,.4+np.maximum(-110.,coast*1.28),land).astype(np.float32)
    level=np.full_like(land,.4)
    wet=np.where(coast<1,1,0).astype(np.uint8)
    lake=signed_polygon(LAKE,px,py)+(medium-.5)*6.8
    shore=np.where(lake>0,.4-mix(2.,27.,ease(lake,0.,32.)),.4-lake*.56)
    land=mix(land,np.minimum(land,shore),ease(lake,-23.,0.))
    wet=np.where(lake>-.85,2,wet)
    glacial=signed_polygon(GLACIER,px,py)+(detail-.5)*3.4
    basin=np.where(glacial>0,144.-np.clip(glacial*.58,1.5,21.),144.+np.maximum(0.,-glacial)*2.1)
    land=mix(land,basin,ease(glacial,-16.,0.))
    level=np.where(glacial>-.85,144.,level)
    wet=np.where(glacial>-.85,5,wet)
    channel(land,level,wet,RIVER_HEAD+river["upper"]+RIVER_MOUTH,3)
    surveyed_channel(land,level,wet,river["upper"],5.7,7.8)
    for stream in DELTA:
        channel(land,level,wet,stream,4)
    channel(land,level,wet,river["millrace"],3,depth=1.45,bank_width=3.4)
    surveyed_channel(land,level,wet,river["millrace"],1.45,3.25)
    marsh=np.exp(-2*((px-1093)/211)**2-2*((py-732)/107)**2)
    ripple=(medium-.5)*5.4+1.65*np.sin(px*.063+py*.102)
    land=mix(land,np.minimum(land,1.8+ripple),ease(marsh,.25,.71))
    wet=np.where((marsh>.38)&(land<.72)&(wet==0),4,wet)
    for x,y,height,radius in LANDINGS:
        distance=np.hypot(px-x,py-y)
        land=mix(land,np.maximum(land,height),1.0-ease(distance,radius*.40,radius))
        wet=np.where((distance<radius)&(land>level+.45),0,wet)

    for point in data["points"]:
        if point["region"]==6:
            continue
        x,y=point["x"],point["y"]
        cells=np.s_[max(0,y-9):min(DEPTH+1,y+10),max(0,x-9):min(WIDTH+1,x+10)]
        distance=np.sqrt((px[cells]-x)**2+(py[cells]-y)**2)
        grade=(1.0-ease(distance,3.,9.))*(wet[cells]==0)
        land[cells]=mix(land[cells],max(3.,land[y,x]),grade)
    port_landscape(land,level,wet,px,py,port)
    for x,y,height,rx,ry in woodland["mounds"]:
        reach=np.hypot((px-x)/rx,(py-y)/ry)
        land[:]+=height*(1.-ease(reach,.12,1.28))*(wet==0)
    channel(land,level,wet,woodland["brook"],3,depth=1.76,bank_width=4.95)
    surveyed_channel(land,level,wet,woodland["brook"],1.76,4.7)
    country_landscape(land,level,wet,px,py,detail,country)
    wetland_landscape(land,level,wet,px,py,detail,wetlands)
    coastal_landscape(land,level,wet,px,py,detail,coastal)
    winter_shores(land,level,wet,px,py,detail,winter)
    frontier_landscape(land,level,wet,px,py,detail,frontier)
    regions=np.full_like(wet,9)
    best=np.full_like(land,1e6)
    widths=[(253,202),(230,240),(214,172),(237,179),(131,112),(214,179),(1,1),(208,121),(423,153),(390,152)]
    for region in data["regions"]:
        index=region["id"]
        if index==6:
            continue
        sx,sy=widths[index]
        distance=((px-region["x"])/sx)**2+((py-region["y"])/sy)**2+(broad-.5)*.33
        regions=np.where(distance<best,index,regions)
        best=np.minimum(best,distance)
    regions=np.where((land>271)&(py<278),8,regions)
    regions=np.where(wet==4,7,regions)
    moon=moon_route(port)
    specs=trail_specs(data,highland,port)+[("港城步道","stone",row) for row in port["connecting_roads"]]
    specs.extend((route[2],route[3],[row[:2] for row in route[4]]) for route in ruins["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in river["routes"])
    road=roads(land,wet,[trace for _,_,trace in specs]+[moon])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in woodland["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in country["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in wetlands["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in coastal["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in winter["routes"])
    specs.extend((name,style,[row[:2] for row in route]) for name,style,route in frontier["routes"])
    highland_layout(land,wet,level,px,py,road,highland,data["points"],detail)
    grade_walkways(land,wet,px,py,road,ruins["terraces"],[row[4] for row in ruins["routes"]],data["points"])
    grade_walkways(land,wet,px,py,road,river["terraces"],[row[2] for row in river["routes"]],data["points"])
    grade_walkways(land,wet,px,py,road,woodland["terraces"],[row[2] for row in woodland["routes"]],data["points"],(.45,1.43))
    grade_walkways(land,wet,px,py,road,country["terraces"],
                   [row[2] for row in country["routes"]]+[country["dock"]],data["points"],(.58,1.47))
    grade_walkways(land,wet,px,py,road,wetlands["terraces"],
                   [row[2] for row in wetlands["routes"] if row[1]!="ford"],data["points"],(.56,1.57))
    grade_walkways(land,wet,px,py,road,coastal["terraces"],[row[2] for row in coastal["routes"]],data["points"],(.62,1.72))
    thaw=next([point["x"],point["y"]] for point in data["points"] if point["id"]==90)
    winter_routes=[row[2] for row in winter["routes"]]
    winter_routes.extend(branch[-3:] for branch in highland["branches"] if branch[-1][:2]==thaw)
    grade_walkways(land,wet,px,py,road,winter["terraces"],winter_routes,data["points"],(.62,1.58),12.2)
    grade_walkways(land,wet,px,py,road,frontier["terraces"],
                   [row[2] for row in frontier["routes"]]+[frontier["stone_span"]],data["points"],(.62,1.68),10.8)
    frontier_station_terraces(land,level,wet,px,py,frontier["stations"])
    frontier_gorge(land,level,wet,px,py,detail,frontier)
    market_relief(land,level,wet,px,py,detail,port)
    old_port_relief(land,level,wet,px,py,port)
    garden_workshop_relief(land,wet,px,py,detail,port)
    library_relief(land,wet,px,py,detail,port)
    inn_quay_relief(land,level,wet,px,py,port)
    moon_relief(land,level,wet,px,py,detail,port)
    dock_bed(land,px,py,country["dock"])
    for stream in ruins["streams"]:
        channel(land,level,wet,stream,3,depth=1.16,bank_width=4.4)
    x,y,landing_height,rx,ry=ruins["causeway_landing"]
    shore=np.hypot((px-x)/rx,(py-y)/ry)
    foot=1.0-ease(shore,.62,1.2)
    land[:]=mix(land,np.maximum(land,landing_height),foot)
    wet[:]=np.where((foot>.19)&(land>level+.23),0,wet)
    lake_step_bed(land,level,wet,px,py,coastal)
    road=np.where(wet==0,road,0)
    clearance=river["bridge_clearance"]|wetlands["clearance"]|{"雪谷木桥":1.0,"冰瀑下湖岸道":.96,"冰湖东岸":1.0}
    routes=[{"name":name,"style":style,"trace":trace,
             "crossings":[] if style=="ford" else bridge_route(land,level,wet,trace,clearance.get(name,1.45))}
            for name,style,trace in specs]
    routes.append(gorge_crossing(land,highland["rope_span"]))
    routes.append(gorge_crossing(land,frontier["stone_span"],"石梁峡谷跨桥","stone",(511.0,535.0),0.0))
    routes.append(old_port_bridge(land,port))
    moon_origin=np.array(port["moon_street"]["pixels"])
    deck=[[*(moon_origin+np.array(row[:2])/SCALE),row[2]] for row in port["moon_street"]["bridge"]]
    routes.append({"name":"月下街桥","style":"stone","half_width":port["moon_street"]["bridge_half_width"],"trace":moon,"crossings":[deck]})
    return packed_field(land,regions|(road<<4)),packed_field(level,wet),routes


def packed_field(height,kind):
    meters=np.clip(np.rint((height+128.)*40.),0,65535).astype(np.uint16)
    return np.dstack((meters>>8,meters&255,kind)).astype(np.uint8)


def shaded_chart(ground, water):
    def elevation(field):
        return (field[:,:,0].astype(np.float32)*256.0+field[:,:,1])*.025-128.0

    height=elevation(ground)
    region=ground[:,:,2]&15
    grade=ground[:,:,2]>>4
    palette=np.array([
        [103,147,91],[137,159,103],[137,151,122],[171,172,105],[157,162,126],
        [129,153,107],[128,145,113],[130,157,113],[151,170,158],[169,150,113],
    ],dtype=np.float32)
    base=palette[region]
    dz,dx=np.gradient(height,MAP_SCALE)
    steep=np.hypot(dx,dz)
    grain=noise(np.random.default_rng(74119),5)
    fold=noise(np.random.default_rng(9115),17)
    rock=ease(steep,.37,1.51)*.80
    stone=np.array([148,157,159],dtype=np.float32)
    base=mix(base,stone,rock[:,:,None])
    snow=(region==8)*ease(height,107.0,211.0)*mix(.93,.70,ease(steep,.57,1.80))
    base=mix(base,np.array([226,238,235]),snow[:,:,None])
    green_shade=(grain-.47)*.20+(fold-.5)*.19
    daylight=(.85+dx*.31+dz*.53)/np.sqrt(1.0+steep*steep)
    shaded=base*np.clip(.66+daylight*.39+green_shade,.59,1.20)[:,:,None]
    shaded=mix(shaded,np.array([205,183,131]),(grade/15.0*.47)[:,:,None])

    water_kind=water[:,:,2]
    depth=elevation(water)-height
    filled=(water_kind>0)&(depth>-.06)
    water_colors=np.array([[0,0,0],[42,92,112],[64,130,147],[69,145,151],
        [75,133,121],[98,155,173]],dtype=np.float32)
    shallow=(1.0-ease(depth,.08,6.6))*(.77+grain*.18)
    tint=mix(water_colors[water_kind],np.array([126,179,173]),shallow[:,:,None])
    tint+=((fold-.5)*7.0)[:,:,None]
    shore=filled&(depth<.67)&(water_kind<=2)
    tint=mix(tint,np.array([168,196,170]),shore[:,:,None]*.38)
    return np.clip(np.where(filled[:,:,None],tint,shaded),0.,255.).astype(np.uint8)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--references",type=Path,help="Folder containing the supplied locations.js")
    args=parser.parse_args()
    path=TABLES/"estate_atlas.json"
    if args.references:
        data=source_atlas(args.references/"locations.js")
    else:
        data=json.loads(path.read_text(encoding="utf-8"))
    data["metresPerPixel"] = MAP_SCALE
    data["origin"] = ORIGIN.tolist()
    port=json.loads((TABLES/"estate_harbor_plan.json").read_text(encoding="utf-8"))
    bridge=port["moon_street"]
    bridge_pin=next(point for point in data["points"] if point["id"]==50)
    bridge_pin["x"],bridge_pin["y"]=bridge["pixels"]
    highland=json.loads((TABLES/"estate_highland_plan.json").read_text(encoding="utf-8"))
    ruins=json.loads((TABLES/"estate_ruins_plan.json").read_text(encoding="utf-8"))
    river=json.loads((TABLES/"estate_river_plan.json").read_text(encoding="utf-8"))
    woodland=json.loads((TABLES/"estate_woodland_plan.json").read_text(encoding="utf-8"))
    country=json.loads((TABLES/"estate_country_plan.json").read_text(encoding="utf-8"))
    wetlands=json.loads((TABLES/"estate_wetlands_plan.json").read_text(encoding="utf-8"))
    coastal=json.loads((TABLES/"estate_coast_plan.json").read_text(encoding="utf-8"))
    winter=json.loads((TABLES/"estate_winter_plan.json").read_text(encoding="utf-8"))
    frontier=json.loads((TABLES/"estate_frontier_plan.json").read_text(encoding="utf-8"))
    data["topography"]={"mainRiver":RIVER_HEAD+river["upper"]+RIVER_MOUTH,"deltaChannels":DELTA}
    terrain,water,routes=fields(data,port,highland,ruins,river,woodland,country,wetlands,coastal,winter,frontier)
    crest=bridge["bridge"][len(bridge["bridge"])//2]
    bridge_pin["x"],bridge_pin["y"]=(np.array(bridge["pixels"])+np.array(crest[:2])/SCALE).tolist()
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    png(MAPS/"estate_atlas_ground.png",terrain)
    png(MAPS/"estate_atlas_water.png",water)
    png(MAPS/"estate_atlas_chart.png",shaded_chart(terrain,water))
    (TABLES/"estate_atlas_routes.json").write_text(json.dumps(routes,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf-8")
    print(f"ATLAS_BAKED {len(data['regions'])} regions, {len(data['points'])} places, {len(data['connections'])} links")


if __name__=="__main__":
    main()
