"""Bake the atlas cave network from continuous chamber and passage fields."""

from collections import defaultdict
from math import cos, pi, sin, tau
from pathlib import Path
import json
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
folder=Path(__file__).parent
sys.path.insert(0,str(folder))
sys.path.insert(0,str(folder.parent/"terrain"))
from princess_estate import box, beam, finish, loft, mat, mesh, point, out
from bake_estate_atlas import png, ease

RG = ("CaveFloor", "CaveWall", "CaveCeiling")
ROCK = [mat("Rainshaped slate",c,.89) for c in ("696a60","53626b","495761")]
PORTAL_ROCK = [mat("Weathered cave rim",c,.93) for c in ("667981","829293","909873","556a71")]
WOOD = mat("Mine timber", "6e5040", .89)
METAL = mat("Oxide fastenings", "505758", .61,.49)


def read_layout():
    plan=json.loads((out/"estate_cave_plan.json").read_text(encoding="utf-8"))
    atlas=json.loads((out/"estate_atlas.json").read_text(encoding="utf-8"))
    rooms={r["id"]:r for r in plan["rooms"]}
    paths=[]
    for a,b,kind in atlas["connections"]:
        if kind!="洞道": continue
        points=[rooms[a]["point"]]+plan["bends"][f"{a}:{b}"]+[rooms[b]["point"]]
        paths.append((rooms[a],rooms[b],np.array(points,dtype=np.float32)))
    return plan,paths


def shapes(plan,paths):
    origin_x,origin_z=plan["field_origin"]
    cells_x,cells_z=plan["field_cells"]
    step=plan["grid"]
    pz,px=np.mgrid[0:cells_z+1,0:cells_x+1].astype(np.float32)
    px=px*step+origin_x
    pz=pz*step+origin_z
    inside=np.full_like(px,-1e4)
    influence=np.zeros_like(px)
    grade=np.zeros_like(px)
    rise=np.zeros_like(px)
    for room in plan["rooms"]:
        x,z=room["point"]
        rx,rz=room["radius"]
        shape=np.hypot((px-x)/rx,(pz-z)/rz)
        inside=np.maximum(inside,(1.-shape)*min(rx,rz))
        weight=np.exp(-shape**2*3.0)*1.85
        influence+=weight
        grade+=room["grade"]*weight
        rise+=room["height"]*weight
    for start,end,path in paths:
        lengths=np.linalg.norm(np.diff(path,axis=0),axis=1)
        total=lengths.sum()
        passed=0.0
        for a,b,length in zip(path,path[1:],lengths):
            dx,dz=b-a
            frac=np.clip(((px-a[0])*dx+(pz-a[1])*dz)/(length*length),0.,1.)
            distance=np.hypot(px-a[0]-dx*frac,pz-a[1]-dz*frac)
            along=(passed+length*frac)/total
            width=4.05+.53*np.sin(along*9.9+start["id"]*.29)
            inside=np.maximum(inside,width-distance)
            weight=np.exp(-(distance/4.65)**2)*1.35
            influence+=weight
            grade+=(start["grade"]+(end["grade"]-start["grade"])*along)*weight
            rise+=(4.7+.68*np.sin(along*9.1))*weight
            passed+=length
    inside+=.57*np.sin(px*.31+pz*.16)+.39*np.cos(pz*.43-px*.19)+.19*np.sin(px*.71+pz*.67)
    floor=grade/np.maximum(.0001,influence)
    floor+=.24*np.sin(px*.24+pz*.16)+.102*np.sin(px*.74-pz*.60)+.18*np.cos(px*.17-pz*.32)
    ceiling=floor+np.clip(rise/np.maximum(.0001,influence),3.4,16.0)*(.74+.26*ease(inside,0.,7.8))
    ceiling+=.41*np.sin(px*.31-pz*.22)+.41*np.cos(pz*.69-px*.11)
    for basin in plan["basins"]:
        x,z=basin["point"]
        rx,rz=basin["radius"]
        range_to=np.hypot((px-x)/rx,(pz-z)/rz)+np.sin(px*.37-pz*.25)*.041
        blend=1.-ease(range_to,.63,1.01)
        floor+=(np.minimum(floor,basin["bed"]+.21*np.sin(px*.76+pz*.31))-floor)*blend
    return px,pz,inside,floor,ceiling


def cut(tri, channel=2):
    poly=[]
    edges=[]
    for a,b in zip(tri,tri[1:]+tri[:1]):
        if a[channel]>=0.: poly.append(a)
        if (a[channel]>=0.)!=(b[channel]>=0.):
            first,last=(a,b) if (a[0],a[1])<(b[0],b[1]) else (b,a)
            f=first[channel]/(first[channel]-last[channel])
            on=first+(last-first)*f
            poly.append(on)
            edges.append(on)
    return poly,edges


