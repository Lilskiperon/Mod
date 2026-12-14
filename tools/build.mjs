import fs from 'node:fs';
import {build} from 'esbuild';
const read=f=>fs.readFileSync(f,'utf8');
const models={}, portraits={}, modules={};
for(const stage of [1,3,5]){
  models[stage]=fs.readFileSync('model/zharik-'+stage+'.glb').toString('base64');
  portraits[stage]=fs.readFileSync('model/zharik-'+stage+'.png').toString('base64');
}
for(const file of fs.readdirSync('core').filter(f=>f.endsWith('.lua'))){
  modules[file.slice(0,-4)]=read('core/'+file);
}
const result=await build({entryPoints:['web/main.js'],bundle:true,format:'iife',platform:'browser',write:false,
  minify:true,target:'es2020',define:{process:'undefined','process.env.FENGARICONF':'undefined'},
  plugins:[{name:'inputs',setup(api){
    api.onResolve({filter:/bundle-input\.js$/},args=>({path:args.path,namespace:'data'}));
    api.onLoad({filter:/.*/,namespace:'data'},()=>({contents:'export default '+JSON.stringify(modules)+'; export const models='+JSON.stringify(models)+'; export const portraits='+JSON.stringify(portraits)}));
    api.onResolve({filter:/^(fs|path|os|child_process|tmp|readline-sync)$/},()=>({path:'empty',namespace:'stubs'}));
    api.onLoad({filter:/.*/,namespace:'stubs'},()=>({contents:"module.exports={};"}));
  }}]});
const notice=['fengari','sprintf-js','three'].map(n=>n+'\n'+read('node_modules/'+n+'/LICENSE')).join('\n\n');
fs.writeFileSync('docs/THIRD_PARTY.txt',notice);
const js=result.outputFiles[0].text.replaceAll(/<\/script/gi,'<\\/script');
const html=read('web/index.html').replace('/*STYLE*/',()=>read('web/style.css'))
  .replace('/*APP*/',()=>js).replace('<!--LICENSES-->',()=>'<!--\n'+notice+'\n-->');
fs.writeFileSync('Zharik.html',html);
console.log('Zharik.html',Math.round(html.length/1024),'KiB');
