import fengari from 'fengari';
import modules from './bundle-input.js';
const {lua:L,lauxlib:A,lualib:lib,to_luastring:bytes,to_jsstring:decode}=fengari;
const vm=A.luaL_newstate();
lib.luaL_openlibs(vm);
function check(status) {
  if(status!==L.LUA_OK){
    const err=decode(L.lua_tostring(vm,-1));
    L.lua_pop(vm,1);
    throw Error(err);
  }
}
for(const [name,source] of Object.entries(modules)){
  check(A.luaL_dostring(vm,bytes('package.preload["core.'+name+'"]=function()\n'+source+'\nend')));
}
check(A.luaL_dostring(vm,bytes('request=require("core.menu").request')));
function put(value){
  if(value==null) L.lua_pushnil(vm);
  else if(typeof value==='number'){
    if(Number.isInteger(value)&&Math.abs(value)<=2147483647)L.lua_pushinteger(vm,value);
    else L.lua_pushnumber(vm,value);
  }
  else if(typeof value==='boolean') L.lua_pushboolean(vm,value);
  else if(typeof value==='string') L.lua_pushstring(vm,bytes(value));
  else{
    L.lua_newtable(vm);
    for(const [k,v] of Object.entries(value)){
      put(v);
      if(Array.isArray(value)) L.lua_rawseti(vm,-2,Number(k)+1);
      else L.lua_setfield(vm,-2,bytes(k));
    }
  }
}
function read(i){
  switch(L.lua_type(vm,i)){
    case L.LUA_TBOOLEAN: return L.lua_toboolean(vm,i);
    case L.LUA_TSTRING: return decode(L.lua_tostring(vm,i));
    case L.LUA_TNUMBER: return L.lua_tonumber(vm,i);
    case L.LUA_TTABLE: {
      const index=L.lua_absindex(vm,i), obj=L.lua_rawlen(vm,index)>0?[]:Object.create(null);
      L.lua_pushnil(vm);
      while(L.lua_next(vm,index)){
        const key=read(-2);
        obj[Array.isArray(obj)?key-1:key]=read(-1);
        L.lua_pop(vm,1);
      }
      return obj;
    }
  }
}
export function call(payload){
  const depth=L.lua_gettop(vm);
  try{
    L.lua_getglobal(vm,bytes('request'));
    put(payload);
    check(L.lua_pcall(vm,1,1,0));
    return read(-1);
  }finally{L.lua_settop(vm,depth);}
}
