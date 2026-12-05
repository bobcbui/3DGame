"""Build the tabletop sets photographed for the lobby and loading screens."""
import math
import sys
from pathlib import Path

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from mesh import Model


def playset(kind):
    m=Model()
    def box(x,y,z,w,h,d,color,r=.07,a=0,tilt=0):
        m.box((x,y,z),(w,h,d),color,r,(0,a,tilt))
    def stud(x,y,z,c,s=.12):
        box(x,y,z,s,s*.40,s,c,.025,a=.04)
    def tree(x,y,z,s=1,pink=False):
        box(x,y+s*.90,z,.27*s,1.8*s,.30*s,"8f604c")
        for dx,dy,dz,k,c in [(-.38,1.42,-.05,.83,"e8889d"),(.37,1.65,.12,.94,"ffb5bd"),(-.13,2.07,.10,.85,"ffd6ca")]:
            col=c if pink else {"e8889d":"43a585","ffb5bd":"68bd8b","ffd6ca":"a5d37f"}[c]
            box(x+dx*s,y+dy*s,z+dz*s,k*s,.74*s,k*s,col,.095*s,.08+dx*.2)
    def house(x,y,z,s,wall,roof):
        box(x,y+.61*s,z,1.84*s,1.20*s,1.44*s,wall,.05*s)
        for side in [-1,1]:
            box(x+side*.56*s,y+.67*s,z+.734*s,.36*s,.42*s,.08*s,"65b7c6",.025)
            box(x+side*.56*s,y+.42*s,z+.79*s,.46*s,.08*s,.13*s,"fff2ba",.015)
        box(x,y+.40*s,z+.73*s,.39*s,.8*s,.07*s,"8f6854",.025)
        for k in range(3):
            box(x,y+(1.26+.16*k)*s,z,(2.18-.27*k)*s,.18*s,(1.78-.29*k)*s,roof,.035*s)
        box(x,y+1.77*s,z,1.54*s,.12*s,.37*s,"ffe4ac",.025)
    def arch(x,y,z,w,h,c):
        for s in [-1,1]:
            box(x+s*w*.46,y+h*.47,z,.26,h*.95,.32,c)
            box(x+s*w*.46,y+.16,z,.46,.30,.53,"e8d4a1")
        box(x,y+h,z,w+.42,.26,.51,c)
    def car(x,y,z,s,body):
        box(x,y+.32*s,z,1.26*s,.40*s,2.02*s,body,.12*s)
        box(x,y+.65*s,z-.04*s,.96*s,.39*s,.99*s,"a8dcdf",.11*s)
        box(x,y+.88*s,z-.08*s,.96*s,.13*s,.77*s,body,.045*s)
        for side in [-1,1]:
            for front in [-1,1]:
                box(x+side*.62*s,y+.22*s,z+front*.60*s,.16*s,.44*s,.45*s,"38475a",.12*s)
                box(x+side*.706*s,y+.22*s,z+front*.60*s,.025*s,.17*s,.18*s,"e0e5d9",.03)
            box(x+side*.39*s,y+.37*s,z+1.0*s,.24*s,.11*s,.065*s,"ffedab",.02)
    if kind=="room":
        box(0,-.29,0,26,.5,22,"e8b390")
        for i in range(-6,7):
            for j in range(-4,6):
                box(i*1.61,-.005,j*1.61,1.59,.075,1.59,["f7caa7","f8d5ac","f2c19c"][(i+2*j)%3],.015)
        for x in [-10,-6,2,6,10]:
            box(x,3,-5.35,3.88,6.0,.35,"a5d8d5")
        box(-2,1.00,-5.35,4.14,2,.37,"a5d8d5")
        box(-2,5.77,-5.35,4.15,.52,.37,"a5d8d5")
        for side in [-1,1]:box(-2+side*2.04,3.77,-5.11,.20,3.79,.50,"fff0c8")
        for yy in [2.03,5.55]:box(-2,yy,-5.06,4.38,.22,.61,"fff0c8")
        box(-2,3.76,-7.7,7,4.5,.2,"8fcbe5")
        for a in [-2.9,-.65]:tree(a,1.48,-6.3,.87,a< -2)
        for x,y in [(-6.2,2.4),(2.8,3.1),(4.0,1.6)]:
            box(x,y,-4.6,2.2,.18,.82,"ee9569")
            for j,col in enumerate(["f09c95","ffda82","78bcb8"]):
                box(x-.65+j*.39,y+.38,-4.58,.32,.58+.13*(j%2),.43,col,.035)
        box(-3.75,.10,1.45,3.4,.18,2.70,"ba7c75",.10)
        box(-3.75,.21,1.45,3.35,.10,2.65,"ffe1c0",.08)
        for x in [-8,6.0]:
            box(x,.42,-2.25,1, .84,1,"ef9f79");tree(x,.82,-2.25,1.55,False)
        return m
    ground={"cultivation":"8ecb87","shooter":"81b7c6","harbor":"7fcbb7","runner":"f5bc89","racing":"8ad5b4","defense":"9cbb9a","courier":"e6b77e"}[kind]
    box(0,-.46,0,8.8,.62,5.7,"b59374",.20)
    box(0,-.10,0,8.9,.27,5.78,ground,.14)
    if kind=="cultivation":
        for x,z,s in [(-2.65,-.8,1.35),(.2,-1.6,1.1),(2.8,-1.6,1.4)]:
            for i in range(3):
                box(x,.3*s+i*.47*s,z,(2.28-i*.47)*s,.6*s,(1.65-i*.28)*s,["78999a","8bac9d","abd898"][i],.13)
        house(.9,1.42,-1.29,1.08,"f0d0a0","4c8994")
        for x in [-1.48,-1.16,-.84]:
            box(x,.45,-.22,.33,.83,.22,"9edce3",.04)
            box(x,.87,-.48,.34,.09,.61,"b6edf1",.02)
        tree(-2.55,.1,1,1.04,True);tree(2.95,.15,-.14,.84)
        arch(.48,0,1.35,2.12,1.65,"dc9366")
        for i in range(5):box(i*.34-.5,.055,2.15-i*.38,.66,.085,.4,"e8d9a5",.04)
    elif kind=="shooter":
        for i,(x,z,col) in enumerate([(-2.55,1.50,"d58e72"),(-1.75,.08,"5b9ba8"),(-1.75,-.96,"e0b773"),(.85,-1.05,"68aca7"),(1.1,.15,"dd9d6f")]):
            yy=.40+(.78 if i==2 else 0)
            box(x,yy,z,2.22,.78,.94,col)
            for j in range(7):box(x-.93+j*.3,yy,z+.48,.055,.68,.045,"f4d2a3",.01)
        for x in [2.0,3.40]:box(x,1.63,-1.25,.25,3.2,.34,"e3aa58")
        box(1.50,3.26,-1.25,4.35,.28,.5,"efba65");box(-.39,2.85,-1.25,.045,.75,.045,"506773")
        box(-.39,2.40,-1.25,.24,.16,.20,"db9770")
        for k in range(5):box(-3+k*1.34,.075,2.18,.76,.08,.17,"f5dfad")
    elif kind in ("harbor","racing"):
        box(.45,.065,.65,7.9,.12,2.65,"626f81")
        for i in range(7):box(-3.45+i*1.12,.136,.60,.54,.02,.09,"f5d882",.005)
        if kind=="harbor":
            for i in range(3):house(-2.85+i*2.15,.08,-1.48,.82,["f1bb8f","f3d8a6","a7d2c3"][i],"dc9174")
            car(.45,.15,1.2,.93,"f6ae62");tree(3.24,.08,-1,.70)
        else:
            arch(-1.55,.12,-.02,3.64,2.49,"58848e")
            for i in range(9):box(-3.25+i*.42,2.69,.26,.42,.26,.08,["fbefcf","455467"][i%2],.015)
            car(.15,.16,1.53,.91,"f98b6b");car(2.34,.16,.39,.71,"6db9d0")
            tree(2.98,.09,-1.42,.88)
    elif kind=="runner":
        for i in range(5):
            x=-3.12+i*1.5;y=.19+i*.12
            box(x,y,0,1.38,.33,2.19,"d79570")
            box(x,y+.19,0,1.40,.14,2.22,"f8d08c")
            for j in range(2):stud(x-.34+j*.7,y+.31,.78,"ffe0a7",.26)
            box(x,y+.88,-.24,.32,.36,.12,"ffcd58",.08)
        arch(2.94,.65,-.90,1.62,2.29,"a279ac");tree(-2.6,.09,-1.4,.78)
    elif kind=="defense":
        for x,z in [(-2.55,-.68),(2.44,-.68),(.2,-1.58)]:
            box(x,.92,z,1.16,1.83,1.17,"9cb3b5")
            box(x,1.90,z,1.4,.22,1.4,"e4cd9b")
            for dx in [-.45,.45]:
                for dz in [-.43,.43]:box(x+dx,2.15,z+dz,.32,.40,.32,"91adb4")
        arch(0,.1,1.18,2.5,1.72,"798da3")
        for i in range(3):box(.12,.90+i*.49,1.05,.65-.15*i,.46,.65-.15*i,"72d8ce",.13,.35*i)
        tree(-3.02,.09,1.28,.78,True)
    else:
        for i in range(3):
            x=-2.67+i*2.3; house(x,.08,-1.35,.8,["f0cd8e","d7e0bc","f2baa4"][i],"c47763")
            for j in range(5):box(x-.7+j*.34,.97,.02,.34,.13,.88,["f2e7bd","75b9a0"][j%2],.025)
        for i in range(4):
            box(-2.5+i*1.55,.15+i*.13,1.3,1.01,.27,1.05,"ce956d")
            box(-2.5+i*1.55,.46+i*.13,1.3,.25,.23,.23,"efb04d",.06)
    for i in range(14):
        x=-3.94+(i%7)*1.27;z=(-2.52 if i<7 else 2.52)
        for k in range(2):stud(x+k*.22,.064,z,ground,.13)
    return m


if __name__=="__main__":
    stage=Path(sys.argv[sys.argv.index("--")+1])
    for title in ["room","cultivation","shooter","harbor","racing","runner","defense","courier"]:
        playset(title).write(stage/("cover--"+title+".glb"))
    print("TOY_PLAYSETS_READY")
