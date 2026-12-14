-- Reference stacks are deliberately synthetic, not data from King's Bounty.
local T,C,S,R=require("core.training"),require("core.campaign"),require("core.stats"),require("core.rules")
local points={{300,60,1},{1000,160,6},{5000,660,22},{15000,1200,45}}
local controls={
  {hp=10,damage=.78}, {hp=7,damage=1.08}, {hp=6,damage=1.1,ranged=true},
  {hp=6,damage=.9,ranged=true,heal=.65}, {hp=6,damage=.95,ranged=true,heal=.43}
}
local starts={
  {{"K1","hp"},{"K1","K3","hp","attack","defense"},{"K1","K2","K3","K4","K5","K6","hp","hp","defense"}},
  {{"Z1","attack"},{"Z1","Z2","attack","damage"},{"Z1","Z2","Z3","Z4","Z5","Z6","damage"}},
  {{"S1"},{"S1","S3","damage"},{"S1","S3","damage","S5","damage","S2","S4","damage","damage","crit"}},
  {{"D1"},{"D1","D2","hp","attack"},{"D1","D2","D3","D4","D5","D6","damage","damage"}},
  {{"S1"},{"S1","D1","S2"},{"S1","S2","S3","S5","D1","D2","D3","D5","hp","damage"}}
}
local function setup(i,j,E)
  local s=C.new("test")
  s.met,s.slot,s.E,s.B=true,1,E,E
  assert(C.buy(s,starts[i][j] or S.plan(i)))
  local list={}
  for _,id in ipairs(R.builds[i].ready) do if s.skills[id] then list[#list+1]=id end end
  assert(C.prepare(s,list))
  return s
end
local keys={"opening","damage","taken","healed","blocked","restored","turn","won","remaining","after","ally"}
local function simulate(s,L,level,kind,trial,control)
  local r=T.new(s,L,level,kind,trial)
  local b=r.s.battle
  if control then
    r.control=control
    local hp=math.floor(L/10)*control.hp
    b.hp,b.stats.hp,b.stats.physical,b.stats.magic,b.stats.speed=hp,hp,0,0,3
    r.s.skills={}
  end
  repeat T.step(r) until r.done
  r.won=r.win and 1 or 0
  r.ally=r.g.units[#r.g.units].hp
  r.remaining=b.hp
  r.after=(r.win and not control) and b.stats.hp or b.hp
  return r
end
local file=assert(io.open("docs/simulations.csv","w"))
file:write("build,L,E,scenario,trial,side,"..table.concat(keys,",").."\n")
local function write(r,prefix)
  local row={}
  for _,k in ipairs(keys) do row[#row+1]=r[k] end
  file:write(prefix..","..table.concat(row,",").."\n")
end
local total=0
for i,build in ipairs(R.builds) do
  for j,point in ipairs(points) do
    local L,E,level=point[1],point[2],point[3]
    local s=setup(i,j,E)
    local damage,base,wins,other,healed,blocked,hits,taken,flags=0,0,0,0,0,0,0,0,0
    for kind,name in ipairs(T.scenarios) do
      local a,c=0,0
      for trial=1,5 do
        local r=simulate(s,L,level,kind,trial)
        local k=simulate(s,L,level,kind,trial,controls[i])
        local prefix=table.concat({build.name,L,E,name,trial},",")
        write(r,prefix..",spirit") write(k,prefix..",stack")
        a,c=a+r.opening,c+k.opening
        wins,other=wins+r.won,other+k.won
        healed,blocked=healed+r.healed,blocked+r.blocked
        hits,taken=hits+r.taken,taken+k.taken
        total=total+1
      end
      damage,base=damage+a,base+c
      if a>c*1.2 then flags=flags+1 end
    end
    print(('| %s | %d | %.0f%% | %d | %d / %d | %.1f | %.1f | %.0f%% |'):format(
      build.name,L,100*damage/base,flags,wins,other,healed/30,blocked/30,100*hits/taken))
  end
end
file:close()
assert(total==600)

-- Until death, no opponent health cap. A hit comes once per round.
local B=require("core.battle")
for j,point in ipairs(points) do
  local L,E,level=point[1],point[2],point[3]
  local s=setup(1,j,E)
  local function endurance(ranged)
    local r=T.new(s,L,level,1)
    local b=r.s.battle
    for i=1,100 do
      B.round(b,i)
      B.turn(b,i)
      B.act(r.s,r.g,{id="K3"})
      B.hit(r.s,S.round(.15*L),{rangedCreature=ranged,resist=b.stats.physical})
      if b.hp<=0 then return i end
    end
    error("survived 100 rounds")
  end
  print(("| %d | %d | %d | %d |"):format(L,math.ceil(math.floor(L/10)*controls[1].hp/S.round(.15*L)),
    endurance(false),endurance(true)))
end
