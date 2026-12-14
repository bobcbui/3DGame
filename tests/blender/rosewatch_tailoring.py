"""Original graphite field coat built in the Shino rig's glTF bind space."""

from collections import defaultdict
from math import cos, pi, sin
import struct

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def mix(a, b, weight):
    return a + (b - a) * weight


def smooth(a, b, value):
    t = max(0, min(1, (value - a) / (b - a)))
    return t * t * (3 - 2 * t)


class Panel:
    def __init__(self):
        self.points, self.uv, self.weights, self.faces = [], [], [], []

    def sheet(self, rows, cols, sample, reverse=False):
        start = len(self.points)
        for row in range(rows + 1):
            v = row / rows
            for col in range(cols + 1):
                u = col / cols
                point, weights = sample(u, v)
                self.points.append(point)
                self.uv.append((u, v))
                self.weights.append(weights)
                if row < rows and col < cols:
                    i = start + row * (cols + 1) + col
                    face = (i, i + 1, i + cols + 2, i + cols + 1)
                    self.faces.append(tuple(reversed(face)) if reverse else face)


class Tailor:
    # height, shoulder width, front depth, back depth, depth offset
    BODY = [
        (.934, .145, .135, .128, -.006), (.973, .137, .134, .115, -.006),
        (1.028, .124, .127, .101, -.006), (1.084, .123, .114, .086, -.004),
        (1.155, .136, .114, .089, -.002), (1.213, .149, .108, .088, .003),
        (1.264, .160, .099, .078, .004), (1.294, .153, .087, .071, .007),
        (1.320, .107, .071, .064, .011), (1.340, .063, .056, .058, .013),
    ]

    def __init__(self, joints, doc, binary, skin):
        self.joints = joints
        self.panels = defaultdict(Panel)
        attrs = skin["attributes"]
        self.skin_positions = [Vector(p) for p in read_accessor(doc,binary,attrs["POSITION"])]
        self.skin_joints = read_accessor(doc,binary,attrs["JOINTS_0"])
        self.skin_weights = read_accessor(doc,binary,attrs["WEIGHTS_0"])
        ids = [i for (i,) in read_accessor(doc,binary,skin["indices"])]
        self.arm_faces = [face for face in zip(ids[::3],ids[1::3],ids[2::3])
                          if all(abs(self.skin_positions[i].x)>.225 for i in face)]
        self.arm_skin = BVHTree.FromPolygons(self.skin_positions,self.arm_faces,all_triangles=True)

    def weights(self, *values):
        return [(self.joints[name], weight) for name, weight in values if weight > 1e-5]

    def torso_weights(self, y):
        if y < 1.035:
            w = smooth(.939, 1.035, y)
            return self.weights(("J_Bip_C_Hips", 1-w), ("J_Bip_C_Spine", w))
        if y < 1.24:
            w = smooth(1.035, 1.205, y)
            return self.weights(("J_Bip_C_Spine", 1-w), ("J_Bip_C_Chest", w))
        w = .80 * smooth(1.308, 1.379, y)
        return self.weights(("J_Bip_C_Chest", 1-w), ("J_Bip_C_Neck", w))

    def body_point(self, theta, y, room=0):
        a, b = next(((a, b) for a, b in zip(self.BODY, self.BODY[1:]) if a[0] <= y <= b[0]),
                    (self.BODY[-2], self.BODY[-1]))
        t = max(0, min(1, (y-a[0])/(b[0]-a[0])))
        w, front, back, center = [mix(x, z, t) for x, z in zip(a[1:], b[1:])]
        s, c = sin(theta), cos(theta)
        fold = .0024*sin(7*theta + (y-.95)*7.0) * smooth(1.28, 1.018, y)
        return Vector((s*(w+room+fold), y, center-c*((front if c>=0 else back)+room+fold)))

    def coat(self):
        cloth = self.panels["Tops_Wool_CLOTH"]
        cloth.sheet(24, 64, lambda u,v: self.torso_sample((u-.5)*2*pi, mix(.934,1.340,v)), True)
        # A tall standing collar with a lowered opening, over a layered vest and lapels.
        def collar(u, v):
            theta = mix(.14, 2*pi-.14, u)
            c = max(0,cos(theta))
            y = mix(1.323, 1.372-.017*c*c, v)
            p = Vector((sin(theta)*mix(.067,.062,v), y, .013-cos(theta)*mix(.060,.058,v)))
            return p, self.torso_weights(y)
        # Cut the braid into the fabric. Both materials share the analytic
        # boundary and its neck weights, so there is no coplanar overlay.
        seam = .89
        self.panels["Tops_Lapel_DETAIL"].sheet(7, 48, lambda u,v: collar(u, seam*v), True)
        self.panels["Tops_Piping_DETAIL"].sheet(2, 48, lambda u,v: collar(u, mix(seam,1.,v)), True)
        for side in [-1, 1]:
            self.sleeve(side)
            def lapel(u, v, side=side):
                y = mix(1.108, 1.337, v)
                angle = mix(.14, .48, v) + (u-.5) * (.105 + .23*sin(pi*v))
                return self.torso_sample(side*angle, y, .008 + .002*sin(pi*u))
            braid = .885
            self.panels["Tops_Lapel_DETAIL"].sheet(19, 8, lambda u,v: lapel(braid*u,v), side > 0)
            self.panels["Tops_Piping_DETAIL"].sheet(19, 2, lambda u,v: lapel(mix(braid,1.,u),v), side > 0)
            def vest(u, v, side=side):
                return self.torso_sample(side * u * mix(.09,.36,v), mix(1.075, 1.334, v), .004)
            self.panels["Tops_Vest_DETAIL"].sheet(17, 7, vest, side > 0)
            self.hem(side)
        # Narrow leather belt, inset buckle and small embossed metal fasteners.
        self.panels["Tops_Lapel_DETAIL"].sheet(4, 64, lambda u,v: self.torso_sample(u*2*pi, mix(.957,.986,v), .009), True)
        self.emblem(.0, .972, .021, .016, "Tops_Piping_DETAIL")
        self.emblem(.0, .972, .009, .008, "Tops_Inlay_DETAIL", .017)
        for y in [1.022, 1.062, 1.110, 1.157]:
            self.emblem(.155, y, .0048, .0058, "Tops_Piping_DETAIL", .012)
        self.emblem(2.86, 1.251, .019, .026, "Tops_Piping_DETAIL")
        self.emblem(2.86, 1.251, .010, .014, "Tops_Inlay_DETAIL", .018)

    def torso_sample(self, theta, y, room=0):
        return self.body_point(theta,y,room), self.torso_weights(y)

    def emblem(self, theta, y, width, height, surface, room=.013):
        # The folded lozenge gives the clasp real bevels in silhouette.
        outer, inner = [], []
        for angle in [0, .5*pi, pi, 1.5*pi]:
            row = y + height*sin(angle)
            outer.append(self.body_point(theta+cos(angle)*width/.13,row,room))
            inner.append(self.body_point(theta+cos(angle)*width*.65/.13,y+height*.65*sin(angle),room+.003))
        panel = self.panels[surface]
        start = len(panel.points)
        panel.points.extend(outer + inner)
        panel.uv.extend([(.5,.5)]*8)
        panel.weights.extend(self.torso_weights(p.y) for p in outer+inner)
        for i in range(4):
            j = (i+1)%4
            panel.faces.append((start+i,start+j,start+j+4,start+i+4))
        panel.faces.append(tuple(start+i for i in [4,5,6,7]))

    def sleeve(self, side):
        limb = "R" if side > 0 else "L"
        def sample(u, v, edge=0):
            angle = 2*pi*u
            shoulder_seam = smooth(.02,.26,v)
            x = mix(.069, .532, v)
            y = mix(1.273, mix(1.294, 1.283, v), shoulder_seam)
            z = mix(.005, -.017, v)
            width = mix(.032,mix(.055,.037,v),shoulder_seam) + .007*sin(v*pi) + .0023*sin(v*39+2*angle)*sin(pi*v)
            p = Vector((side*x,y+cos(angle)*(width+edge),z+sin(angle)*(.94*width+edge)))
            shoulder = 1-smooth(.12,.34,v)
            elbow = smooth(.44,.67,v)
            wrist = smooth(.91,1.0,v)*.38
            weights = self.weights(("J_Bip_C_Chest",shoulder), (f"J_Bip_{limb}_UpperArm",(1-shoulder)*(1-elbow)),
                (f"J_Bip_{limb}_LowerArm",(1-shoulder)*elbow*(1-wrist)), (f"J_Bip_{limb}_Hand",(1-shoulder)*elbow*wrist))
            if x > .255:
                weights = self.arm_weights(p, weights, smooth(.255,.31,x))
            return p, weights
        self.panels["Tops_Wool_CLOTH"].sheet(26,32,sample,side<0)
        self.panels["Tops_Lapel_DETAIL"].sheet(6,32,lambda u,v: sample(u,mix(.910,1,v),.004),side<0)
        for low, high in [(.918,.933),(.979,.993)]:
            self.panels["Tops_Piping_DETAIL"].sheet(2,32,lambda u,v: sample(u,mix(low,high,v),.005),side<0)

    def arm_weights(self, point, base, blend):
        nearest, _, face, _ = self.arm_skin.find_nearest(point)
        indices = self.arm_faces[face]
        a,b,c = (self.skin_positions[i] for i in indices)
        ab,ac,ap = b-a,c-a,nearest-a
        d00,d01,d11 = ab.dot(ab),ab.dot(ac),ac.dot(ac)
        denominator = d00*d11-d01*d01
        if denominator < 1e-15:
            return base
        v = (d11*ap.dot(ab)-d01*ap.dot(ac))/denominator
        w = (d00*ap.dot(ac)-d01*ap.dot(ab))/denominator
        weights = defaultdict(float)
        for i, contribution in zip(indices,[1-v-w,v,w]):
            for joint, amount in zip(self.skin_joints[i],self.skin_weights[i]):
                weights[joint] += max(0,contribution)*amount*blend
        for joint, amount in base:
            weights[joint] += amount*(1-blend)
        return list(weights.items())

    def hem(self, side):
        limb = "R" if side > 0 else "L"
        def sample(u, v, room=0):
            angle = mix(.14+.32*v, pi-(.015+.17*v), u)
            c = cos(angle)
            drop = .30 + .064*smooth(.35,2.6,angle) - .021*smooth(2.5,3.1,angle)
            fold = .006*sin(14*angle+.8)*v + .003*sin(22*angle+v*2)
            waist = self.body_point(side*angle,.944,room)
            p = Vector((waist.x+side*sin(angle)*(.038*v+fold), .944-v*drop,
                waist.z-c*((.028 if c>0 else .048)*v+fold)))
            swing = smooth(.12,1.0,v)
            side_w = sin(angle)**4
            front_w = (1-side_w) if c>=0 else 0.0
            back_w = (1-side_w)-front_w
            weights = self.weights(("J_Bip_C_Hips",1-swing), (f"J_Sec_{limb}_SkirtSide",swing*side_w),
                (f"J_Sec_{limb}_SkirtFront",swing*front_w), (f"J_Sec_{limb}_SkirtBack",swing*back_w))
            return p, weights
        self.panels["Tops_Wool_CLOTH"].sheet(20,25,sample,side<0)
        self.panels["Tops_Vest_DETAIL"].sheet(20,4,lambda u,v: sample(u*.11,v-.001,.003),side<0)
        for which in [0,1]:
            self.panels["Tops_Piping_DETAIL"].sheet(20,2,
                lambda u,v: sample(mix(.0,.015,u) if which==0 else mix(.985,1,u),v,.003),side<0)
        self.panels["Tops_Piping_DETAIL"].sheet(2,25,lambda u,v: sample(u,mix(.971,1,v),.003),side<0)

    def boots(self):
        for side in [-1,1]:
            limb = "R" if side > 0 else "L"
            def sample(u, v, room=0):
                angle = 2*pi*u
                x = side*mix(.044,.050,v) + sin(angle)*(mix(.036,.047,v)+room)
                y = mix(.063,.203,v)
                z = mix(.021,.032,v) - cos(angle)*(mix(.081,.042,v)+room)
                ankle = smooth(.108,.167,y)
                return Vector((x,y,z)), self.weights((f"J_Bip_{limb}_Foot",1-ankle),(f"J_Bip_{limb}_LowerLeg",ankle))
            self.panels["Shoes_Upper_DETAIL"].sheet(10,32,sample,True)
            self.panels["Shoes_Welt_DETAIL"].sheet(3,32,lambda u,v: sample(u,mix(.875,.951,v),.002),True)


