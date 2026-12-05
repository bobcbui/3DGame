"""The six arcade games each use a toy prop at a frequent gameplay landmark."""
from pathlib import Path
import math
import sys

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from mesh import Model
from scenery import build


def bake(game,name):
    m=Model()
    def b(x,y,z,w,h,d,c,r=.035,tilt=0):
        m.box((x,y,z),(w,h,d),c,r,(0,0,tilt))
    if game=="defense":
        build(m,"Broadleaf",2,[-3.4,-.4,-3.4,7.7,7.0,7])
        # Autumn orange, terracotta, and honey replace the field greens.
        for key,batch in m.surfaces.items():
            for i,(p,n,c,j) in enumerate(batch):
                if c[1]>c[0]:
                    m.surfaces[key][i]=(p,n,(min(255,c[1]+70),max(35,c[1]//2),28,255),j)
    elif game=="runner":
        b(0,.23,0,2.12,.35,.69,"e89e58",.065)
        for side in [-1,1]:
            b(side*.89,.12,0,.39,.23,.77,"384f5f")
            b(side*.91,.44,0,.27,.23,.72,"ffd77f")
        for i in [-1,0,1]:
            b(i*.46,.27,.351,.22,.11,.022,"fff2c0",.012,-.42)
    elif game=="harbor":
        b(0,.17,0,.48,.34,.48,"526876",.05)
        b(0,1.85,0,.14,3.1,.15,"538d93",.024)
        b(.24,3.40,0,.61,.16,.19,"41828c")
        b(.45,3.22,0,.40,.30,.36,"ffe4a1",.055)
        b(.45,3.43,0,.48,.14,.42,"dd9466")
    elif game=="racing":
        for s in [-1,1]:
            b(s*7.0,2.64,0,.64,5.3,1.0,"3a8e91",.095)
            b(s*7.0,.22,0,1.25,.44,1.64,"465c74")
            b(s*7.0,4.68,0,.83,.23,1.17,"ffd080")
        b(0,5.50,0,15.32,.98,1.34,"456378",.11)
        for i in range(22):
            b((i-10.5)*.67,5.53,.675,.66,.63,.06,"fff1ce" if i%2 else "37485c",.015)
        b(0,6.04,0,15.1,.16,1.33,"f7b66b",.047)
    else:
        cases=[(0,0,0,2.82,1.46,2.19)] if game=="shooter" else [(-.91,0,0,1.05,.82,.69),(.09,0,.03,.86,.64,.66),(.85,0,-.02,.72,.51,.59),(.18,.64,0,.55,.28,.48)]
        for x,y,z,w,h,d in cases:
            b(x,y+h*.5,z,w,h,d,"ce925c",.042)
            for s in [-1,1]:
                for side in [-1,1]:
                    b(x+s*w*.44,y+h*.50,z+side*d*.47,w*.10,h*.97,d*.07,"8c674e")
                b(x,y+h*.15,z+s*d*.49,w*.96,h*.16,d*.076,"a1744e")
                b(x,y+h*.84,z+s*d*.49,w*.96,h*.15,d*.076,"a1744e")
            b(x-.16*w,y+h*.54,z+d*.505,.33*w,.25*h,.025,"ffe8b5",.012)
            for k in [-.06,.04]:b(x+w*(k-.15),y+h*.54,z+d*.505+.015,.025*w,.14*h,.009,"697f7d",.002)
    m.write(HERE.parents[2]/"games"/game/"assets/models"/(name+".glb"))


if __name__=="__main__":
    for game,name in [("defense","maple"),("runner","sunstone_hurdle"),("shooter","timber_freight_case"),
                      ("courier","market_crates"),("racing","aurora_start_gantry"),("harbor","promenade_lamp")]:
        bake(game,name)
    print("TOY_GAME_PROPS_READY")
