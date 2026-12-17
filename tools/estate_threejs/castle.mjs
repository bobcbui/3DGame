import { readFile } from 'node:fs/promises';
import { group,local,box,beam,drum,gem,relief,save,stone,glass,light } from './geometry.mjs';

const assets = new URL('../../content/models/',import.meta.url);
const plan = JSON.parse(await readFile(new URL('../tables/source/villa_layout.json',assets),'utf8'));
const {
  upper_y:level, ceiling_y:roof, balcony_front:edge, arcade_piers:piers,
  arcade_pier_width:pier, keep_back:back, front_tower_radius:radius
} = plan;
const half = plan.width/2, front = plan.depth/2, lip = plan.balcony_width/2;
const rear = plan.keep_width/2, gate = plan.door_width/2, passage = plan.keep_passage/2;
const {PI,cos,sin} = Math, sides = [-1,1];
const ivory=0xffefd1, sand=0xdabe96, cap=0xf6dfb8, shadow=0xb79370;
const oak=0x994e2e, dark=0x552e28, walnut=0x713825, honey=0xc18448;
const gold=0xffd469, teal=0x007594, blue=0x174e65, slate=0x38536d, iron=0x293348;
let seed = 137;
const random = () => (seed = seed*16807 % 2147483647)/2147483647;

function arch(x,y,z,rx,ry,width,depth,count=13) {
  for (let i=0;i<count;i++) {
    const key = i===(count-1)/2;
    const point = (a,w)=>[x+(rx+w)*cos(a),y+(ry+w)*sin(a)];
    const a=PI*i/count, b=PI*(i+1)/count;
    const w=key?width*1.4:width;
    relief([point(a,0),point(a,w),point(b,w),point(b,0)],z,depth+(key?.08:0),key?ivory:i%3?cap:sand);
  }
}

function spandrels(x,y,z,rx,ry,top,depth,color) {
  for (const s of sides) {
    const points=[[x,top],[x+s*rx,top],[x+s*rx,y]];
    for(let i=1;i<=9;i++) points.push([x+s*rx*cos(i*PI/18),y+ry*sin(i*PI/18)]);
    relief(points,z,depth,color);
  }
}

function lantern(x,y,z) {
  box(x,y,z,.32,.51,.32,light);
  for (const s of sides) {
    box(x,y+s*.28,z,.44,.07,.44,iron);
    for (const k of sides) box(x+s*.16,y,z+k*.16,.035,.54,.035,walnut);
  }
  drum(x,y+.42,z,.34,.24,iron,.06,6);
  gem(x,y+.6,z,.07,.14,.07,gold);
  gem(x,y-.39,z,.08,.14,.08,gold);
}

function banner(x,y,z,w,h) {
  local(x,y,z,0,()=>{
    const cloth = (r,t,b,tip,d,color)=>relief([[-r,t],[r,t],[r,b],[0,tip],[-r,b]],d,.045,color);
    cloth(w*.5,0,-h*.86,-h,0,gold);
    for(const side of sides) cloth(w*.46,0,-h*.85,-h*.973,side*.033,teal);
    box(0,.04,0,w*1.3,.09,.12,walnut);
    for (const s of sides) gem(s*w*.67,.04,0,.11,.13,.12,gold);
    // The island crest is a compass rose with two curling sprigs.
    const at=(u,v)=>[u*w,-v*h,.076];
    const stroke=(x1,y1,x2,y2)=>beam(at(x1,y1),at(x2,y2),w*.037,gold,.032);
    stroke(0,.18,0,.8);
    for (const s of sides) {
      stroke(0,.25,s*.22,.43);
      stroke(s*.22,.43,0,.61);
      stroke(0,.43,s*.33,.43);
      stroke(0,.72,s*.13,.65);
      gem(...at(s*.31,.43),.065*w,.053*h,.04,gold);
      gem(...at(s*.14,.28),.042*w,.032*h,.04,gold);
    }
    for (const v of [.15,.43,.81]) gem(...at(0,v),w*.084,h*.067,.052,gold);
  });
}

