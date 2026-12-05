"""Modular toy foliage, stepped outcrops, and field pieces in the existing placement envelopes."""
from pathlib import Path
import json
import random
import math
import sys

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from mesh import Model


def build(model, name, variant, bound):
    rng=random.Random(441+variant)
    x,y,z,w,h,d=bound
    def brick(pos, size, color, tilt=0, yaw=0, bevel=.026):
        # Center the stem on the collision anchor and sink the lowest step into the ground.
        px,py,pz=pos
        model.box((px*w,y+py*h,pz*d),(size[0]*w,size[1]*h,size[2]*d),color,min(w,h,d)*bevel,(0,yaw,tilt))
    if name in ("MountainPine","yunling_cliff_pine","yunling_snow_pine"):
        snow=name.endswith("snow_pine")
        brick((0,.30,0),(.122,.64,.127),"87563d")
        for i in range(4):
            width=.84-i*.154
            cx=.042*math.sin(i+variant)
            brick((cx,.39+.15*i,0),(width,.186,width*.86),["317c66","409578","50ab81","79c695"][i],(i-1)*.035,.12*i+variant*.22)
            brick((cx-.012,.465+.15*i,-.006),(width*.88,.052,width*.76),"d8f1e8" if snow else ["5eb78c","67bd90","79c898","91d7a6"][i],(i-1)*.035,.12*i+variant*.22)
        brick((0,.94,0),(.15,.12,.15),"e2f6ee" if snow else "77bf89",yaw=.28)
    elif name in ("Broadleaf","meadow_elm","LakesideWillow"):
        willow=name=="LakesideWillow"
        brick((0,.27,0),(.107,.57,.12),"885b42")
        for i in range(6):
            a=i*2.4+variant
            px,pz=math.cos(a),math.sin(a)
            xx,zz=px*.225,pz*.215
            brick((xx*.53,.48+i*.018,zz*.57),(.087,.34,.093),"9d7254",-px*.45)
            cy=.63+.06*(i%3)
            green=["67ae72","63b984","80c885","57a578","83bd6f","70b37c"][i]
            brick((xx,cy,zz),(.43,.23,.37),green,.055*px,.13*a)
            brick((xx-.018,cy+.125,zz),(.32,.070,.28),"9ed686",yaw=.13*a)
            if willow:
                for j in range(3):
                    brick((xx+px*(.08+.035*j),cy-.18-.035*j,zz+pz*.13),(.034,.35-.035*j,.041),"82bd7a",px*.12)
        brick((0,.89,0),(.51,.18,.44),"83c678",yaw=.18)
    elif name in ("StoneCluster","summit_schist","yunling_crags","yunling_snow_cairn"):
        cairn=name.endswith("cairn")
        if cairn:
            for i in range(4):
                width=.86-.16*i
                brick((.027*(i%2),.112+.24*i,0),(width,.235,width*.83),["617780","839b9c","a2b3ae","c6d9cc"][i],.04*(i%2),.20*i,.045)
        else:
            for i in range(5):
                cx,cz=[(0,0),(-.27,.10),(.28,-.11),(.12,.25),(-.12,-.26)][i]
                height=[.97,.63,.55,.36,.42][i]*rng.uniform(.91,1.02)
                width=[.51,.35,.36,.28,.32][i]
                brick((cx,height*.5,cz),(width,height,width*1.10),["758b91","8ea3a1","6d8290","a2ada1","82939c"][i],.055*(i%3-1),rng.uniform(-.35,.35),.062)
    elif name=="SupplyCrate":
        brick((0,.49,0),(.93,.90,.90),"d5a06b")
        for s in [-1,1]:
            for k in [-1,1]:brick((s*.43,.5,k*.42),(.10,.98,.11),"936146")
            for yy in [.10,.88]:brick((0,yy,s*.446),(.95,.11,.064),"a87350")
        brick((0,.56,-.466),(.28,.21,.039),"f6e5ad")
    else:
        bloom=name in ("Wildflowers","path_daisies","yunling_hydrangea")
        for i in range(7 if bloom else 9):
            a=i*2.40+variant*.4; r=.35*math.sqrt(i/8)
            cx,cz=math.cos(a)*r,math.sin(a)*r
            sy=rng.uniform(.42,.87)
            brick((cx,sy*.41,cz),(.030,sy*.82,.036),"519169",.15*math.cos(a))
            if bloom:
                hue="bcb0ec" if name=="yunling_hydrangea" else ["fff2c4","ffbc91","f9d3dd"][variant%3]
                for k in range(4):
                    theta=k*math.pi/2
                    brick((cx+.052*math.cos(theta),sy*.91,cz+.051*math.sin(theta)),(.079,.068,.081),hue,yaw=a)
                brick((cx,sy*.95,cz),(.065,.063,.064),"f9bf55")
            else:
                for k in range(3 if name=="yunling_bracken" else 1):
                    brick((cx+.023*k,sy*(.42+.14*k),cz),(.071 if k<1 else .095,.31/(1+k*.23),.058),"66a866" if i%2 else "99c97c",(.31+.17*k)*math.cos(a),a)
    return model


if __name__=="__main__":
    stage=Path(sys.argv[sys.argv.index("--")+1])
    for key,bounds in json.loads((HERE/"scenery_sizes.json").read_text()).items():
        group,name=key.split("/")
        instance=Model()
        if group=="landscape":
            kind,v=name.rsplit("_",1)
            build(instance,kind,int(v),bounds)
            target=stage/("field--"+name+".glb")
        else:
            build(instance,name,0,bounds)
            target=HERE.parents[2]/"games/cultivation/assets/models"/(name+".glb")
        instance.write(target)
    print("TOY_SCENERY_READY")
