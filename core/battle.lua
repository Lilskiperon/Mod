-- Isolated hex-board simulator. All changes are local to the supplied state and board.
-- An adapter can supply a pure physical damage resolver. No game globals are used.
local R,S=require("core.rules"),require("core.stats")
local T=R.talents
local B={}
local function dist(a,b)
  local q,r=a.q-b.q,a.r-b.r
  return math.max(math.abs(q),math.abs(r),math.abs(q+r))
end
B.distance=dist
local function live(v) return v and v.hp>0 end
local function foe(v) return live(v) and not v.ally end
local function legalHeal(v) return live(v) and v.ally and not v.noHeal and not v.spirit end
local function missing(v)
  return math.max(0,math.min(v.maxHp-v.hp,v.topMissing or (v.maxHp-v.hp)))
end
local function heal(v,amount)
  if not legalHeal(v) then return 0 end
  local h=math.min(missing(v),S.round(amount))
  v.hp=v.hp+h
  if v.topMissing then v.topMissing=v.topMissing-h end
  return h
end
function B.heal(b,amount)
  if not live(b) or not b.active then return 0 end
  local h=math.min(b.stats.hp-b.hp,math.max(0,S.round(amount)))
  b.hp=b.hp+h
  return h
end
function B.round(b,r)
  if r<=b.round then return false end
  b.round,b.responses,b.seen,b.killed=r,0,{},false
  return true
end
-- Wait/resume uses the same token. Extra actions never reset round limits.
function B.turn(b,token)
  assert(token~=nil)
  if not b.active or not live(b) or token==b.token then return 0 end
  b.token,b.root,b.ward,b.acted,b.crunch=token,false,{},false,false
  if not b.heart and b.hp*100<=b.stats.hp*R.heart.threshold then
    b.heart=true
    return B.heal(b,b.stats.hp*R.heart.heal/100)
  end
  return 0
end
function B.startTarget(b,id)
  b.turns[id]=(b.turns[id] or 0)+1
end
function B.endTarget(b,id)
  for key,m in pairs(b.effects[id] or {}) do
    if m.untilTurn and m.untilTurn<=(b.turns[id] or 0) then b.effects[id][key]=nil end
  end
end
local function weaken(b,v,key,amount)
  if v.boss or (v.immune and v.immune[key]) or not live(v) then return end
  local e=b.effects[v.id] or {}
  b.effects[v.id]=e
  e[key]={down=amount,untilTurn=(b.turns[v.id] or 0)+1}
  if key=="initiative" then e[key]={down=amount,round=b.round+1} end
end
function B.value(b,v,key)
  local d=(b.effects[v.id] or {})[key]
  if not d or (d.round and b.round~=d.round) then return v[key] end
  return math.max((key=="speed" or key=="initiative") and 1 or 0,v[key]-d.down)
end
-- Incoming damage is reduced before external resistance, even when multiple protections overlap.
function B.hit(s,amount,info)
  local b=s.battle
  local v=info.ally or b
  if not live(v) then return 0,0 end
  local after=amount
  if not info.indirect and b.active then
    if v==b then
      if info.rangedCreature and s.skills.K1 then after=after*(100-T.K1.block)/100 end
      if b.root then after=after*(100-T.K3.block)/100 end
      if s.solo then
        if b.root and s.skills.K4 then after=after*(100-T.K4.block)/100 end
        if b.ward.self then
          after=after-math.min(after*T.D5.block/100,b.stats.hp*T.D5.cap/100)
          b.ward.self=nil
        end
      end
    else
      if b.root and live(b) and info.adjacent and s.skills.K4 then after=after*(100-T.K4.block)/100 end
      if b.ward[v.id] then
        after=after-math.min(after*T.D5.block/100,b.stats.hp*T.D5.cap/100)
        b.ward[v.id]=nil
      end
    end
    after=math.max(after,amount*R.minDirect/100)
  end
  local factor=math.max(0,100-(info.resist or 0))/100
  local taken=math.min(v.hp,S.round(after*factor))
  if v==b and s.solo and taken>=v.hp and not b.once.autumn and R.soloBonus(s,"autumn")>0 then
    b.once.autumn=true
    local floor=math.max(1,S.round(b.stats.hp*R.soloBonus(s,"autumn")/100))
    taken=math.max(0,v.hp-floor)
    if floor>v.hp then v.hp=floor end
  end
  local prevented=math.min(v.hp,S.round(amount*factor))-taken
  v.hp=v.hp-taken
  if v==b and v.hp==0 then b.loss=true b.root=false end
  if v~=b and v.topMissing then
    v.topMissing=v.unitHp and ((-v.hp)%v.unitHp) or (v.topMissing+taken)
  end
  return taken,prevented
end
local function byHealth(a,c)
  if a.hp==c.hp then return a.cell<c.cell end
  return a.hp>c.hp