function flag(x,y,z,scale) {
  drum(x,y+1.43*scale,z,.052,2.86*scale,walnut,.042,10);
  gem(x,y+2.96*scale,z,.13,.21,.13,gold);
  const point=(i,v)=>{
    const t=i/16;
    return [x+scale*4.9*t,y+scale*(2.74-.29*t+.19*sin(7.2*t)-v*(1.08-.55*t)),z+scale*.39*sin(9*t)];
  };
  for(let i=0;i<16;i++) {
    const a=point(i,.5),b=point(i+1,.5);
    const yaw=Math.atan2(a[2]-b[2],b[0]-a[0]);
    local(a[0],0,a[2],yaw,()=>{
      const span=Math.hypot(b[0]-a[0],b[2]-a[2]);
      const panel=(u,v,c)=>relief([[0,point(i,u)[1]],[span,point(i+1,u)[1]],[span,point(i+1,v)[1]],[0,point(i,v)[1]]],0,.027,c);
      panel(0,.93,i<2?0x047c92:0x0397ae);
      panel(.93,1,gold);
    });
  }
}

function tower(x,z,r,h,spire=false) {
  group(spire?'Sunspire':x<0?'WestTower':'EastTower');
  local(x,0,z,0,()=>{
    const base=spire?roof:-.48;
    drum(0,(base+h)/2,0,r,h-base,stone,r,48);
    if (!spire) {
      drum(0,.36,0,r+.22,.84,sand,r+.12);
      drum(0,.88,0,r+.18,.17,cap);
    }
    for (const y of [h-2.02,h-1.67,h-.37,h-.06]) {
      const margin=y<h-1?.12:.48;
      drum(0,y,0,r+margin,.17,cap,r+margin+.07,48);
    }
    drum(0,h-1,0,r+.02,1.18,stone,r+.39,48);
    for (let i=0;i<16;i++) local(0,0,0,i*PI/8,()=>{
      box(0,h-.91,r+.26,.36,1.12,.38,sand,0,.30);
      box(0,h-.48,r+.43,.54,.18,.36,ivory);
      if (!spire) {
        box(0,h+.49,r+.03,.95,1.04,.74,stone);
        box(0,h+1.01,r+.03,1.06,.15,.87,cap);
      }
    });
    for(let i=0;i<8;i++) local(0,0,0,i*PI/4,()=>{
      const y=h-4.26;
      box(0,y+.63,r,.84,1.44,.13,dark);
      box(0,y+.62,r+.075,.64,1.24,.045,0x275578);
      arch(0,y+1.33,r+.06,.31,.33,.15,.28,7);
      for (const s of sides) box(s*.39,y+.61,r+.06,.15,1.42,.26,cap);
      box(0,y-.06,r+.09,1.16,.16,.42,ivory);
      box(0,y+.65,r+.13,.058,1.38,.08,honey);
      if (!spire && i%2===0 && i!==(x>0?6:2)) banner(0,y-.33,r+.17,2.23,6.35);
    });
    if (spire) {
      const clay=[0xd44b2b,0xe05c34,0xee6a37,0xd6522d];
      for (let i=0;i<9;i++) {
        const a=r+.72-(r+.63)*i/9;
        drum(0,h+.36+i*.675,0,a,.72,clay[i%4],a-.59,32);
        drum(0,h+.058+i*.675,0,a+.01,.088,0xae3b29,a,32);
        const tiles=8+4*(8-i);
        for (let k=0;k<tiles;k++) local(0,0,0,(k+i*.5)*2*PI/tiles,()=>{
          beam([0,h+.08+i*.675,a],[0,h+.71+i*.675,a-.55],.052,0xcc4929);
        });
      }
      drum(0,h+6.12,0,.32,.42,gold,.08,12);
      flag(0,h+6.24,0,1.05);
    } else {
      flag(0,h+.3,0,.93);
      for (let j=0;j<7;j++) {
        const direction=(x>0? .82 : -.87)+j*.068;
        const start=h-2-random()*1.3;
        for(let i=0;i<10+j*2;i++) {
          const a=direction+.046*sin(i*.52+j);
          const size=.10+random()*.17;
          gem((r+.07)*sin(a),start-i*.21,(r+.07)*cos(a),size,size*1.4,size,
            [0x457338,0x649436,0x96b73c][i%3]);
        }
      }
    }
  });
}

