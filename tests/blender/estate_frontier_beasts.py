"""Eight original frontier species. Blender 4.5 -b --python tests/blender/estate_frontier_beasts.py"""
import sys
from pathlib import Path
from math import sin, cos, pi
sys.path.insert(0, str(Path(__file__).resolve().parent))
from estate_fauna import (export_beast, oval, joint, sweep, foot, eye, quill, vane,
                          gem, bird, mammal, rgb, SIDES, SNOW, GOLD, INK)


def maple_panda():
    russet, coal = "d95828", "462c43"
    oval((0,.52,0),(.266,.262,.545),russet,coal,n=22)
    for s in SIDES:
        for fore in [True, False]:
            foot(s,fore,.158,.48,.295 if fore else -.31,.126,coal,INK)
    joint("Head",(0,.62,.32))
    oval((0,.693,.465),(.273,.236,.224),russet,"ffbd72",n=22)
    for s in SIDES:
        for dz,w,c in [(0,.096,SNOW),(.027,.061,coal)]:
            sweep([(s*.155,.79,.422+dz,w*.74),(s*.209,.90,.397+dz,w),
                   (s*.252,1.015,.36+dz,.008)],c,axis=0,cuts=5)
        oval((s*.162,.65,.604),(.097,.084,.05),SNOW)
        oval((s*.125,.736,.645),(.076,.076,.029),coal)
        eye(s,.121,.74,.67,.046,"ef9344")
        oval((s*.126,.813,.622),(.054,.025,.025),SNOW)
        for i in range(3):
            quill((s*.17,.68-.04*i,.56),(s*(.32-.022*i),.64-.058*i,.48),.051,SNOW,"ffc883")
    oval((0,.651,.663),(.11,.079,.071),SNOW)
    oval((0,.684,.732),(.045,.027,.022),INK,finish="Eye")
    joint("Tail",(0,.54,-.37))
    def rings(c,u,v,p):
        return c.lerp(rgb("762b32"),.84) if sin(u*10*pi)>.05 else c
    sweep([(0,.54,-.36,.077),(.07,.52,-.68,.139),(.28,.65,-.92,.176),
           (.5,.89,-.94,.146),(.54,1.04,-.86,.012)],russet,"ffca65",
          sides=18,cuts=10,pattern=rings,nap=.04)


def orchid_mantis():
    jade, rose = "469678","fc7593"
    sweep([(0,.64,-.65,.01),(0,.49,-.32,.17),(0,.47,.04,.112),
           (0,.72,.17,.068),(0,.91,.24,.095)],jade,SNOW,sides=16)
    for s in SIDES:
        for front in [True,False]:
            z=.03 if front else -.31
            joint(("Fore" if front else "Hind")+("L" if s<0 else "R"),(s*.09,.47,z))
            sweep([(s*.09,.47,z,.041),(s*.32,.58,z,.061),
                   (s*.43,.08,z-.14,.02),(s*.48,.012,z-.08,.01)],jade,"214550")
        joint("ArmL" if s<0 else "ArmR",(s*.065,.72,.16))
        sweep([(s*.056,.72,.16,.033),(s*.273,.54,.32,.064),
               (s*.365,.86,.48,.071),(s*.326,1.09,.63,.024)],rose,SNOW)
        quill((s*.32,1.09,.63),(s*.19,.71,.66),.047,SNOW,GOLD)
        joint("WingL" if s<0 else "WingR",(s*.09,.62,.09))
        for j in range(4):
            vane((s*.086,.62,.07),(s*(.26+.16*j),.75+.05*j,-.73+.21*j),
                 .136,rose,SNOW,(0,.2,0))
    joint("Head",(0,.88,.22))
    oval((0,.963,.26),(.175,.12,.137),SNOW,rose,n=16)
    for s in SIDES:
        eye(s,.134,.992,.333,.064,"48dfa5")
        quill((s*.06,1.03,.23),(s*.21,1.36,.15),.019,rose,GOLD,(s*.02,.05,0))
    gem((0,1.01,.39),.04,"86ffcd")


def coral_newt():
    blue, pink = "53b8cc","ff7395"
    oval((0,.32,0),(.236,.186,.53),blue,SNOW,n=18)
    for s in SIDES:
        for fore in [True,False]:
            foot(s,fore,.195,.31,.24 if fore else -.253,.084,blue,"5a7098")
        for j in range(5):
            oval((s*.175,.44,-.19+j*.088),(.027,.025,.029),SNOW)
    joint("Head",(0,.38,.32))
    oval((0,.405,.473),(.301,.184,.237),blue,SNOW,n=22)
    for s in SIDES:
        eye(s,.172,.465,.641,.052,"ffb74c")
        for j in range(3):
            x,y=.39+j*.066,.803-j*.182
            vane((s*.181,.373,.4),(s*x,y,.25),.083,"b54984",pink,(0,.054,0))
            for i in range(4):
                f=.4+i*.16
                a=(s*(.181+(x-.181)*f),.373+(y-.373)*f,.4-.15*f)
                quill(a,(a[0]+s*.056,a[1]+.057,a[2]-.045),.024,pink,SNOW)
    joint("Tail",(0,.32,-.3))
    sweep([(0,.32,-.31,.146,.103),(-.11,.346,-.588,.1,.205),
           (-.29,.52,-.9,.05,.16),(-.19,.565,-1.17,.003,.01)],blue,pink,sides=16)


