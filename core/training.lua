-- Artificial opponents, completely separate from campaign rewards. See docs/BALANCE.md.
local S,B,A,W,R=require("core.stats"),require("core.battle"),require("core.auto"),require("core.reward"),require("core.rules")
local T={}
local F=require("core.forge")
T.scenarios={"Медленная пехота","Быстрые бойцы","Стрелки","Маги","Смешанная армия","Босс"}
local patterns={
  {{1,0,"Пехота"},{2,-1,"Пехота"}}, {{1,0,"Всадники"},{1,-1,"Всадники"}},
  {{4,0,"Стрелки"},{5,-1,"Стрелки"}}, {{4,0,"Маги"},{3,1,"Маги"}},
  {{1,0,"Стража"},{3,0,"Стрелки"},{4,-1,"Маги"}}, {{2,0,"Босс"}}
}
local directions={{1,0},{1,-1},{0,-1},{-1,0},{-1,1},{0,1}}
local function vacant(g,p)
  if B.distance(g.pos,p)==0 then return false end
  for _,u in ipairs(g.units) do if u.hp>0 and B.distance(p,u)==0 then return false end end
  return true
end
local function toward(g,v,target)
  local best=v
  for _,d in ipairs(directions) do
    local p={q=v.q+d[1],r=v.r+d[2]}
    if B.distance(p,target)<B.distance(best,target) and vacant(g,p) then best=p end
  end
  return best
end
local function paths(g,speed)
  local list={}
  for _,u in ipairs(g.units) do
    if not u.ally and u.hp>0 then
      local path,p={},g.pos
      for _=1,speed do
        if B.distance(p,u)<=1 then break end
        local dest=toward(g,p,u)
        if dest==p then break end
        p=dest
        table.insert(path,p)
      end
      if B.distance(p,u)==1 then list[u.id]=path end
    end
  end
  return list