for (const s of sides) tower(s*plan.front_tower_x,plan.front_tower_z,radius,14.48);
tower(.4,-11,4.58,14.4,true);

// A recessed glazed wall sits behind the open arcade. Hinged leaves are separate from the static model.
function bay(x,y,z,w,height,rounded) {
  const r=Math.min(1.14,w*.27), sill=.79, head=height-.68, mid=(sill+head)*.5;
  for (const s of sides) {
    box(x+s*(w/2+r)*.5,y+height/2,z,w/2-r,height,.30,stone);
    box(x+s*(r+.065),y+mid,z+.06,.15,head-sill+.13,.37,rounded?cap:oak);
  }
  box(x,y+sill/2,z,r*2,sill,.3,stone);
  box(x,y+(head+height)/2,z,r*2,height-head,.30,stone);
  box(x,y+mid,z,r*2,head-sill,.045,glass);
  for (let i=-2;i<=2;i++) box(x+i*r/2,y+mid,z,.064,head-sill,.15,walnut);
  for (let i=0;i<=3;i++) box(x,y+sill+(head-sill)*i/3,z,2*r,.07,.16,oak);
  box(x,y+sill,z+.08,r*2+.55,.15,.58,cap);
  if (rounded) {
    const arcY=y+head-.68;
    arch(x,arcY,z+.2,r,.72,.17,.24);
    spandrels(x,arcY,z+.1,r,.72,y+head+.05,.15,sand);
  } else {
    box(x,y+head,z+.05,r*2+.38,.18,.45,oak);
    box(x,y+head+.14,z+.12,r*2+.49,.11,.42,honey);
  }
}

function rail(x1,z1,x2,z2,y,outside) {
  const n=Math.ceil(Math.hypot(x2-x1,z2-z1)/.31);
  const h=outside?1.1:.96;
  for (const v of [.18,h]) beam([x1,y+v,z1],[x2,y+v,z2],v===h?.135:.08,walnut);
  for(let i=0;i<=n;i++) {
    const x=x1+(x2-x1)*i/n,z=z1+(z2-z1)*i/n;
    const major=i%5===0||i===n;
    const w=major?.126:.048;
    box(x,y+h/2,z,w,h,w,major?oak:iron);
    if (major) box(x,y+h+.06,z,.177,.07,.177,gold);
    else if (outside) gem(x,y+.66,z,.073,.135,.073,honey);
  }
}

function flowerBox(x,z) {
  const y=level+.78;
  box(x,y,z,2.68,.43,.51,walnut);
  for(const d of [-.17,.17]) box(x,y+d,z,2.8,.07,.58,honey);
  for(let i=0;i<26;i++) {
    const px=x+random()*2.61-1.30, pz=z+random()*.39-.14;
    const py=y+.23+random()*.31;
    gem(px,py-.14,pz,.24,.26,.24,i%3?0x55903c:0x90b933);
    const tint=[0xff4c64,0xffbd38,0xfff8de,0xff8999][i%4];
    for (let petal=0;petal<5;petal++) {
      const a=petal*2*PI/5;
      gem(px+.077*sin(a),py+.087+.078*cos(a),pz,.064,.066,.069,tint);
    }
    gem(px,py+.087,pz,.065,.065,.101,gold);
    if(i%3===0) gem(px,py-.38,z+.27,.16,.32,.14,0x487e32);
  }
}