def river_kingfisher():
    bird(29,"158d9d","ffa649","223960")
    joint("Head")
    sweep([(0,1.021,.587,.074,.061),(0,1.024,.76,.051,.032),
           (0,1.005,1.06,.003,.002)],"336289",INK,surface="Horn")
    for i in range(-2,3):
        vane((i*.04,1.14,.5),(i*.073,1.236-.022*abs(i),.038),
             .056,"4ceacf","25439c",(0,.062,0))


def dusk_sail():
    red, ash = "cd5034","493147"
    oval((0,.426,0),(.263,.25,.597),ash,"f4aa5c",n=20)
    for s in SIDES:
        for fore in [True,False]:
            foot(s,fore,.234,.38,.31 if fore else -.33,.118,red,ash)
        for i in range(6):
            z=-.39+.148*i
            oval((s*(.241-.065*abs(z)*3),.508,z),(.049,.072,.095),red,GOLD)
    for i in range(10):
        z=-.6+i*.119
        h=.51+.677*sin(pi*(i+1)/12)
        sweep([(0,.477,z,.056,.082),(0,h*.79,z-.102,.044,.112),
               (0,h,z-.247,.002,.01)],red,GOLD,surface="Horn")
    joint("Head",(0,.455,.33))
    oval((0,.51,.57),(.215,.173,.32),red,"f0a04c",n=18)
    for s in SIDES:
        eye(s,.175,.56,.703,.049,"ffcf50")
        quill((s*.126,.615,.649),(s*.235,.781,.26),.064,ash,GOLD)
    joint("Tail",(0,.41,-.31))
    sweep([(0,.425,-.339,.192),(.071,.288,-.764,.15),(.358,.146,-1.04,.084),
           (.71,.25,-1.24,.012)],ash,red,sides=16)


def solar_scarab():
    cobalt, sun = "313265","efa439"
    oval((0,.36,0),(.321,.248,.542),cobalt,INK,n=20)
    for s in SIDES:
        for i in range(3):
            z=(i-1)*.295
            joint(("Fore" if i%2 else "Hind")+("L" if s<0 else "R"),(s*.194,.344,z))
            sweep([(s*.185,.32,z,.063),(s*.438,.36,z*1.22,.069),
                   (s*.493,.057,z*1.47,.028),(s*.571,.018,z*1.61,.009)],cobalt,sun)
        joint("WingL" if s<0 else "WingR",(s*.031,.48,.143))
        oval((s*.167,.488,-.106),(.167,.209,.465),sun,"ad4424",finish="Horn",n=18)
        for j in range(3):
            quill((s*.044,.684,-.054-j*.112),(s*.298,.53,.071-j*.127),
                  .041,cobalt,"35d4dd",(s*.017,.045,0))
    joint("Head",(0,.399,.32))
    oval((0,.435,.441),(.221,.149,.18),cobalt,INK)
    for s in SIDES:
        eye(s,.149,.466,.563,.041,"48edff")
        quill((s*.085,.576,.497),(s*.122,.996,.667),.064,sun,"fff0a5",(s*.157,0,.064))
    oval((0,.851,.656),(.124,.124,.124),"ff9534",finish="Runes",n=16)
    gem((0,.56,.601),.063,"4aeaff")


def frost_ibex():
    mammal(28,"b5dafa","f1f9fc","384974")
    joint("Head")
    for s in SIDES:
        sweep([(s*.123,1.244,.511,.087),(s*.19,1.51,.401,.082),
               (s*.241,1.723,.02,.053),(s*.311,1.65,-.317,.006)],
              "254579","6ef6ff",surface="Horn",sides=12,cuts=6,band=.14)
        for j in range(3):
            vane((s*.092,1.027,.599),(s*(.12+j*.047),.632,.626-j*.14),
                 .091,"f0ffff","639bd4",(s*.088,0,.056))


def star_peafowl():
    bird(29,"354392","96efee","493b89")
    joint("Head")
    for j in range(-2,3):
        tip=(j*.081,1.493-.027*abs(j),.267)
        quill((0,1.165,.43),tip,.016,GOLD,"95ecf1")
        oval(tip,(.043,.067,.041),"89ffed",finish="Runes")
    joint("Tail")
    for j in range(-7,8):
        a=j*.161
        end=(1.12*sin(a),.88+1.14*cos(a),-.883)
        vane((0,.831,-.218),end,.128,"5443a0","46d8e0",(0,.131,-.15))
        x,y,z=end
        for dz,w,c in [(0,.097,GOLD),(.015,.079,"242770"),(.029,.047,"64fff4")]:
            oval((x*.877,.88+(y-.88)*.877,z+.043+dz),(w,w,.024),c,finish="Horn")


if __name__=="__main__":
    for k,recipe in enumerate((maple_panda, orchid_mantis, coral_newt, river_kingfisher,
                               dusk_sail, solar_scarab, frost_ibex, star_peafowl),51):
        export_beast(k,recipe.__name__,recipe)