end
function T.new(source,L,level,scenario,trial,hard)
  local s=S.clone(source)
  assert(s.met and not s.battle and s.slot>0)
  local info={id="zharik_trial",L=L,level=level,training=true,reward=false}
  local event
  if s.solo then
    event=F.encounter(s,scenario,hard)
    info={id="solo_"..((s.solo.attempt or 0)+1),L=L,level=level,army={R.unit},reward=true,boss=scenario==6,
      gold=event.gold,enemies={{count=1,leadership=L*event.power}}}
  end
  local b=assert(W.start(s,info))
  local g={pos={q=0,r=0},units={}}
  local strength=event and event.strength or ({.9,.95,1,1.05,1.1})[trial or 3]
  local data=patterns[scenario]
  for i,t in ipairs(data) do
    local ranged=t[3]=="Стрелки" or t[3]=="Маги"
    local boss=t[3]=="Босс"
    local hp=S.round(L*(boss and 1.15 or .82)*strength/#data)
    g.units[i]={q=t[1],r=t[2],id="foe"..i,cell=i,name=t[3],hp=hp,maxHp=hp,attack=20,defense=12,
      magic=boss and 35 or 10,original=true,speed=scenario==2 and 3 or 1,initiative=4,
      counter=ranged and 0 or S.round(L*.032*strength),boss=boss,ranged=ranged,caster=t[3]=="Маги"}
  end
  if not s.solo then g.units[#data+1]={id="friend",name="Союзник",cell=9,q=0,r=1,ally=true,
    hp=S.round(L*.39),maxHp=S.round(L*.5),topMissing=S.round(L*.11)} end
  B.round(b,1)
  B.turn(b,1)
  return {s=s,g=g,kind=scenario,strength=strength,damage=0,opening=0,healed=0,blocked=0,taken=0,
    restored=0,last="Выберите цель и действие. Дистанция указана в клетках.",turn=1}
end
function T.options(run)
  local s,g=run.s,run.g
  local list={}
  if not run.done then
    local routes=paths(g,s.battle.stats.speed)
    local function add(id,i)
      local v=g.units[i]
      local path=(id=="basic" or id=="Z3" or id=="Z6") and routes[v.id] or nil
      local cmd={id=id,target=v,path=path}
      if B.available(s,g,cmd) then
        local t=(s.solo and R.solo.support[id]) or R.talents[id]
        local name=t and (t.action or t.name) or "Удар"
        if id=="storm" then name=R.solo.items.storm.name end
        t=R.talents[id]
        local cost=(t and t.mana and " · "..t.mana.." маны") or (t and t.ammo and " · "..t.ammo.." зар.") or ""
        list[#list+1]={id=id,index=i,label=name..cost,path=path}
      end
    end
    for i in ipairs(g.units) do
      add("basic",i) add("S1",i)
      for _,id in ipairs(s.ready) do if not B.selfAction(s,id) then add(id,i) end end
    end
    for _,id in ipairs(s.ready) do if B.selfAction(s,id) then add(id,0) end end
    if s.solo then add("storm",0) end
  end
  return list
end
-- In the paired control a synthetic stack fills the same place. Both sides use
-- the same incoming attacks, movement and deterministic damage resolver.
local function control(run)
  local g,b,k=run.g,run.s.battle,run.control
  local count=math.ceil(b.hp/k.hp)
  local target
  for _,v in ipairs(g.units) do
    if v.hp>0 and not v.ally and (not target or B.distance(v,g.pos)<B.distance(target,g.pos)) then target=v end
  end
  local r={total=0,healed=0,taken=0}
  local friend=g.units[#g.units]
  if k.heal and run.turn%3==2 and friend.hp>0 and friend.topMissing>=count*k.heal*.7 then
    r.healed=math.min(friend.topMissing,S.round(count*k.heal))
    friend.hp=friend.hp+r.healed friend.topMissing=friend.topMissing-r.healed
  elseif target then
    if not k.ranged then
      for _=1,b.stats.speed do g.pos=toward(g,g.pos,target) end
    end
    local d=B.distance(g.pos,target)
    if k.ranged or d==1 then
      local factor=k.ranged and (d==1 and .7 or (d>4 and .5 or 1)) or 1
      r.total=math.min(target.hp,S.round(count*k.damage*factor))
      target.hp=target.hp-r.total
      if d==1 and target.hp>0 then r.taken=B.hit(run.s,target.counter,{}) end
    end
  end
  return r
end
function T.step(run,index)
  if run.done then return end
  local s,g=run.s,run.g
  local b=s.battle
  local cmd
  if index then
    local o=T.options(run)[index]
    if not o then return end
    cmd={id=o.id,target=g.units[o.index],path=o.path}
  elseif not run.control then cmd=A.choose(s,g,paths(g,b.stats.speed)) end
  local r={total=0,healed=0,taken=0}
  local name="Сближение"
  if run.control then r=control(run)
  elseif cmd then
    r=assert(B.act(s,g,cmd))
    local t=(s.solo and R.solo.support[cmd.id]) or R.talents[cmd.id]
    name=t and (t.action or t.name) or "Удар"
    if cmd.id=="storm" then name=R.solo.items.storm.name end
  else
    for _,v in ipairs(g.units) do
      if not v.ally and v.hp>0 then g.pos=toward(g,g.pos,v) break end
    end
  end
  local received,blocked=r.taken,0
  local ally=g.units[#g.units]
  -- Both parties have the same allied detachment. Its attack is not credited to the tested slot.
  local support=0
  if not s.solo and ally.hp>0 then
    for _,v in ipairs(g.units) do
      if not v.ally and v.hp>0 then
        support=math.min(v.hp,S.round(.125*b.L*ally.hp/ally.maxHp))
        v.hp=v.hp-support
        break
      end
    end
  end
  if not s.solo and cmd and cmd.id=="K3" then run.restored=run.restored+r.healed r.healed=0 end
  run.healed=run.healed+r.healed
  for i,v in ipairs(g.units) do
    if b.hp>0 and v.hp>0 and not v.ally then
      B.startTarget(b,v.id)
      if not v.ranged then
        for _=1,B.value(b,v,"speed") do
          local dest=toward(g,v,g.pos)
          v.q,v.r=dest.q,dest.r
        end
      end
      local close=B.distance(v,g.pos)==1
      if close or v.ranged then
        local raw=S.round(b.L*.145*run.strength/(#g.units-(s.solo and 0 or 1))*B.value(b,v,"attack")/20)
        local taken,guard=B.hit(s,raw,{rangedCreature=v.ranged and not v.caster,
          resist=v.caster and b.stats.magic or b.stats.physical})
        received=received+taken blocked=blocked+guard
        if not s.solo and ally.hp>0 then
          local _,saved=B.hit(s,math.floor(raw*.32),{ally=ally,adjacent=B.distance(ally,g.pos)==1})
          blocked=blocked+saved
        end
        if close and not v.ranged and b.hp>0 then
          if run.control then
            if b.responses==0 then
              local n=math.min(v.hp,S.round(math.ceil(b.hp/run.control.hp)*run.control.damage))
              v.hp=v.hp-n r.total=r.total+n b.responses=1
            end
          else
            local reply=B.reply(s,v)
            r.total=r.total+(reply and reply.total or 0)
            if s.solo and reply then run.healed=run.healed+reply.healed end
          end
        end
      end
      B.endTarget(b,v.id)
    end
  end
  run.damage,run.taken,run.blocked=run.damage+r.total,run.taken+received,run.blocked+blocked
  if run.turn<=3 then run.opening=run.opening+r.total end
  run.last=name..". Урон "..r.total..", урон союзника "..support..", получено "..received..", лечение союзника "..r.healed..", предотвращено "..blocked.."."
  if s.solo then
    run.last=name..". Урон "..r.total..", получено "..received..", предотвращено "..blocked.."."
    if b.once.autumn and not run.autumn then
      run.autumn=true
      run.last=run.last.." Вторая осень спасла Тыквика!"
    end
  end
  run.animation=b.hp==0 and "Fall" or (cmd and ({storm="Cast",K3="Guard",S1="Shoot",S4="Shoot",S5="Shoot",S6="Shoot",
    D1="Cast",D2="Cast",D4="Cast",D5="Cast",D6="Cast"})[cmd.id]) or (cmd and "Strike" or "Run")
  local alive=false
  for _,v in ipairs(g.units) do if v.hp>0 and not v.ally then alive=true end end
  if b.hp==0 then run.done=s.solo and "Тыквик погиб" or "Спутник погиб"
  elseif not alive then run.done="Победа" run.win=true
  elseif run.turn>=12 then run.done="Лимит раундов"
  else
    run.turn=run.turn+1
    B.round(b,run.turn)
    if run.control then b.token=run.turn b.acted=false
    else run.restored=run.restored+B.turn(b,run.turn) end
  end
end
function T.view(run)
  local b=run.s.battle
  local units={}
  for _,v in ipairs(run.g.units) do
    units[#units+1]={name=v.name,hp=v.hp,max=v.maxHp,distance=B.distance(v,run.g.pos),ally=v.ally}
  end
  return {options=T.options(run),units=units,hp=b.hp,stormWait=math.max(0,(b.cooldown.storm or 0)-b.round),shots=b.shots,mana=b.mana,round=run.turn,
    done=run.done,animation=run.animation,last=run.last,total=run.damage,healed=run.healed+run.restored,blocked=run.blocked}
end
return T