class Chunk:
    def __init__(self):
        self.vertices=[]
        self.faces=[]
        self.index={}

    def face(self,points):
        indices=[]
        for v in points:
            key=tuple(round(float(k),4) for k in v)
            if key not in self.index:
                self.index[key]=len(self.vertices)
                self.vertices.append(point(*key))
            indices.append(self.index[key])
        if len(set(indices))==len(indices): self.faces.append(tuple(indices))


def underground():
    plan,paths=read_layout()
    px,pz,inside,floor,ceiling=shapes(plan,paths)
    grad_z,grad_x=np.gradient(inside,plan["grid"])
    skylight=np.hypot((px+102.)/1.13,pz+14.)-4.25+.19*np.sin(px*1.3+pz*.64)
    samples=np.stack([px,pz,inside,floor,ceiling,grad_x,grad_z,skylight],axis=-1)
    sectors=defaultdict(Chunk)
    for z in range(samples.shape[0]-1):
        for x in range(samples.shape[1]-1):
            a,b,c,d=samples[z,x],samples[z,x+1],samples[z+1,x],samples[z+1,x+1]
            if max(a[2],b[2],c[2],d[2])<0.: continue
            ix,iz=x//36,z//36
            for tri in ([a,b,c],[b,d,c]):
                polygon,edges=cut(tri)
                up=[(v[0],v[3],v[1]) for v in polygon]
                for i in range(1,len(up)-1):
                    sectors[(0,ix,iz)].face([up[0],up[i+1],up[i]])
                roof,_=cut(polygon,7)
                crown=[(v[0],v[4],v[1]) for v in roof]
                for i in range(1,len(crown)-1):
                    sectors[(2,ix,iz)].face([crown[0],crown[i],crown[i+1]])
                if len(edges)!=2: continue
                p,q=edges
                if np.linalg.norm(p[:2]-q[:2])<.01: continue
                core=np.mean([v[:2] for v in tri if v[2]>=0],axis=0)
                direction=q[:2]-p[:2]
                outward=np.array([-direction[1],direction[0]],dtype=np.float32)/np.linalg.norm(direction)
                if np.dot(core-(p[:2]+q[:2])*.5,outward)>0: outward=-outward
                columns=[]
                for v in (p,q):
                    shell=[]
                    gradient=v[5:7]
                    magnitude=np.linalg.norm(gradient)
                    wall_normal=-gradient/magnitude if magnitude>.03 else outward
                    for h in (0.,.16,.34,.54,.73,.88,1.):
                        wave=sin(v[0]*.82+v[1]*.74+h*7.9)*.40+cos(v[0]*.29-v[1]*.38+h*9.1)*.38
                        indent=sin(pi*h)*(.56+wave*.78)
                        side=v[:2]+wall_normal*indent
                        shell.append((side[0],v[3]+(v[4]-v[3])*h,side[1]))
                    columns.append(shell)
                for i in range(len(columns[0])-1):
                    strip=[columns[0][i],columns[1][i],columns[1][i+1],columns[0][i+1]]
                    if np.dot(np.array([-direction[1],direction[0]]),outward)>0: strip.reverse()
                    sectors[(1,ix,iz)].face(strip)
    for (kind,x,z),sheet in sorted(sectors.items()):
        if sheet.faces: mesh(f"{RG[kind]}_{x}_{z}",sheet.vertices,sheet.faces,ROCK[kind],kind!=1)
    finish("atlas_underground",combine=False)
    height=np.clip(np.rint((floor+7.)*1250.),0,65535).astype(np.uint16)
    roof=np.clip(np.rint((ceiling+4.)*9.0),0,255).astype(np.uint8)
    clear=np.clip(np.rint(inside*7.0+128),1,255).astype(np.uint8)
    pixels=np.dstack((height>>8,height&255,roof,clear)).astype(np.uint8)
    png(out/"estate_cave_field.png",pixels)
    print("CAVE_NETWORK_BAKED",len(plan["rooms"]),len(paths),sum(len(c.faces) for c in sectors.values()))


def spire(x,y,z,base,height,paint,rng,hang=False):
    sign=-1 if hang else 1
    verts=[]
    rings=8
    count=11
    offsets=[rng.uniform(.73,1.22) for _ in range(count)]
    for ring in range(rings):
        t=ring/(rings-1)
        for i in range(count):
            angle=i*tau/count+ring*.057
            taper=(1.-t)**.73*.95+.045
            r=base*offsets[i]*taper*(.94+.09*sin(ring*1.7+i*.39))
            verts.append(point(x+cos(angle)*r+.27*t**2,y+height*t*sign,z+sin(angle)*r+.13*t**2))
    faces=[]
    for r in range(rings-1):
        for i in range(count):
            j=(i+1)%count
            face=(r*count+i,r*count+j,(r+1)*count+j,(r+1)*count+i)
            faces.append(face if hang else tuple(reversed(face)))
    faces.append(tuple(range((rings-1)*count,rings*count)) if hang else tuple(reversed(range((rings-1)*count,rings*count))))
    mesh("Flowstone strata",verts,faces,paint,True)


