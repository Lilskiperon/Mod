// Render the round-tripped meshes and skeletons, with no resources from the game.
import * as T from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
const renderer=new T.WebGLRenderer({antialias:true, preserveDrawingBuffer:true});
renderer.setSize(840,342);
document.body.style.margin='0';
document.body.appendChild(renderer.domElement);
const scene=new T.Scene(), camera=new T.OrthographicCamera(-4.9,4.9,1.995,-1.995,.1,80);
camera.position.set(0,3.8,14);
camera.lookAt(0,1.46,0);
const canvas=document.createElement('canvas'), ctx=canvas.getContext('2d');
canvas.width=840; canvas.height=342;
const g=ctx.createLinearGradient(0,0,0,342);
for(const [at,col] of [[0,'#081225'],[.46,'#18495b'],[.7,'#22616b'],[1,'#0b182a']]) g.addColorStop(at,col);
ctx.fillStyle=g;ctx.fillRect(0,0,840,342);
let seed=534;
function rand(){seed=seed*16807%2147483647;return seed/2147483647}
for(let i=0;i<170;i++){
  ctx.fillStyle='rgba(255,244,198,'+(.15+rand()*.45)+')';
  ctx.beginPath();ctx.arc(rand()*840,rand()*218,rand()*1.08+.25,0,Math.PI*2);ctx.fill();
}
for(let layer=0;layer<3;layer++){
  ctx.fillStyle=['#164254','#102e41','#0b2132'][layer];
  for(let i=0;i<62;i++){
    const x=rand()*920-40,y=110+rand()*83+layer*38;
    ctx.beginPath();ctx.moveTo(x,y);
    for(let j=1;j<5;j++){
      ctx.lineTo(x-j*8,y+j*29);ctx.lineTo(x-j*4,y+j*26);
    }
    ctx.lineTo(x-25,295);ctx.lineTo(x+25,295);
    for(let j=4;j>0;j--){
      ctx.lineTo(x+j*4,y+j*26);ctx.lineTo(x+j*8,y+j*29);
    }
    ctx.closePath();ctx.fill();
  }
}
const texture=new T.CanvasTexture(canvas);texture.colorSpace=T.SRGBColorSpace;scene.background=texture;
scene.add(new T.HemisphereLight(0xffeed9,0x8293b7,1.9));
for (const [xyz,color,power] of [[[2,6,6],0xffdeb7,2.25],[[-4,3,-4],0x64ffed,3.5],[[3,3,-3],0xffa43f,2.3]]){
  const light=new T.DirectionalLight(color,power); light.position.set(...xyz); scene.add(light);
}
function mesh(geometry,color,group,y,shine=false) {
  const item=new T.Mesh(geometry,shine?new T.MeshBasicMaterial({color}):new T.MeshStandardMaterial({color,roughness:.7,metalness:.18}));
  item.position.y=y;group.add(item);return item;
}
const groups=[], paths=[['idle','run','guard'],['idle','strike','shoot'],['idle','cast','hurt']];
const loader=new GLTFLoader();
const sparks=[];
window.make=async (forms)=>{
 for (let k=0;k<3;k++){
  const group=new T.Group();scene.add(group);group.position.x=(k-1)*3.1;
  const glow=[0xffb83f,0xfe9579,0x64ffdd][k];
  for (const [r,y,h,c] of [[1.32,-.22,.19,0x133247],[1.33,-.105,.05,0xc58237],[1.3,-.05,.08,0x205364],[1.24,0,.03,0x14293a]]){
    mesh(new T.CylinderGeometry(r,r,h,40),c,group,y)
  }
  for(const r of [1.01,1.19])mesh(new T.TorusGeometry(r,.009,5,72),glow,group,.025,true).rotation.x=Math.PI/2;
  for(let n=0;n<16;n++){
    const angle=n*Math.PI/8;
    const gem=mesh(new T.OctahedronGeometry(n%4===0?.077:.042),glow,group,.031,true);
    gem.position.x=Math.cos(angle)*1.1;gem.position.z=Math.sin(angle)*1.1;
  }
  for(let i=0;i<16;i++){
    const mote=mesh(new T.OctahedronGeometry(.025),glow,group,0,true);
    sparks.push([mote,rand(),rand()*Math.PI*2]);
  }
  const clips=[];
  for(const name of paths[k]){
    const result=await loader.parseAsync(Uint8Array.from(atob(forms[k][name]),c=>c.charCodeAt(0)).buffer,'');
    const model=result.scene;
    model.rotation.y=[.42,-.22,-.43][k];
    model.position.y=.045;
    group.add(model);
    const mixer=new T.AnimationMixer(model), action=mixer.clipAction(result.animations[0]);
    action.play();
    clips.push({model,mixer,duration:action.getClip().duration});
  }
  groups.push(clips)
 }
};
window.frame=(f)=>{
 for (const clips of groups){
  let at=f<20?0:f<52?1:2;
  clips.forEach((clip,i)=>{
    clip.model.visible=i===at;
    if(i===at)clip.mixer.setTime((i===0?f/20:i===1?(f-20)/32:(f-52)/32)*clip.duration);
  });
 }
 for (const [mote,phase,dir] of sparks){
  const h=(phase+f/84)%1, a=dir+2*Math.PI*f/84;
  mote.position.set(1.13*Math.cos(a),.12+2.9*h,1.13*Math.sin(a));
  mote.scale.setScalar(Math.sin(h*Math.PI));
 }
 renderer.render(scene,camera);
 return renderer.domElement.toDataURL('image/png').split(',')[1];
};
