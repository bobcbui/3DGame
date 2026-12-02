"""Build the shared meadow vegetation meshes. Uses only the Python standard library."""
from pathlib import Path
import json
import math
import random
import struct

TAU = math.tau

def add(a, b):
    return tuple(x+y for x,y in zip(a,b))

def mul(v, s):
    return tuple(x*s for x in v)

def norm(v):
    return mul(v, 1/max(1e-8, math.sqrt(sum(c*c for c in v))))

def cross(a,b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])

def mix(a,b,t):
    return add(mul(a,1-t),mul(b,t))

def rgb(h):
    return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))

class Mesh:
    def __init__(self):
        self.pos, self.normal, self.color, self.uv, self.index = [], [], [], [], []

    def vertex(self,p,n,c,uv):
        self.pos.append(p)
        self.normal.append(norm(n))
        self.color.append(tuple(min(1,max(0,x)) for x in c))
        self.uv.append(uv)
        return len(self.pos)-1

    def quad(self,a,b,c,d):
        self.index.extend((a,b,c,a,c,d))

def branch(mesh, points, radii, rng):
    rings=[]
    colors=[mul(rgb('847055'),rng.uniform(.80,1.10)) for _ in range(8)]
    for i,(p,r) in enumerate(zip(points,radii)):
        axis=norm(add(points[min(i+1,len(points)-1)],mul(points[max(0,i-1)],-1)))
        u=norm(cross((0,0,1),axis))
        v=cross(axis,u)
        ring=[]
        for k in range(8):
            a=TAU*k/8
            radial=add(mul(u,math.cos(a)),mul(v,math.sin(a)))
            ring.append(mesh.vertex(add(p,mul(radial,r)),radial,colors[k],(0,0)))
        if rings:
            for k in range(8):
                j=(k+1)%8
                mesh.quad(rings[-1][k],rings[-1][j],ring[j],ring[k])
        rings.append(ring)

def lobe(mesh, center, size, rng, palette):
    dark,light=palette
    phase=rng.uniform(0,TAU)
    def surface(a,lat):
        y=math.sin(lat)
        radial=math.cos(lat)
        warp=1+.12*math.sin(3*a+phase+1.6*y)+.072*math.sin(5*a-phase-2.4*y)+.047*math.sin(9*a+3*y)
        n=(radial*math.cos(a), y, radial*math.sin(a))
        p=add(center,(size[0]*n[0]*warp,size[1]*(y+.09*radial*math.sin(3*a+phase)),size[2]*n[2]*warp))
        l=max(0,min(1,.40+.38*y+.14*math.cos(a-.7)+.07*math.sin(4*a+2*y)))
        return p,n,l
    rings=[]
    for j in range(9):
        lat=-math.pi/2+math.pi*j/8
        ring=[]
        for k in range(25):
            a=TAU*k/24
            p,n,l=surface(a,lat)
            ring.append(mesh.vertex(p,n,mix(dark,light,l),(.62,l)))
        if rings:
            for k in range(24):
                mesh.quad(rings[-1][k],ring[k],ring[k+1],rings[-1][k+1])
        rings.append(ring)
    # Layered outer sprays break the silhouette and catch the light along each bough.
    for _ in range(125):
        a=rng.uniform(0,TAU)
        lat=math.asin(rng.uniform(-.93,.96))
        p,n,l=surface(a,lat)
        tangent=(-math.sin(a),0,math.cos(a))
        p=add(p,mul(n,.025))
        scale=rng.uniform(.65,1.24)
        spray=norm(add(mul(tangent,rng.uniform(-.95,.95)),(n[0]*.68,rng.uniform(-.86,.18),n[2]*.68)))
        for j in range(5):
            side=(-1)**j
            base=add(p,mul(spray,j*.055*scale))
            direction=norm(add(mul(spray,.55),add(mul(tangent,side*.70),(n[0]*.18,-.18,n[2]*.18))))
            span=norm(cross(direction,(n[0],.85,n[2])))
            length=rng.uniform(.17,.29)*scale
            width=length*rng.uniform(.23,.34)
            middle=add(base,mul(direction,.47*length))
            color=mix(dark,light,max(0,min(1,l+rng.uniform(-.10,.20))))
            normal=norm(add(n,(0,.42,0)))
            pts=[base,add(middle,mul(span,width)),add(base,mul(direction,length)),add(middle,mul(span,-width))]
            ids=[mesh.vertex(v,normal,mul(color,b),(.86+.12*(i==2),l)) for i,(v,b) in enumerate(zip(pts,[.90,1,1.05,.98]))]
            mesh.quad(*ids)

