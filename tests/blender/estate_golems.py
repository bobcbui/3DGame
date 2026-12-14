"""Estate variants of sculpt_beasts.golem, Y-up, looking towards +Z.

Run Blender 4.5 blender-launcher.exe --background --factory-startup
--python tests/blender/estate_golems.py -- games/princess/assets/fauna
"""
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sculpt_beasts as sculpt
from sculpt_beasts import rgb, blender


# All cuts are drawn in the original sculpt's XY front elevation. The raised
# courses taper back into the armour, leaving a chipped light-catching rim.
SLATE = ("283b50", "657e8a", "aec3be")
DEEP = ("182438", "384d59", "6d8991")
GOLD = ("824328", "e59b45", "ffe096")
MOSS = ("475632", "91a957", "dbe98c")
BRONZE = ("493634", "996339", "c59147")
VEIN = ("184454", "399d9c", "a7f8de")
JADE = ("106086", "3fd7cf", "cdfff0")
LIGHT = ("409ca8", "99f8d9", "fffde0")


def sculpt_variant(ancient):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    origin = sculpt.pivot("Source")
    sculpt.golem(origin)
    joints = {"Base": (None,(0,0,0)), "Chest": (None,(0,0,0)),
              "Head": ("Chest",(0,.299,.063)), "Core": ("Chest",(0,.044,.237))}
    for s, arm in [(-1,"L"), (1,"R")]:
        joints["Arm"+arm] = ("Chest",(s*.420,.196,-.014))
        joints["Elbow"+arm] = ("Arm"+arm,(s*.538,-.006,.006))
        joints["Fist"+arm] = ("Elbow"+arm,(s*.575,-.132,.034))
    pieces = {name: [] for name in joints}
    for obj in list(origin.children):
        part = obj.name.split(".")[0]
        group = {"Floating waist":"Base","Keystone":"Base","Recessed face":"Head",
                 "Brow slab":"Head","Summit stone":"Head","Faceted heart":"Core"}.get(part,"Chest")
        centre = sum((v.co for v in obj.data.vertices),Vector())/len(obj.data.vertices)
        side = "L" if centre.x<0 else "R"
        if part in ("Crystal eye","Chest seal") or ancient and part == "Summit stone":
            bpy.data.objects.remove(obj,do_unlink=True)
            continue
        if part == "Shoulder": group = "Arm"+side
        if part == "Floating elbow": group = "Elbow"+side
        if part in ("Stone fist","Knuckle"): group = "Fist"+side
        pieces[group].append(obj)
        obj.parent = None
        # Open the seams, shorten the juvenile brow, deepen the palm and
        # expose the three finger stones below the front face of the gauntlet.
        gain = {"Knuckle":(1.27,1.28,1.3), "Stone fist":(1.08,.84,1.08),
                "Shoulder":(1,.87,1.02), "Brow slab":(1,.78,.92),
                "Floating elbow":(.85,.91,.88), "Breastplate":(.95,.98,1),
                "Faceted heart":(1.20,1.05,1.16)}.get(part,(1,1,1))
        dz = {"Knuckle":.073,"Faceted heart":.012,"Recessed face":.008}.get(part,0)
        for v in obj.data.vertices:
            d = v.co-centre
            v.co = centre+Vector((d.x*gain[0],d.y*gain[2]-dz,d.z*gain[1]))
        for col in obj.data.color_attributes["Paint"].data:
            c = Vector(col.color[:3])
            if part in ("Recessed face","Floating elbow","Floating waist","Knuckle"):
                c = c.lerp(rgb("132337"),.57)
            elif part in ("Shoulder","Brow slab","Stone fist","Breastplate"):
                c = c.lerp(rgb("63869a" if ancient else "90856c"),.27)
            elif part == "Faceted heart":
                c = c.lerp(rgb("1ccfd3"),.33)
            elif part == "Keystone" and ancient:
                c = c.lerp(rgb("2e4354"),.54)
            col.color = (*c,1)
    bpy.data.objects.remove(origin,do_unlink=True)

    def cut(group, side, outline, back, face, palette, bevel=.013, shift=(0,0)):
        xy = [(side*x,y) for x,y in outline]
        dorsal = face<0
        if dorsal:
            face = -face
        if sum(x*v-y*u for (x,y),(u,v) in zip(xy,xy[1:]+xy[:1])) < 0:
            xy.reverse()
        n = len(xy)
        x0,y0 = [sum(axis)/n for axis in zip(*xy)]
        jewel = palette in (JADE,LIGHT)
        def ring(z,scale,drift):
            return [Vector((x0+(x-x0)*scale+side*shift[0]*drift,
                            y0+(y-y0)*scale+shift[1]*drift,z)) for x,y in xy]
        bottom = ring(back,.82,1)
        waist = ring(face-bevel,1,0)
        front = ring(face,.62 if jewel else .81,0)
        centre = Vector((x0,y0,face+bevel*.59))
        vs,fs,cs = [],[],[]
        lo,mid,hi = map(rgb,palette)
        def patch(points,color):
            k = len(vs)
            vs.extend(points)
            fs.append(tuple(range(k,len(vs))))
            cs.extend([color]*len(points))
        patch(bottom[::-1],lo)
        for i in range(n):
            k = (i+1)%n
            edge = (waist[k]-waist[i]).normalized()
            light = .5-.44*edge.x+.18*edge.y
            patch([bottom[i],bottom[k],waist[k],waist[i]],lo.lerp(mid,.12+.65*light))
            rim = lo.lerp(mid,.67).lerp(hi,sculpt.clamp(light+.03))
            patch([waist[i],waist[k],front[k],front[i]],rim)
            tone = mid.lerp(hi,.15+.78*light) if jewel else lo.lerp(mid,.70+.33*light)
            patch([front[i],front[k],centre],tone)
        if dorsal:
            vs = [Vector((v.x,v.y,-v.z)) for v in vs]
            fs = [tuple(reversed(f)) for f in fs]
        pieces[group].append(sculpt.part(None,"Carved",vs,fs,cs,"Runes" if jewel else "Horn",1,1))

    # V-shaped lapels flank a floating, light-filled stone. A second set of
    # cuts on the back keeps the silhouette readable from either side.
    def diamond(group,x,y,w,h,z,color):
        cut(group,1,[(x,y+h),(x+w,y),(x,y-h),(x-w,y)],z-.029,z,color,min(w,h)*.34)
    diamond("Core",.002,.046,.033,.072,.334,LIGHT)
    cut("Base",1,[(-.133,-.311),(0,-.378),(.139,-.308),(.078,-.397),(0,-.428),(-.081,-.396)],
        .061,.149,GOLD if ancient else MOSS)
    diamond("Base",0,-.348,.035,.046,.166,VEIN)
    for s, label in [(-1,"L"),(1,"R")]:
        arm,hand,elbow = "Arm"+label,"Fist"+label,"Elbow"+label
        def plate(node,shape,z0,z1,paint,b=.013,shift=(0,0)):
            cut(node,s,shape,z0,z1,paint,b,shift)
        # An inset dark visor and light below the brow stay on the head.
        plate("Head",[(.009,.365),(.163,.427),(.186,.366),(.093,.309),(.025,.319)],.138,.225,DEEP)
        eyes = ([(.021,.355),(.158,.400),(.132,.350),(.060,.334)] if ancient else
                [(.037,.361),(.077,.389),(.132,.380),(.141,.345),(.084,.326),(.042,.338)])
        plate("Head",eyes,.211,.247,LIGHT,.010)
        plate("Head",[(.015,.377),(.118,.442),(.229,.448),(.152,.408),(.028,.366)],.112,.229,
              GOLD if ancient else MOSS)
        plate("Head",[(.151,.327),(.202,.390),(.226,.358),(.169,.261),(.126,.283)],.033,.205,SLATE)
        # Matte bronze at the pivot keeps the fists and eyes brightest.
        plate(elbow,[(.458,.013),(.547,.049),(.624,.033),(.611,-.027),
                     (.539,-.049),(.472,-.022)],.02,.13,BRONZE if ancient else DEEP)
        plate(hand,[(.435,-.126),(.582,-.159),(.738,-.117),(.712,-.183),
                    (.568,-.202),(.449,-.172)],.078,.225,GOLD if ancient else MOSS)
        plate(hand,[(.42,-.199),(.495,-.170),(.504,-.276),(.439,-.316),(.397,-.278)],
              -.007,.192,SLATE)
        plate("Chest",[(.077,-.072),(.244,-.009),(.343,.109),(.319,-.059),(.162,-.171)],
              .045,.193,SLATE,.024)
        plate("Chest",[(.064,-.090),(.151,-.069),(.275,.015),(.229,-.047),(.124,-.113)],
              .182,.218,VEIN,.009)
        # Dorsal plates under the pauldrons, built as reversed front cuts.
        plate("Chest",[(.011,.095),(.108,.177),(.301,.165),(.210,.044),(.051,-.072)],
              .115,-.261,SLATE,.032)
        plate("Chest",[(.044,.014),(.198,.119),(.29,.159),(.205,.067),(.095,-.002)],
              .222,-.279,GOLD if ancient else MOSS,.011)
        if ancient:
            # Paired standing stones echo the two seals of the encounter.
            plate("Head",[(.046,.490),(.146,.536),(.239,.669),(.231,.513),(.175,.438)],
                  -.121,.087,SLATE,.028,(-.035,-.075))
            plate("Head",[(.118,.472),(.166,.539),(.221,.619),(.177,.498)],
                  .035,.108,GOLD,.01)
            plate(arm,[(.302,.298),(.424,.432),(.555,.463),(.671,.342),(.686,.210),
                       (.531,.114),(.351,.178)],-.138,.196,SLATE,.044,(-.075,-.050))
            plate(arm,[(.369,.199),(.54,.137),(.692,.257),(.661,.168),(.547,.087),(.43,.122)],
                  .022,.208,GOLD,.014)
            plate(arm,[(.481,.39),(.579,.446),(.688,.553),(.672,.368),(.615,.303)],
                  -.158,.068,DEEP,.024,(-.052,-.044))
            plate(arm,[(.555,.403),(.656,.509),(.622,.398)],.049,.086,JADE,.012)
            plate(arm,[(.302,.295),(.400,.415),(.503,.446),(.462,.406),(.432,.354),(.401,.372)],
                  .06,.170,MOSS,.013)
            diamond(arm,s*.522,.260,.074,.095,.230,DEEP)
            diamond(arm,s*.522,.260,.047,.067,.254,JADE)
            diamond(hand,s*.586,-.198,.081,.095,.248,DEEP)
            diamond(hand,s*.586,-.198,.049,.066,.274,JADE)
            plate("Chest",[(.069,.023),(.201,.096),(.307,.148),(.259,.077),(.117,.012)],
                  .16,.239,GOLD,.009)
        else:
            plate(arm,[(.268,.259),(.369,.381),(.489,.384),(.626,.245),(.522,.280),(.399,.303)],
                  -.125,.155,MOSS,.022)
            plate("Head",[(.041,.583),(.096,.646),(.177,.672),(.146,.606),(.077,.559)],
                  -.067,.072,MOSS,.012)
    if ancient:
        cut("Head",1,[(-.130,.507),(0,.664),(.124,.504),(0,.385)],-.147,.174,SLATE,.031)
        diamond("Head",0,.488,.075,.113,.220,GOLD)
        diamond("Head",0,.488,.043,.068,.251,JADE)
    else:
        diamond("Head",0,.456,.038,.053,.187,JADE)

    # Join the subparts by material into one mesh per independently animated
    # pivot. All face cuts are already split at the intended normal breaks.
    nodes = {}
    for name,(parent,at) in joints.items():
        bpy.ops.object.select_all(action="DESELECT")
        for p in pieces[name]:
            p.select_set(True)
        obj = pieces[name][0]
        bpy.context.view_layer.objects.active = obj
        if len(pieces[name])>1:
            bpy.ops.object.join()
        obj.data.transform(Matrix.Translation(-Vector(blender(at))))
        obj.name = obj.data.name = name
        obj.location = Vector(blender(at))
        if parent:
            obj.parent = nodes[parent]
            obj.location -= Vector(blender(joints[parent][1]))
        nodes[name] = obj
    assert len(bpy.context.scene.objects) == len(joints)
    bpy.ops.object.select_all(action="SELECT")


if __name__ == "__main__":
    target = Path(sys.argv[sys.argv.index("--")+1])
    for species in ["ancient","young"]:
        sculpt_variant(species=="ancient")
        bpy.ops.export_scene.gltf(filepath=str(target/(species+"_golem.glb")),export_format="GLB",
            export_animations=False,export_yup=True,export_vertex_color="MATERIAL")