group('LakeGallery');
const span = edge-front;
box(0,-.15,front+span/2,2*lip,.30,span,stone);
box(0,level-.13,front+span/2,2*lip+.38,.26,span,stone);
for (let i=1;i<5;i++) box(0,level+.002,front+span*i/5,2*lip,.005,.022,shadow);
for (let i=-12;i<=12;i++) box(i*1.18,level+.003,front+span/2,.017,.007,span,sand);
for (const y of [level-.32,level-.03]) box(0,y,edge,2*lip+.94,.18,.88,cap);
for(const s of sides) {
  for (const p of piers) {
    const x=s*p;
    box(x,level/2,edge,pier,level,pier,stone);
    for (const y of [.22,2.28]) {
      box(x,y,edge,pier+.17,.39,pier+.17,sand);
      box(x,y+.2,edge,pier+.24,.095,pier+.24,ivory);
    }
    box(x,(level+roof)/2,edge,.24,roof-level,.24,walnut);
    box(x,level+.24,edge,.34,.47,.34,honey);
    box(x,roof-.35,edge,.44,.21,.44,honey);
    for (const dir of sides) beam([x,roof-1.1,edge],[x+dir*.84,roof-.22,edge],.14,oak);
    if (p===piers[1]) banner(x,roof-.28,edge+.32,1.34,3.58);
    if (p===piers[0]) lantern(x,2.06,edge+.56);
  }
  for(let i=1;i<piers.length;i++) {
    const center=s*(piers[i-1]+piers[i])*.5;
    const r=(piers[i]-piers[i-1]-pier)/2;
    spandrels(center,2.27,edge,r,1.27,level-.23,.55,stone);
    arch(center,2.27,edge,r,1.27,.29,.69);
    flowerBox(center,edge+.3);
  }
  rail(s*lip,front,s*lip,edge,level,true);
  flowerBox(s*2.36,edge+.3);
}
arch(0,2.27,edge,piers[0]-pier*.5,1.4,.32,.74,17);
spandrels(0,2.27,edge,piers[0]-pier*.5,1.4,level-.23,.55,stone);
rail(-lip,edge,lip,edge,level,true);

// Tiled blue eave and low parapet behind it.
const eaveWidth=plan.width+.78;
box(0,roof-.15,edge,eaveWidth,.29,.38,dark);
box(0,roof+.23,front+span/2,eaveWidth,.24,span+1.26,slate,0,.127);
for(let i=0;i<8;i++) box(0,roof+.55-i*.082,front-.36+i*.661,eaveWidth,.085,.14,0x587794);
for(let i=-27;i<=27;i++) box(i*.58,roof+.38,front+span/2,.051,.065,span+1.27,0x496483,0,.127);
box(0,roof-.13,edge+.62,eaveWidth,.19,.18,honey);
for(let i=-7;i<=7;i++) box(i*2.06,roof-.13,front+span/2,.16,.22,span+.65,oak,0,.127);
for(const s of sides) {
  const width=(half-gate)/3;
  for(let i=0;i<3;i++) {
    const x=s*(gate+(i+.5)*width);
    bay(x,0,front,width,level,true);
    bay(x,level,front,width,roof-level,false);
  }
  box(s*half,roof/2,0,.30,roof,front*2,stone);
  for (const y of [0,level]) {
    box(s*(gate+.12),y+1.8,front+.11,.23,3.6,.38,cap);
    box(s*2.03,y+2.43,front+.35,.08,.61,.44,dark);
    lantern(s*2.03,y+2.21,front+.57);
  }
}
for(const y of [0,level]) {
  box(0,y+3.8,front,gate*2,.42,.31,stone);
  spandrels(0,y+2.39,front+.19,gate,1.19,y+3.67,.08,stone);
  arch(0,y+2.39,front+.23,gate,1.19,.23,.23);
}

