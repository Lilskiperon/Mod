import fs from 'node:fs';
import assert from 'node:assert/strict';
import fengari from 'fengari';
import validator from 'gltf-validator';

const {lua,lauxlib,lualib,to_luastring,to_jsstring}=fengari;
const state=lauxlib.luaL_newstate();
lualib.luaL_openlibs(state);
if (lauxlib.luaL_dostring(state,to_luastring('dofile("tests/suite.lua") dofile("tests/expedition.lua")'))) {
  throw Error(to_jsstring(lua.lua_tostring(state,-1)));
}
for(const stage of [1,3,5]){
  const buffer=fs.readFileSync('model/zharik-'+stage+'.glb');
  const doc=JSON.parse(buffer.toString('utf8',20,20+buffer.readUInt32LE(12)));
  const report=await validator.validateBytes(new Uint8Array(buffer));
  assert.equal(report.issues.numErrors+report.issues.numWarnings,0,JSON.stringify(report.issues));
  assert.deepEqual(doc.animations.map(a=>a.name).sort(),['Cast','Fall','Guard','Hurt','Idle','Run','Shoot','Strike']);
  assert.equal(doc.skins[0].joints.length,10);
  console.log('GLB',stage,'✓',report.info.totalTriangleCount,'triangles, 10 joints, 8 clips');
}
