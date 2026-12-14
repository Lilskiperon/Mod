import * as T from 'three';
import {GLTFLoader} from 'three/examples/jsm/loaders/GLTFLoader.js';
import {models,portraits} from './bundle-input.js';

const el=document.querySelector('#stage'), poster=document.querySelector('#poster');
const scene=new T.Scene(),camera=new T.PerspectiveCamera(26,1,.05,60);
let mixer,mesh,current,stage,renderer,clips;
let angle=.27, pitch=.15,zoom=1;
function light(color,intensity,x,y,z){
  const l=new T.DirectionalLight(color,intensity);
  l.position.set(x,y,z);
  scene.add(l);
}
function fit(){
  camera.aspect=el.clientWidth/Math.max(1,el.clientHeight);
  camera.updateProjectionMatrix();
  renderer.setSize(el.clientWidth,el.clientHeight,false);
}
// A small local particle system follows the clip, including when the view is rotated.
const sparks=new T.BufferGeometry();
const coords=new Float32Array(36*3);
sparks.setAttribute('position',new T.BufferAttribute(coords,3));
const twinkle=new T.ShaderMaterial({
  uniforms:{tint:{value:new T.Color(0xffcc66)},size:{value:6}},
  vertexShader:`uniform float size;
    void main(){gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0);gl_PointSize=size;}`,
  fragmentShader:`uniform vec3 tint;
    void main(){
      vec2 p=abs(gl_PointCoord-vec2(.5))*2.;
      float star=pow(max(0.,1.-p.x),12.)+pow(max(0.,1.-p.y),12.);
      gl_FragColor=vec4(tint,clamp((star+.28)*(1.-length(p)),0.,1.));
    }`,
  transparent:true,blending:T.AdditiveBlending,depthWrite:false
});
const swarm=new T.Points(sparks,twinkle);
swarm.frustumCulled=false;
scene.add(swarm);
function effects(action){
  const name=action.getClip().name;
  const phase=action.time/action.getClip().duration;
  const active=name==='Cast'||name==='Guard';
  const power=Math.sin(phase*Math.PI);
  swarm.visible=active&&power>.025;
  if(!swarm.visible)return;
  twinkle.uniforms.tint.value.set(name==='Cast'?0x71ffea:0xffbb39);
  twinkle.uniforms.size.value=(5+power*13)*renderer.getPixelRatio();
  for(let i=0;i<36;i++){
    const f=(i*.618+phase*1.35)%1;
    const ang=i*2.39+phase*4;
    const radius=(.6+f*.62)*power;
    coords[i*3]=Math.sin(ang)*radius;
    coords[i*3+1]=name==='Cast'?.43+2.55*f:.12+1.5*f;
    coords[i*3+2]=Math.cos(ang)*radius+.1;
  }
  sparks.attributes.position.needsUpdate=true;
}

function animate(){
  const clock=new T.Timer();
  let previous=-Infinity;
  const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
  renderer.setAnimationLoop(time=>{
    if(time-previous<(reduced&&current?.getClip().name==='Idle'?200:32))return;
    previous=time;
    clock.update(time);
    if(!mesh||document.hidden)return;
    mixer.update(Math.min(.05,clock.getDelta()));
    const radius=7.4/zoom/Math.min(1,camera.aspect*1.23);
    camera.position.set(radius*Math.sin(angle)*Math.cos(pitch),1.4+radius*Math.sin(pitch),
      radius*Math.cos(angle)*Math.cos(pitch));
    camera.lookAt(0,1.4,0);
    effects(current);
    renderer.render(scene,camera);
  });
}
function init(){
  renderer=new T.WebGLRenderer({alpha:true,antialias:true});
  renderer.setPixelRatio(Math.min(2,window.devicePixelRatio));
  renderer.toneMapping=T.ACESFilmicToneMapping;
  renderer.toneMappingExposure=1.09;
  el.append(renderer.domElement);
  scene.add(new T.HemisphereLight(0xfff3d9,0xc799ab,1.32));
  light(0xffdeaa,2.4,-3,4,3);
  light(0xbde9ff,1.8,4,1,3);
  light(0x87ffef,4,2,3,-4);
  light(0xff9a5d,2.7,-3,1,-2);
  new ResizeObserver(fit).observe(el);
  let drag;
  el.onpointerdown=e=>{
    drag=[e.clientX,e.clientY,angle,pitch];
    el.setPointerCapture(e.pointerId);
  };
  el.onpointermove=e=>{
    if(!drag)return;
    angle=drag[2]-(e.clientX-drag[0])*.012;
    pitch=Math.max(-.55,Math.min(.94,drag[3]+(e.clientY-drag[1])*.009));
  };
  el.onlostpointercapture=()=>drag=null;
  el.onwheel=e=>{
    e.preventDefault();
    zoom=Math.max(.68,Math.min(1.8,zoom-e.deltaY*.001));
  };
  el.ondblclick=()=>{angle=.27;pitch=.15;zoom=1;};
  fit();
  animate();
}
export function play(name){
  if(!mixer)return;
  const next=mixer.clipAction(clips.find(c=>c.name===name));
  const repeat=['Idle','Run'].includes(name);
  next.setLoop(repeat?T.LoopRepeat:T.LoopOnce,repeat?Infinity:1);
  next.clampWhenFinished=!repeat;
  if(current&&current!==next)current.fadeOut(.16);
  current=next.reset().fadeIn(.16).play();
}
export async function show(form){
  if(stage===form)return;
  stage=form;
  poster.src='data:image/png;base64,'+portraits[form];
  poster.hidden=false;
  try{
    if(!renderer)init();
    const data=Uint8Array.from(atob(models[form]),x=>x.charCodeAt(0));
    const gltf=await new GLTFLoader().parseAsync(data.buffer,'');
    if(stage!==form)return;
    if(mesh){
      scene.remove(mesh);
      mesh.traverse(obj=>{obj.geometry?.dispose();obj.material?.dispose();});
    }
    mesh=gltf.scene;
    scene.add(mesh);
    clips=gltf.animations;
    mixer=new T.AnimationMixer(mesh);
    current=null;
    mixer.addEventListener('finished',({action})=>{
      if(current===action&&action.getClip().name!=='Fall'){
        document.querySelector('#clip').value='Idle';play('Idle');
      }
    });
    play(document.querySelector('#clip').value);
    poster.hidden=true;
    el.dataset.model=String(form);
  }catch(e){
    console.warn(e);
    document.querySelector('#clip').hidden=true;
    document.querySelector('#tip').textContent='Портрет · 3D требует WebGL 2';
  }
}