def props():
    rng=random.Random(12622)
    for x,z,r,h in ((-.27,0,.72,2.73),(.78,-.38,.42,1.53),(-.83,.36,.42,1.27),(.22,.57,.33,.83)):
        spire(x,-.18,z,r,h,PORTAL_ROCK[1],rng)
    finish("atlas_flowstone_needles")
    for x,z,r,h in ((0,0,.53,2.1),(.75,-.4,.42,1.4),(-.64,.38,.43,1.72),(.20,1.01,.26,.72)):
        spire(x,.10,z,r,h,PORTAL_ROCK[0],rng,True)
    finish("atlas_hanging_flowstone")
    for x,z,r,h in ((0,0,.41,1.57),(.48,.40,.31,1.07),(-.49,.18,.32,1.22),(.23,-.48,.27,.81),(-.12,.54,.23,.81)):
        paint=mat("Veined auric calcite",rng.choice(["7eabcd","6cbcb5","78a9c7"]),.32,.16,.11)
        loft("Six-sided calcite crystal",[(x,-.12,z,r,r),(x+.10,h*.67,z-.08,r*.86,r*.86),
             (x+.27,h,z+.05,r*.057,r*.057)],paint,6,False)
    finish("atlas_calcite_cluster")
    for side in (-1,1):
        x=side*3.05
        beam("Split mine upright",(x,-.19,0),(x-side*.26,4.28,0),.26,WOOD,7)
        beam("Timber knee brace",(x,2.55,0),(x-side*1.47,4.18,0),.139,WOOD,7)
        box("Pegged iron joinery",(x-side*.21,4.10,.254),(.48,.18,.068),METAL,.022)
    box("Toolmarked lintel",(0,4.31,0),(6.10,.39,.44),WOOD,.060)
    finish("atlas_quarry_support")
    mouth()
    furnishings()