end
local function strongestNearby(board,origin)
  local targets={}
  for _,v in ipairs(board.units) do
    if foe(v) and v~=origin and dist(v,origin)==1 then targets[#targets+1]=v end
  end
  table.sort(targets,byHealth)
  return targets
end
local function weakestNearby(board)
  local target
  for _,v in ipairs(board.units) do
    if foe(v) and dist(board.pos,v)==1 and (not target or v.hp<target.hp or
      (v.hp==target.hp and v.cell<target.cell)) then target=v end
  end
  return target
end
local function wounded(board)
  local target,need=nil,0
  for _,v in ipairs(board.units) do
    if legalHeal(v) and missing(v)>0 then
      local ratio=1-v.hp/v.maxHp
      if ratio>need or (ratio==need and target and v.cell<target.cell) then target,need=v,ratio end
    end
  end
  return target
end
local function route(board,path,speed)
  if #path>speed then return nil end
  local p=board.pos
  local seen={}
  local function key(v) return v.q..","..v.r end
  seen[key(p)]=true
  for _,nextPos in ipairs(path) do
    if dist(nextPos,p)~=1 or seen[key(nextPos)] or (board.blocked or {})[key(nextPos)] then return nil end
    for _,v in ipairs(board.units) do if live(v) and dist(nextPos,v)==0 then return nil end end
    p=nextPos
    seen[key(p)]=true
  end
  return p
end
function B.selfAction(s,id)
  return id=="K3" or (s.solo and (id=="D2" or id=="D5" or id=="storm"))
end
local function available(s,board,cmd)
  local b,id,v=s.battle,cmd.id,cmd.target
  local t=T[id] or {}
  if not b or not b.active or not live(b) or b.round<1 or b.token==nil or b.acted then return nil,"Нет хода" end
  if s.solo then
    for _,unit in ipairs(board.units) do if unit.ally then return nil,"Одиночный бой" end end
  end
  if id~="basic" and id~="S1" and not (s.solo and id=="storm") and not S.has(s.ready,id) then return nil,"Действие не подготовлено" end
  if id=="S1" and not s.skills.S1 then return nil,"Нет стрельбы" end
  if b.once[id] or (b.cooldown[id] or 0)>b.round then return nil,"Действие на перезарядке" end
  local ammo=id=="S1" and 1 or (t.ammo or 0)
  if b.shots<ammo or b.mana<(t.mana or 0) then return nil,"Не хватает зарядов или маны" end
  local path=cmd.path or {}
  local melee=id=="basic" or id=="Z3" or id=="Z6"
  if #path>0 and (not melee or b.root) then return nil,"Перемещение невозможно" end
  local dest=route(board,path,b.stats.speed)
  if not dest then return nil,"Путь недопустим" end
  if B.selfAction(s,id) then
    if v then return nil,"Не требует выбора цели" end
    if id=="D2" and b.hp>=b.stats.hp then return nil,"Здоровье полное" end
    if id=="storm" then
      local count=0
      for _,u in ipairs(board.units) do
        if foe(u) and dist(u,board.pos)<=R.solo.radius and not u.magicImmune then count=count+1 end
      end
      if count==0 then return nil,"В радиусе бури нет целей" end
    end
  else
    if not live(v) or not S.has(board.units,v) then return nil,"Нет живой цели" end
    if id=="D2" or id=="D5" then
      if not v.ally or v.spirit or (id=="D2" and (not legalHeal(v) or missing(v)==0)) then return nil,"Нет союзника" end
    elseif v.ally then return nil,"Нужен противник" end
    local d=dist(dest,v)
    if melee and d~=1 then return nil,"Нужно подойти" end
    if t.mana and d>t.range then return nil,"Цель далеко" end
    if ammo>0 and weakestNearby(board) then return nil,"Враг вплотную" end
  end
  return {dest=dest,ammo=ammo,steps=#path}
end
B.available=available
-- The resolver receives unrounded damage bounds, before native combat modifiers.
local function damage(s,v,scale,critical,magic,resolver,report)
  local b=s.battle
  local st=b.stats
  local low,high=st.low*scale,st.high*scale
  local raw
  if magic then
    raw=v.magicImmune and 0 or (low+high)/2*math.max(0,100-(v.magic or 0))/100
  elseif resolver then raw=resolver(low,high,critical,v,b)
  else raw=(low+high)/2*math.max(0,100-(v.physical or 0))/100 end
  local dealt=math.min(v.hp,math.max(0,S.round(raw)))
  v.hp=v.hp-dealt
  report.hits[#report.hits+1]={id=v.id,dealt=dealt,low=low,high=high,canCrit=critical,magic=magic}
  report.total=report.total+dealt
  if s.solo and not live(v) and v.original then
    local restored=B.heal(b,st.hp*R.soloBonus(s,"harvest")/100)
    report.healed=report.healed+restored
  end
  if not live(v) and v.original and s.skills.Z5 and not b.killed then
    b.killed=true
    b.bonus=math.min(T.Z5.cap,b.bonus+T.Z5.step)
  end
end
local function meleeFactor(s,steps)
  local extra=s.skills.Z1 and math.min(T.Z1.cap,steps*T.Z1.step) or 0
  return (100+s.battle.bonus+extra)/100*(s.skills.S1 and T.S1.melee/100 or 1)
end
local function result() return {hits={},total=0,healed=0,taken=0} end
function B.reply(s,v,resolver)
  local b=s.battle
  if not b.active or not live(b) or not foe(v) or v.forbidReply then return nil end
  local i=b.responses+1
  local ratio
  if i==1 then ratio=100
  elseif i==2 and s.skills.K2 then ratio=T.K2.hit
  elseif s.skills.K6 and b.root and i<=T.K6.limit and not b.seen[v.id] then ratio=T.K6.hit end
  if not ratio then return nil end
  b.responses,b.seen[v.id]=i,true
  local r=result()
  damage(s,v,meleeFactor(s,0)*ratio/100,true,false,resolver,r)
  if s.skills.K5 then weaken(b,v,"attack",T.K5.down) end
  return r
end
function B.act(s,board,cmd,resolver)
  local plan,err=available(s,board,cmd)
  if not plan or cmd.cancel then return nil,err or "Отмена" end
  local b,id,v=s.battle,cmd.id,cmd.target
  local t=T[id] or {}
  local r=result()
  b.acted=true
  if t.ultimate then b.once[id]=true end
  if t.cd then b.cooldown[id]=b.round+t.cd end
  b.shots,b.mana=b.shots-plan.ammo,b.mana-(t.mana or 0)
  if id=="storm" then
    b.cooldown.storm=b.round+R.solo.cd
    local ratio=(R.solo.storm+R.soloBonus(s,"storm"))/100
    for _,target in ipairs(board.units) do
      if foe(target) and dist(board.pos,target)<=R.solo.radius then
        damage(s,target,ratio,false,true,nil,r)
      end
    end
  elseif id=="K3" then
    b.root=true
    if s.skills.K6 then r.healed=B.heal(b,b.stats.hp*T.K6.heal/100) end
  elseif id=="D2" and s.solo then r.healed=B.heal(b,b.stats.hp*t.heal/100)
  elseif id=="D5" and s.solo then b.ward.self=true
  elseif id=="D2" then r.healed=heal(v,b.stats.hp*t.heal/100)
  elseif id=="D5" then b.ward[v.id]=true
  elseif t.mana then
    damage(s,v,t.hit/100,false,true,nil,r)
    if id=="D4" and not v.magicImmune then weaken(b,v,"initiative",t.down) end
    if id=="D6" then
      local amount=b.stats.hp*t.heal/100
      r.healed=r.healed+(s.solo and B.heal(b,amount) or heal(wounded(board),amount))
    end
  elseif plan.ammo>0 then
    local mult=dist(board.pos,v)>b.stats.range and R.far/100 or 1
    damage(s,v,t.hit/100*mult,true,false,resolver,r)
    if id=="S4" then weaken(b,v,"speed",t.down) end
    if id=="S5" and live(v) then damage(s,v,t.hit/100*mult,false,false,resolver,r) end
    if id=="S6" then
      local list=strongestNearby(board,v)
      for i=1,math.min(#list,t.limit) do damage(s,list[i],t.splash/100*mult,false,false,resolver,r) end
    end
  else
    local initial=board.pos
    board.pos=plan.dest
    local melee=meleeFactor(s,0)
    local first=meleeFactor(s,id=="basic" and plan.steps or 0)
    damage(s,v,first*(t.hit or 100)/100,true,false,resolver,r)
    local killed=not live(v)
    if id=="basic" and s.skills.Z2 and not b.crunch then
      weaken(b,v,"defense",T.Z2.down) b.crunch=true
    end
    if not killed and not v.noCounter and (v.counter or 0)>0 then
      local amount=type(v.counter)=="number" and v.counter or 0
      r.taken=B.hit(s,amount,{resist=b.stats.physical})
    end
    if live(b) then
      if id=="Z3" then board.pos=initial
      elseif id=="Z6" then
        if killed then v=weakestNearby(board) end
        if foe(v) and dist(board.pos,v)==1 then damage(s,v,melee*t.hit/100,false,false,resolver,r) end
      elseif id=="basic" and s.skills.Z4 and live(v) and dist(board.pos,v)==1 then
        damage(s,v,melee*T.Z4.hit/100,false,false,resolver,r)
      end
    end
  end
  return r
end
return B
