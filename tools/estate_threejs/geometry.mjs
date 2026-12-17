import * as T from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { writeFile } from 'node:fs/promises';

// GLTFExporter uses the browser FileReader API even for texture-free binary scenes.
globalThis.FileReader ??= class {
  async readAsArrayBuffer(blob) {
    this.result = await blob.arrayBuffer();
    this.onloadend();
  }
};

const scene = new T.Group();
scene.name = 'LakesideCastle';
const paint = new T.MeshStandardMaterial({ name: 'Painted oak and enamel', vertexColors:true, roughness:.82 });
export const stone = new T.MeshStandardMaterial({ name: 'Ivory limestone', color:0xffebcc });
export const glass = new T.MeshStandardMaterial({ name: 'Lake glass', color:0x5e9ec2, transparent:true, opacity:.54, roughness:.29 });
export const light = new T.MeshStandardMaterial({ name: 'Amber lantern', color:0xffe5a9, emissive:0xffbb51 });
const batches = new Map();
let section;
let frame = new T.Matrix4();
export function group(name) {
  section = name;
}

export function local(x,y,z,angle,build) {
  const saved = frame;
  frame = saved.clone().multiply(new T.Matrix4().makeRotationY(angle).setPosition(x,y,z));
  build();
  frame = saved;
}

// One surface per material and wing. Keep the stairwell and interiors independently cullable.
function add(geo, pigment) {
  const mat = pigment.isMaterial ? pigment : paint;
  const key = section + '_' + mat.name;
  if (!batches.has(key)) batches.set(key,{mat,p:[],n:[],c:[],idx:[]});
  const {p,n,c,idx} = batches.get(key);
  const start = p.length/3;
  geo.applyMatrix4(frame);
  const {position,normal} = geo.attributes;
  p.push(...position.array);
  n.push(...normal.array);
  if (mat === paint) {
    const tint = new T.Color(pigment);
    for (let i=0; i<position.count; i++) {
      const shade = 1 + .10 * normal.getY(i);
      for (const channel of [tint.r,tint.g,tint.b]) c.push(Math.min(255,Math.round(channel*shade*255)));
      c.push(255);
    }
  }
  if (geo.index) for (const i of geo.index.array) idx.push(start+i);
  else for (let i=0;i<position.count;i++) idx.push(start+i);
  geo.dispose();
}

export function box(x,y,z,w,h,d,color,rz=0,rx=0) {
  add(new T.BoxGeometry(w,h,d).rotateZ(rz).rotateX(rx).translate(x,y,z),color);
}

export function drum(x,y,z,r,h,color,top=r,sides=36) {
  add(new T.CylinderGeometry(top,r,h,sides).translate(x,y,z),color);
}

export function beam(a,b,width,color,depth=width) {
  const start = new T.Vector3(...a), end = new T.Vector3(...b);
  const center = start.clone().lerp(end,.5);
  const turn = new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),end.clone().sub(start).normalize());
  add(new T.BoxGeometry(width,start.distanceTo(end),depth).applyQuaternion(turn).translate(...center),color);
}

export function gem(x,y,z,w,h,d,color) {
  add(new T.OctahedronGeometry().scale(w,h,d).translate(x,y,z),color);
}

// Extrude in the local XY plane. Used for masonry voussoirs and woven pennants.
export function relief(points,z,depth,color) {
  const shape = new T.Shape(points.map(([x,y])=>new T.Vector2(x,y)));
  const geo = new T.ExtrudeGeometry(shape,{depth,bevelEnabled:false});
  add(geo.translate(0,0,z-depth/2),color);
}

export async function save(file) {
  let triangles=0;
  for (const [name,{mat,p,n,c,idx}] of batches) {
    const geo = new T.BufferGeometry();
    if (!p.every(Number.isFinite) || !n.every(Number.isFinite)) throw Error(name);
    geo.setAttribute('position',new T.Float32BufferAttribute(p,3));
    geo.setAttribute('normal',new T.Float32BufferAttribute(n,3));
    if (c.length) geo.setAttribute('color',new T.Uint8BufferAttribute(c,4,true));
    geo.setIndex(idx);
    triangles += idx.length/3;
    const mesh = new T.Mesh(geo,mat);
    mesh.name = name;
    scene.add(mesh);
  }
  const data = await new GLTFExporter().parseAsync(scene,{binary:true});
  await writeFile(file,new Uint8Array(data));
  console.log(scene.children.length,'surfaces,',triangles,'triangles,',data.byteLength,'bytes');
}