def read_accessor(doc, binary, index):
    accessor = doc["accessors"][index]
    view = doc["bufferViews"][accessor["bufferView"]]
    abc = {5123:"H", 5125:"I", 5126:"f"}[accessor["componentType"]]
    dimensions = {"SCALAR":1, "VEC2":2, "VEC3":3, "VEC4":4}
    item = struct.Struct("<"+abc*dimensions[accessor["type"]])
    start = view.get("byteOffset",0)+accessor.get("byteOffset",0)
    step = view.get("byteStride",item.size)
    return [item.unpack_from(binary,start+i*step) for i in range(accessor["count"])]


def leg_surface(doc, binary, primitive, bottom, top, room, shoes=False):
    panel = Panel()
    attrs = primitive["attributes"]
    data = {a:read_accessor(doc,binary,attrs[a]) for a in ["POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"]}
    ids = [i for (i,) in read_accessor(doc,binary,primitive["indices"])]
    seen = {}
    for tri in zip(ids[::3],ids[1::3],ids[2::3]):
        if not shoes and not all(bottom <= data["POSITION"][i][1] <= top for i in tri):
            continue
        for i in tri:
            if i in seen:
                continue
            p = Vector(data["POSITION"][i])
            n = Vector(data["NORMAL"][i]).normalized()
            # Keep fit at the waist and narrow the trouser cuff inside the boot.
            amount = room if shoes else room*(.70+.30*sin(pi*smooth(.13,.97,p.y)))*mix(.22,1.0,smooth(.18,.26,p.y))
            p += n*amount
            seen[i] = len(panel.points)
            panel.points.append(p)
            panel.uv.append(data["TEXCOORD_0"][i])
            panel.weights.append(list(zip(data["JOINTS_0"][i],data["WEIGHTS_0"][i])))
        panel.faces.append(tuple(seen[i] for i in tri))
    return panel