def furnishings():
    rng=random.Random(85241)
    verdigris=mat("Cave lantern patinated iron", "466069", .52, .46)
    bronze=mat("Cave lantern rubbed edges", "9d794f", .38, .51)
    honey=mat("Cave lantern amber glass", "ffc679", .29, .07, 1.8)
    oak=mat("Cave peg oak", "795437", .79)
    box("Recessed lantern foot",(0,.092,0),(.47,.18,.41),PORTAL_ROCK[1],.07)
    box("Chamfered wooden stanchion",(0,.82,0),(.157,1.54,.155),oak,.032)
    box("Braced lantern bracket",(.22,1.61,0),(.57,.11,.12),oak,.024)
    beam("Angled bracket brace",(.00,1.16,0),(.40,1.60,0),.094,oak)
    for height in (.25,1.42,1.58):
        box("Banded post collar",(0,height,0),(.183,.069,.18),verdigris,.008)
    x=.406
    beam("Forged hanger",(x,1.61,0),(x,1.48,0),.031,bronze)
    loft("Pressed roof finial",[(x,1.35,0,.191,.183),(x,1.40,0,.178,.171),
         (x,1.472,0,.051,.049),(x,1.51,0,.026,.026)],verdigris,8)
    loft("Pressed bronze lantern sill",[(x,.985,0,.107,.103),(x,1.025,0,.129,.126),
         (x,1.065,0,.140,.133)],bronze,8)
    loft("Amber panes",[(x,1.063,0,.106,.102),(x,1.113,0,.127,.121),
         (x,1.346,0,.151,.145)],honey,8,False)
    for j in range(8):
        angle=j*tau/8
        offset=cos(angle),sin(angle)
        beam("Fine lantern mullion",(x+offset[0]*.106,1.06,offset[1]*.106),
             (x+offset[0]*.152,1.35,offset[1]*.152),.022,verdigris,6)
    finish("atlas_cave_lantern")

    sandstones=[mat("Cistern limestone %d" % i,color,.87) for i,color in
                enumerate(("9d9c8c","a9aeaa","b5b9ad","879696","a6a28c"))]
    span=2.38
    spring=3.68
    for side in (-1,1):
        x=span*side
        for y,width,height in [(0.11,1.20,.22),(.29,1.03,.15),(.49,.84,.29),(.67,.89,.095),
                               (3.39,.87,.19),(3.55,1.0,.16),(3.67,1.13,.14)]:
            box("Moulded cistern footing",(x,y,0),(width,height,width*.83),sandstones[2],.045)
        for i in range(8):
            height=.332
            y=.74+i*(height+.009)
            r=.37-(i/8)*.068
            loft("Jointed octagonal column",[(x,y,0,r,.83*r),(x,y+height,0,r-.012,.83*r)],
                 sandstones[(i+(1 if side>0 else 0))%5],8,False)
    for i in range(17):
        a=i*pi/17+.004
        b=(i+1)*pi/17-.004
        r=span-.29
        edge=.68+.12*(i==8)
        corners=[(cos(k)*radius,spring+sin(k)*radius) for radius,k in [(r,a),(r,b),(r+edge,b),(r+edge,a)]]
        half_depth=.36+.05*(i==8)
        verts=[point(x,y,z) for z in [-half_depth,half_depth] for x,y in corners]
        mesh("Fitted arch voussoir",verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],
             sandstones[2 if i==8 else rng.randrange(5)])
    finish("atlas_cave_cistern_arch")

    fern=[mat("Cave fern %d" % i,color,.91) for i,color in enumerate(("407447","69a15d","9cb679"))]
    for i in range(9):
        angle=i*tau/9+rng.uniform(-.22,.22)
        direction=Vector((cos(angle),sin(angle)))
        side=Vector((-direction.y,direction.x))
        length=rng.uniform(.57,1.09)
        height=rng.uniform(.40,.73)
        rows=[]
        for n in range(10):
            t=n/9
            p=direction*(length*t)
            py=.036+height*sin(t*2.17)
            rows.append((p.x,py,p.y,.010*(1.-t)+.0018,.010*(1.-t)+.0018))
            if n<2: continue
            width=.176*sin(t*pi)**.60+.035
            for sign in (-1,1):
                end=p+side*sign*width+direction*.089
                half=direction*(.06*(1.-.36*t))
                ridge=(p+end)*.5
                verts=[point(p.x,py,p.y),point(ridge.x-half.x,py+.018,ridge.y-half.y),
                       point(end.x,py+.020+.06*t,end.y),point(ridge.x+half.x,py+.027,ridge.y+half.y),
                       point(ridge.x,py+.045,ridge.y)]
                faces=[(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
                mesh("Folded fern leaflet",verts,faces,fern[(i+n)%3],True)
        loft("Fern rachis",rows,fern[0],5)
    finish("atlas_cave_ferns")


def mouth():
    outer=[(-8.9,-.92),(-8.1,1.62),(-6.9,3.13),(-5.9,3.65),(-5.0,5.07),(-3.45,5.23),(-2.19,6.38),
           (-.33,6.20),(1.18,6.44),(3.26,5.80),(5.24,4.71),(5.92,3.49),(7.24,2.95),(7.63,1.87),(8.31,-.90)]
    inner=[(-2.81,-.76),(-2.77,.37),(-2.68,1.45),(-2.42,2.30),(-1.89,3.06),(-1.37,3.26),(-.72,3.71),
           (.24,3.65),(.78,3.67),(1.34,3.44),(1.91,3.10),(2.43,2.43),(2.62,1.75),(2.81,.78),(2.80,-.72)]
    bands=[]
    for ring in range(8):
        band=[]
        for i,((xi,yi),(xo,yo)) in enumerate(zip(inner,outer)):
            phase=sin(i*.87)+cos(i*2.05)*.59
            if ring<5:
                ratio=(0.,.21,.48,.72,1.)[ring]
                x=xi+(xo-xi)*ratio
                y=yi+(yo-yi)*ratio
                z=(.78,1.22,1.02,.43,-.47)[ring]+phase*(.20+.10*ratio)
            else:
                step=(ring-4)/3
                x=xo*(1.-.14*step)+step*1.16
                y=yo*(1.-.66*step)-step*.73
                z=-.47-5.85*step+phase*.21
            band.append(point(x,y,z))
        bands.append(band)
    for j in range(len(bands)-1):
        for i in range(len(inner)-1):
            corners=(bands[j][i],bands[j+1][i],bands[j+1][i+1],bands[j][i+1])
            mesh("Eroded limestone ledge",corners,[(0,1,2),(0,2,3)],PORTAL_ROCK[(i+2*j+(i//4))%4])
    for i in range(len(inner)-1):
        a,b=bands[0][i:i+2]
        c=point(inner[i+1][0]*.93,inner[i+1][1]*.90,-2.32)
        d=point(inner[i][0]*.93,inner[i][1]*.90,-2.32)
        mesh("Receding cave reveal",(a,b,c,d),[(0,1,2,3)],PORTAL_ROCK[3])
    finish("atlas_weathered_cave_mouth")


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    if "props" not in sys.argv:
        underground()
    if "shell" not in sys.argv:
        props()


if __name__=="__main__":
    main()
