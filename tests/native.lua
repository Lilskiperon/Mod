-- Lua 5.0.3. Only original mod scripts are executed. Engine calls are test doubles.
local n=0
local function equal(a,b)
  n=n+1
  assert(a==b,"check "..n..": "..tostring(a).." vs "..tostring(b))
end
local v,items,army={}, {leadership=200,money=1200}, ""
Logic={}
function Logic.hero_lu_var(key,val)
  if val~=nil then v[key]=val end
  return v[key]
end
function Logic.hero_lu_item(key,mode,val)
  assert(mode=="count")
  if val~=nil then items[key]=val end
  return items[key]
end
function Logic.hero_lu_army(a) if a then army=a end return army end
function Logic.army_get(a,i)
  local pos=1
  for j=1,i do
    local x,y,name,c=string.find(a,"([^|]*)|([^|]*)",pos)
    if not x then return "","" end
    if i==j then return name,c end
    pos=y+2
  end
end
function Logic.hero_add_item(k,c) items[k]=(items[k] or 0)+c end
local actors,hits,par,boss,point
local function battle()
  actors={
    {name=tk_form(),health=438,hp=438,size=1,side=1,lead=1},
    {name="enemy",health=60,hp=60,size=10,side=3,lead=40},
    {name="enemy",health=60,hp=60,size=15,side=3,lead=40},
    {name="enemy",health=60,hp=60,size=90,side=3,lead=40,temporary=true}}
  actors[0]=actors[1]
  hits={}
  point=2
  boss=nil
end
local location="arena"
Game={}
function Game.LocName() return location end
Attack={}
function Attack.val_restore(i,key) return actors[i][key] end
function Attack.val_store(i,key,value) actors[i][key]=value end
function Attack.act_count() return 5 end
function Attack.act_temporary(i) return actors[i].temporary end
function Attack.act_chesspiece(i) return true end
function Attack.act_human(i) return actors[i].side==1 end
function Attack.act_enemy(i) return actors[i].side==3 end
function Attack.act_pawn(i) return false end
function Attack.act_feature(i,key) return false end
function Attack.act_belligerent(i) return actors[i].side end
function Attack.act_name(i) return actors[i].name end
function Attack.act_size(i) return actors[i].size end
function Attack.act_initsize(i) return 10 end
function Attack.act_hp(i,h) if h then actors[i].hp=h end return actors[i].hp end
function Attack.act_cure(i,h,t) actors[i].hp=actors[i].hp+h end
function Attack.act_set_par(i,key,val) actors[i][key]=val end
function Attack.act_get_par(i,key) return actors[i][key] end
function Attack.get_caa(i) return i end
function Attack.atom_getpar(name,key) assert(key=="leadership") return 40 end
function Attack.act_attach_modificator(i,key,name,delta) actors[i][name]=delta end
function Attack.act_attach_modificator_res(i,key,name,delta) actors[i][name]=delta end
function Attack.act_apply_spell_begin(i,name) assert(name=="tk_growth") end
function Attack.act_apply_dmgmin_spell(kind,add) actors[0].lo=34+add end
function Attack.act_apply_dmgmax_spell(kind,add) actors[0].hi=50+add end
function Attack.act_apply_spell_end() end
function Attack.act_aseq(i,key) actors[i].seq=key end
function Attack.aseq_time(i,k) return 0.4 end
function Attack.act_applicable(i) return true end
function Attack.act_takesdmg(i) return true end
function Attack.cell_dist(i,j) if i==0 and j==4 then return 7 end return math.abs(i-j) end
function Attack.atk_set_damage(kind,lo,hi) par={kind=kind,lo=lo,hi=hi} end
function Attack.atk_name() return "moveattack" end
function Attack.get_target() return point end
function Attack.atom_spawn() end
function Attack.log() end
function Attack.get_boss() return boss end
function common_cell_apply_damage(i,t) hits[i]=par end

local function budget()
  local total=tk_read("free")
  for key,p in pairs(tk_stock) do
    if not p.gold then
      for j=1,tk_read(key) do total=total+p.cost[j] end
    end
  end
  equal(total,tk_read("total"))
end
tk_start()
equal(army,"tykvik1|1")
equal(items.zharik_seed,1)
equal(tk_read("free"),60)
equal(tk_alone(),true)
equal(tk_stage(),1)
for _,pair in ipairs({{349,3},{350,7},{699,7},{700,10},{1199,10},{1200,14},{1799,14},{1800,18}}) do
  equal(tk_value(pair[1],200,false,false),pair[2])