def material(doc, name, color, roughness=.74, metallic=0):
    doc["materials"].append({"name":"Rosewatch_Wear_"+name,"doubleSided":True,"pbrMetallicRoughness":{
        "baseColorFactor":[*color,1.0],"roughnessFactor":roughness,"metallicFactor":metallic}})
    return len(doc["materials"])-1


def primitive(doc, binary, panel, material_id, append):
    # Blender computes the normal frame and triangle tessellation for each panel.
    mesh = bpy.data.meshes.new("Rosewatch tailored panel")
    mesh.from_pydata(panel.points,[],panel.faces)
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()
    mesh.calc_loop_triangles()
    indices = [(i,) for tri in mesh.loop_triangles for i in tri.vertices]
    normals = [tuple(v.normal) for v in mesh.vertices]
    bpy.data.meshes.remove(mesh)
    ids, weights = [], []
    for row in panel.weights:
        strongest = sorted(row,key=lambda entry:entry[1],reverse=True)[:4]
        strongest += [(0,0)]*(4-len(strongest))
        total = sum(w for _,w in strongest)
        ids.append(tuple(i for i,_ in strongest))
        weights.append(tuple(w/total for _,w in strongest))
    attrs = {
        "POSITION":append(doc,binary,panel.points,"fff","VEC3",34962),
        "NORMAL":append(doc,binary,normals,"fff","VEC3",34962),
        "TEXCOORD_0":append(doc,binary,panel.uv,"ff","VEC2",34962),
        "JOINTS_0":append(doc,binary,ids,"HHHH","VEC4",34962),
        "WEIGHTS_0":append(doc,binary,weights,"ffff","VEC4",34962),
    }
    return {"attributes":attrs,"indices":append(doc,binary,indices,"H","SCALAR",34963),"material":material_id,"mode":4}