function parapet(width) {
  box(0,roof+.52,0,width,1.04,.58,stone);
  box(0,roof+1.02,0,width+.05,.16,.72,cap);
  const n=Math.round(width/1.78);
  for (let i=0;i<n;i++) {
    const x=width*((i+.5)/n-.5);
    box(x,roof+1.36,0,.84,.61,.54,stone);
    box(x,roof+1.68,0,.91,.11,.65,ivory);
  }
}
local(0,0,front-.55,0,()=>parapet(plan.width));

// Stair treads and floor edges use exactly the opening that Villa.add_collisions leaves.
group('OakStair');
const {stair_x:cx,stair_width:sw,stair_front:foot,stair_back:landing,treads} = plan;
const l=cx-sw/2, r=cx+sw/2;
function floor(x1,x2,z1,z2,y) {
  const x=(x1+x2)/2,z=(z1+z2)/2;
  box(x,y-.175,z,x2-x1,.17,z2-z1,ivory);
  box(x,y-.045,z,x2-x1,.09,z2-z1,0xb97948);
  for(let i=z1+.46;i<z2;i+=.46) box(x,y+.001,i,x2-x1,.003,.014,0x865339);
}
floor(-half,half,-front,front,0);
floor(-half,l,-front,front,level);
floor(r,half,-front,front,level);
floor(l,r,-front,landing,level);
floor(l,r,foot,front,level);
const step=(foot-landing)/treads;
for(let i=1;i<=treads;i++) {
  const y=level*i/treads,z=foot-(i-.5)*step;
  box(cx,(y-.05)/2,z,sw-.08,y-.05,step,oak);
  box(cx,y-.034,z+.015,sw,.068,step+.04,0xe0aa68);
  box(cx,y-.025,z+.015,1.45,.052,step+.05,teal);
  box(cx,y-level/treads/2,z+step/2+.006,1.45,level/treads,.018,blue);
  for (const s of sides) box(cx+s*.65,y+.006,z,.034,.015,step,gold);
}
for(const x of [l,r]) {
  for(const h of [.12,.95]) beam([x,h,foot],[x,h+level,landing],.139,walnut);
  box(x,.15,(foot+landing)/2,.115,.24,foot-landing,walnut);
  for(let i=1;i<8;i++) {
    const height=level*i/8-.18;
    box(x,height/2,foot-(foot-landing)*i/8,.105,height,.112,honey);
  }
  for(let i=0;i<=treads;i++) {
    const y=level*i/treads,z=foot-step*i,w=i%4?.056:.128;
    box(x,y+.49,z,w,.94,w,i%4?iron:oak);
    gem(x,y+.57,z,.09,.117,.09,gold);
    if(i===0||i===treads) {
      box(x,y+.56,z,.19,1.13,.19,walnut);
      gem(x,y+1.21,z,.157,.20,.157,gold);
    }
  }
  rail(x,landing,x,foot,level,false);
}
rail(l,foot,r,foot,level,false);

function rug(x,z,w,d,y) {
  box(x,y+.017,z,w,.03,d,blue);
  for(const s of sides) {
    for(const k of [.09,.2]) {
      box(x+s*(w/2-k),y+.034,z,.034,.009,d-2*k,gold);
      box(x,y+.034,z+s*(d/2-k),w-2*k,.009,.034,gold);
    }
    for(const j of sides) gem(x+s*(w/2-.41),y+.035,z+j*(d/2-.42),.14,.012,.21,gold);
  }
  for(const angle of [0,PI/4]) local(x,y+.038,z,angle,()=>{
    gem(0,0,0,.64,.012,.64,honey);
    gem(0,.009,0,.48,.012,.48,teal);
  });
}