def tree(seed):
    rng=random.Random(seed)
    m=Mesh()
    lean=rng.uniform(-.6,.6)
    shift=rng.uniform(-.55,.55)
    branch(m,[(0,-.10,0),(.05,.36,.02),(lean*.35,1.73,shift*.2),(lean,2.9,shift),(lean+.35,4.15,shift+.25)],[.39,.29,.23,.16,.066],rng)
    for k in range(5):
        a=TAU*k/5+rng.uniform(-.4,.4)
        x,z=math.cos(a),math.sin(a)
        branch(m,[(.04,.42,0),(x*.25,.18,z*.25),(x*.68,-.04,z*.68)],[.13,.13,.028],rng)
    palette=(rgb('396952'),rgb(rng.choice(['96bc68','a4c26a','a4bf69','95b96d'])))
    for k in range(6):
        a=TAU*k/6+rng.uniform(-.30,.30)
        r=rng.uniform(1.25,2.2)
        h=rng.uniform(3.30,4.45)
        end=(lean+math.cos(a)*r,h,shift+math.sin(a)*r)
        start=(lean*.65,2.15+.12*k,shift*.55)
        mid=add(mix(start,end,.57),(0,-.27,0))
        branch(m,[start,mid,end],[.15,.105,.038],rng)
        fork=add(mix(mid,end,.67),(-math.sin(a)*.65,.36,math.cos(a)*.65))
        branch(m,[mid,fork],[.071,.023],rng)
        lobe(m,end,(rng.uniform(1.25,1.67),rng.uniform(.68,1.05),rng.uniform(1.14,1.49)),rng,palette)
    lobe(m,(lean+.24,4.86,shift),(1.83,1.17,1.61),rng,palette)
    return m

def grass(seed):
    rng=random.Random(seed)
    m=Mesh()
    for k in range(13):
        a=rng.uniform(0,TAU)
        radius=rng.uniform(0,.18)
        x,z=math.cos(a),math.sin(a)
        h=rng.uniform(.13,.30)*(1-.85*radius)
        bend=rng.uniform(.22,.69)*h
        width=rng.uniform(.010,.020)
        ox,oz=x*radius,z*radius
        heading=a+rng.uniform(-.88,.88)
        dx,dz=math.cos(heading),math.sin(heading)
        hue=rng.uniform(.84,1.10)
        color=(hue,.95,.87)
        pairs=[]
        for t,w in [(0,.52),(.46,1),(.77,.52)]:
            c=(ox+dx*bend*t*t,h*t,oz+dz*bend*t*t)
            across=(-dz*width*w,0,dx*width*w)
            pairs.append([m.vertex(add(c,mul(across,s)),(0,1,0),color,(s*.5+.5,t)) for s in [-1,1]])
        for j in range(2):
            m.quad(*pairs[j],pairs[j+1][1],pairs[j+1][0])
        tip=m.vertex((ox+dx*bend,h,oz+dz*bend),(0,1,0),color,(.5,1))
        m.index.extend((*pairs[-1],tip))
    return m

def export(named, path):
    doc={'asset':{'version':'2.0'},'buffers':[],'bufferViews':[],'accessors':[],'meshes':[],'nodes':[],'scenes':[{'nodes':[]}],'scene':0}
    data=bytearray()
    def accessor(values,fmt,kind,component, bounds=False):
        while len(data)%4:data.append(0)
        offset=len(data)
        for v in values:data.extend(struct.pack('<'+fmt,*v))
        doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data)-offset})
        acc={'bufferView':len(doc['bufferViews'])-1,'componentType':component,'count':len(values),'type':kind}
        if bounds:
            acc['min']=list(map(min,zip(*values)))
            acc['max']=list(map(max,zip(*values)))
        doc['accessors'].append(acc)
        return len(doc['accessors'])-1
    for name,m in named:
        attrs={key:accessor(vals,fmt,kind,5126,key=='POSITION') for key,vals,fmt,kind in [
            ('POSITION',m.pos,'3f','VEC3'),('NORMAL',m.normal,'3f','VEC3'),('COLOR_0',m.color,'3f','VEC3'),('TEXCOORD_0',m.uv,'2f','VEC2')]}
        ix=accessor([(i,) for i in m.index],'H','SCALAR',5123)
        i=len(doc['meshes'])
        doc['meshes'].append({'name':name,'primitives':[{'attributes':attrs,'indices':ix}]})
        doc['nodes'].append({'name':name,'mesh':i})
        doc['scenes'][0]['nodes'].append(i)
    while len(data)%4:data.append(0)
    doc['buffers'].append({'byteLength':len(data)})
    meta=json.dumps(doc,separators=(',',':')).encode()
    meta+=b' '*((-len(meta))%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(meta)+len(data))+struct.pack('<I4s',len(meta),b'JSON')+meta+struct.pack('<I4s',len(data),b'BIN\0')+data)

if __name__=='__main__':
    target=Path(__file__).resolve().parents[1]/'games'/'cultivation'/'assets'/'meadow_plants.glb'
    export([('Oak'+str(i),tree(6387+i)) for i in range(3)]+[('GrassTuft',grass(901))],target)