def tailor(doc, binary, append):
    body_node = next(n for n in doc["nodes"] if n.get("name")=="Body")
    joints = {doc["nodes"][joint]["name"]:i for i,joint in enumerate(doc["skins"][body_node["skin"]]["joints"])}
    body = doc["meshes"][body_node["mesh"]]
    source = {p["material"]:p for p in body["primitives"]}
    outfit = Tailor(joints,doc,binary,source[9])
    outfit.coat()
    outfit.boots()
    outfit.panels["Bottoms_Wool_CLOTH"] = leg_surface(doc,binary,source[9],.092,1.003,.019)
    outfit.panels["Shoes_Leather_CLOTH"] = leg_surface(doc,binary,source[13],0,0,.0018,shoes=True)
    palette = {
        "Tops_Wool_CLOTH": ((.072,.078,.090),.75,0.0),
        "Tops_Lapel_DETAIL": ((.115,.108,.108),.67,0.0),
        "Tops_Vest_DETAIL": ((.107,.206,.214),.61,0.0),
        "Tops_Piping_DETAIL": ((.54,.35,.174),.39,.48),
        "Tops_Inlay_DETAIL": ((.139,.4,.38),.26,.10),
        "Bottoms_Wool_CLOTH": ((.053,.060,.070),.77,0.0),
        "Shoes_Leather_CLOTH": ((.031,.024,.028),.44,0.0),
        "Shoes_Upper_DETAIL": ((.056,.044,.042),.48,0.0),
        "Shoes_Welt_DETAIL": ((.139,.092,.063),.49,0.0),
    }
    body["primitives"] = [source[9]]
    for name, panel in outfit.panels.items():
        body["primitives"].append(primitive(doc,binary,panel,material(doc,name,*palette[name]),append))