group('GreatHall');
box(0,roof+.1,0,plan.width,.2,front*2,ivory);
for(const s of sides) {
  for(const [a,b] of [[-front,-2.12],[.12,front]]) {
    box(s*7.75,level/2,(a+b)/2,.26,level,b-a,ivory);
    box(s*7.75,.14,(a+b)/2,.34,.28,b-a,walnut);
    box(s*7.75,.69,(a+b)/2,.29,.85,b-a,oak);
    box(s*7.75,1.13,(a+b)/2,.36,.09,b-a,honey);
    for(const z of [a,b]) box(s*7.75,level/2,z,.38,level,.13,oak);
  }
  box(s*7.75,3.45,-1,.31,1.21,2.24,walnut);
  for(const y of [0,level]) {
    const w=half-passage;
    box(s*(passage+w*.5),y+2,-front,w,4,.30,ivory);
    box(s*(passage+w*.5),y+.14,-front,w,.28,.42,walnut);
    for(const x of [passage+.19,7.75,half-.14]) box(s*x,y+2,-front,.36,4,.52,oak);
  }
}
for(const y of [0,level]) {
  rug(0,0,3.42,10.6,y);
  arch(0,y+2.18,-front,passage,1.31,.24,.47,17);
  for (const x of [-13,-8,-3,3,8,13]) {
    if(y===0 && x>=l && x<=r) continue;
    box(x,y+3.78,0,.23,.22,front*2,walnut);
  }
  for(const s of sides) lantern(s*3.24,y+2.28,-front+.46);
}

group('Library');
const depth=-front-back, center=(back-front)*.5;
for(const y of [0,level]) {
  floor(-rear,rear,back,-front,y);
  rug(0,center,4.4,depth-.6,y);
  const mouth=y===0?plan.district.library_door_width/2:0;
  for (const s of sides) {
    box(s*(rear+mouth)/2,y+2,back,rear-mouth,4,.46,stone);
    box(s*(rear+half)/2,y+2,-front,rear-half,4,.42,stone);
    for (const z of [-9.8,-18.9]) {
      const x=s*8.1;
      box(x,y+2,z,.69,4,.69,stone);
      for (const h of [.24,3.59]) box(x,y+h,z,.94,.42,.94,sand);
      lantern(x-s*.54,y+2.45,z);
    }
    for(const z of [-12.1,-16.2]) {
      const x=s*11.1;
      box(x,y+.87,z,2.65,.15,.86,oak);
      for(const a of sides) for(const b of sides) box(x+a*1.12,y+.4,z+b*.32,.14,.8,.14,walnut);
      box(x,y+.99,z,.52,.08,.38,blue);
      lantern(x+s*.83,y+1.4,z);
    }
    for (const offset of [5,11.5,15.5]) {
      const x=s*offset,z=back+.72;
      box(x,y+1.25,z-.27,2.57,2.52,.25,dark);
      for(const a of sides) box(x+a*1.22,y+1.27,z,.14,2.54,.86,oak);
      for(let i=0;i<5;i++) {
        box(x,y+.14+i*.58,z,2.57,.10,.86,walnut);
        if(i===4) break;
        for(let b=0;b<10;b++) {
          const h=.31+.16*random();
          box(x+(b-4.5)*.225,y+.19+i*.58+h/2,z+.11,.21,h,.42,[0x9e4435,teal,honey,0x44456a][(b+i)%4]);
        }
      }
    }
  }
}
box(0,roof-.13,center,plan.keep_width,.26,depth,ivory);
local(0,0,back,PI,()=>parapet(plan.keep_width));
for (const s of sides) {
  local(s*rear,0,center,s*PI/2,()=>{
    parapet(depth);
    for(let i=0;i<4;i++) {
      const x=depth*((i+.5)/4-.5);
      for(const y of [0,level]) bay(x,y,0,depth/4,4.04,true);
    }
    for(let i=-2;i<=2;i++) box(i*depth/4,roof/2,.15,.52,roof,.48,stone);
  });
}
for(const x of [-14,-8.1,0,8.1,14]) for(const y of [level,roof])
  box(x,y-.38,center,.28,.24,depth,oak);

await save(new URL('lakeside_castle.glb',assets));