end
equal(tk_value(400,200,true,true),25)
equal(tk_value(400,200,false,true),10)
tk_buy("k2")
equal(tk_read("k2"),0)
tk_buy("k1")
tk_buy("hp")
tk_buy("hp")
equal(tk_read("free"),0)
equal(tk_read("hp"),1)
tk_buy("amber")
tk_buy("amber")
equal(tk_gold(),950)
equal(tk_read("amber"),1)
budget()
tk_reset()
equal(tk_read("amber"),1)
equal(tk_read("free"),60)
tk_buy("k1")
tk_reset()
equal(tk_read("free"),20)
battle()
location="train3"
tk_open_battle()
tk_reward(false,200)
equal(tk_read("total"),60)
equal(tk_read("ready"),0)
location="arena"
tk_open_battle()
equal(tk_read("pending"),10)
equal(actors[0].lo,43)
equal(actors[0].hi,62)
equal(actors[0].health,547)
tk_open_battle()
equal(actors[0].health,547)
tk_reward(true,500)
equal(tk_read("total"),60)
battle()
tk_open_battle()
tk_reward(false,0)
equal(tk_read("total"),60)
for i=1,10 do
  battle()
  tk_open_battle()
  tk_reward(false,400)
  tk_reward(false,400)
  equal(tk_read("total"),60+10*i)
end
equal(tk_stage(),2)
equal(tk_read("reset"),0)
tk_buy("autumn")
equal(tk_read("autumn"),0)
tk_buy("k2")
battle()
tk_open_battle()
equal(actors[0].tk_vine,1)
equal(tk_storm(),true)
equal(hits[2].lo,37)
equal(hits[3].kind,"magic")
equal(hits[4],nil)
equal(tk_shot(),true)
equal(hits[2].kind,"glacial")
equal(hits[2].lo,47)
actors[0].hp=80
tk_turn()
equal(actors[0].hp,124)
tk_turn()
equal(actors[0].hp,124)
tk_dew()
equal(actors[0].hp,190)
equal(actors[0].tk_bark,6)
tk_buy("harvest")
tk_finish(4)
equal(actors[0].hp,190)
tk_finish(2)
tk_finish(2)
equal(actors[0].hp,212)
equal(tk_slave(100,0,3,0,0,nil,false),85)
tk_write("autumn",1)
equal(tk_slave(600,0,2,0,1,nil,false),130)
equal(tk_flag(0,"saved"),0)
equal(tk_slave(600,0,2,0,0,nil,false),130)
equal(tk_flag(0,"saved"),1)
equal(tk_slave(600,0,2,0,0,nil,false),510)
budget()
for i=1,45 do
  battle()
  boss=2
  tk_open_battle()
  tk_reward(false,1000)
  budget()
  if i==8 then
    equal(tk_stage(),3)
    tk_grow()
    equal(army,"tykvik3|1")
  end
end
equal(tk_read("total"),1200)
tk_grow()
equal(army,"tykvik5|1")
tk_reset()
equal(tk_read("free"),1200)
for i=1,6 do tk_buy("s"..i) end
equal(tk_read("s6"),1)
for i=1,6 do tk_buy("d"..i) end
equal(tk_read("d6"),0)
budget()
battle()
tk_open_battle()
tk_shot()
equal(hits[3].kind,"magic")
equal(hits[2].kind,"glacial")
equal(actors[2].tk_aim,-5)
equal(actors[2].tk_ice,-1)
army="tykvik5|1|bear|1"
battle()
tk_open_battle()
equal(tk_read("ready"),0)
equal(tk_flag(0,"live"),0)
equal(tk_storm(),false)
tk_grow()
equal(army,"tykvik5|1|bear|1")
army="tykvik5|2"
equal(tk_alone(),false)
army="tykvik5|1|||||||||||bear|2"
equal(tk_alone(),false)
army="tykvik5|1"
for _,branch in ipairs({"k","z","s","d"}) do
  tk_write("reset",0)
  tk_reset()
  for i=1,6 do tk_buy(branch..i) equal(tk_read(branch..i),1) end
  budget()
  battle()
  tk_open_battle()
  actors[0].hp=99
  tk_turn()
  tk_dew()
  tk_shot()
  tk_storm()
  tk_finish(2)
  local dmg=tk_master(100,0,0,3,0,nil,false)
  if branch=="z" then
    equal(dmg,117)
    actors[0].hp=100
    equal(tk_master(100,0,0,3,0,nil,false),167)
  end
  if branch=="d" then equal(hits[4].kind,"magic") end
end
local nr=0
for id,p in pairs(tk_stock) do
  nr=nr+1
  assert(type(tk_row(id))=="string")
end
equal(nr,39)
assert(string.find(tk_summary(),"1200"))
print("Native progression, solo and combat tests: "..n.." checks OK")
