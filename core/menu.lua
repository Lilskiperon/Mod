-- View model for the offline workbench. Commands here are not engine callbacks.
local S,C,W,R=require("core.stats"),require("core.campaign"),require("core.reward"),require("core.rules")
local M={}
local F=require("core.forge")
local T=require("core.training")
local function start(mode,level)
  local s=C.new(mode,mode=="legacy")
  if mode=="solo" then return F.init(s) end
  W.start(s,{id="meeting",nordlig=true,level=level,L=300,reward=true,enemies={{count=1,leadership=1500}}})
  W.finish(s,"meeting","win")
  if mode=="sandbox" then
    C.meet(s,true,{})
    s.E,s.B,s.capShown=R.cap,R.cap,true
    s.log={"Тестовый запас опыта — "..R.cap}
  end
  return s
end
local function occupied(n)
  local slots={}
  for i=1,n or 0 do slots[i]=true end
  return slots
end
local function perform(s,x)
  local a=x.action
  if a=="meet" then return C.meet(s,x.join,occupied(x.taken),x.late) end
  if a=="slot" then return C.place(s,s.slot==0,occupied(x.taken)) end
  if a=="buy" then return C.buy(s,x.cart) end
  if a=="prepare" then return C.prepare(s,x.list) end
  if a=="reset" then return C.reset(s,true) end
  if a=="forge" then
    local ok,msg=F.buy(s,x.id,x.rank)
    if ok then C.log(s,msg) end
    return ok,msg
  end
  if a=="win" then
    if s.solo then return false,"Награда выдаётся после победы в бою" end
    local b=assert(W.start(s,{id="demo"..s.wins,level=x.level,L=x.L,boss=x.boss,reward=true,
      enemies={{count=1,leadership=x.power}}}))
    local _,msg=W.finish(s,b.id,"win")
    return true,msg
  end
  return true,""
end
local function value(id,v)
  if id=="damage" then return v.low.."–"..v.high end
  return tostring(v[id])..((id=="fire" or id=="physical" or id=="magic" or id=="crit") and "%" or "")
end
function M.request(x)
  local s=x.save and C.load(x.save,x.mode) or start(x.mode,x.level)
  local ok,msg=perform(s,x)
  if x.action=="preset" then
    local candidate=s.id=="sandbox" and start(s.id,x.level) or s
    if candidate.B~=candidate.E then ok,msg=false,"Сначала сбросьте текущую сборку"
    else
      ok,msg=C.buy(candidate,S.plan(x.index))
      if ok then
        s=candidate
        assert(C.prepare(s,R.builds[x.index].ready))
        msg=R.builds[x.index].name..". Осталось "..s.B.." опыта"
      end
    end
  end
  local run
  if x.action=="trial" then
    run=x.run or T.new(s,x.L,x.level,x.kind,nil,x.hard)
    if s.solo and not x.run then s.solo.attempt=(s.solo.attempt or 0)+1 end
    if x.step and not run.done then
      T.step(run,x.option)
      if s.solo and run.done then
        local b=run.s.battle
        if b.id=="solo_"..s.solo.attempt and not s.processed[b.id] then
          s.battle=S.clone(b)
          local _
          _,msg=W.finish(s,b.id,run.win and "win" or "loss")
          run.reward=run.win and msg or "Без награды. Перед новым боем здоровье восстановится."
        end
      end
    end
  end
  local model={save=C.save(s),ok=ok,msg=msg,wait=C.wait(s),cap=R.cap,slots=R.slots}
  if s.pending then
    model.dialog={title=R.meeting,text=R.story,gift=C.gift(s.pending.level,false),late=C.gift(s.pending.level,true)}
    return model
  end
  model.scenarios=T.scenarios
  if run then model.run=run model.trial=T.view(run) end
  if s.solo then
    model.forge={}
    model.events={}
    model.storm=R.solo.storm+R.soloBonus(s,"storm")
    model.hardBonus=R.solo.hardBonus
    model.stormCd=R.solo.cd
    model.stormRadius=R.solo.radius
    for i,id in ipairs(R.solo.order) do model.forge[i]=F.offer(s,id) end
    for i in ipairs(T.scenarios) do model.events[i]=F.encounter(s,i,x.hard) end
  end
  local p,err=C.preview(s,x.action=="view" and x.cart or {})
  if not p then p=s model.msg=err model.ok=false end
  local tier=S.tier(p.E)
  model.tier=tier
  model.title=R.tierNames[tier]
  model.quote=R.quotes[tier]
  model.next=R.thresholds[tier+1] or R.cap
  model.progress=R.thresholds
  model.names=R.tierNames
  model.branches=R.branches
  model.preview=p
  model.stats=S.compute(p,x.L,x.level)
  if p.skills.S1 then
    local function range(percentage)
      return S.round(model.stats.low*percentage/100).."–"..S.round(model.stats.high*percentage/100)
    end
    local t=R.talents
    model.ranges="Вблизи "..range(t.S1.melee).." · Выстрел "..range(t.S1.hit)
    if p.skills.S5 then model.ranges=model.ranges.." · Дуплет ≈ "..range(2*t.S5.hit) end
  end
  model.before=S.compute(s,x.L,x.level)
  model.rows={}
  model.skills={}
  model.builds={}
  model.heart=R.heart
  model.resetWait=R.resetWait
  for i,b in ipairs(R.builds) do
    local q=assert(C.preview({solo=s.solo,E=R.cap,B=R.cap,met=true,ranks={},skills={},ready={}},S.plan(i)))
    model.builds[i]={name=b.name,cost=R.cap-q.B,ready=b.ready,stats=S.compute(q,x.L,x.level),ranks=q.ranks,skills=q.skills}
  end
  for i,id in ipairs(R.stats) do
    local item=R.stock[id]
    local o=C.offer(p,id)
    local k=p.ranks[id] or 0
    local row={id=id,name=item.name,rank=k,max=#item.costs,step=item.step..item.unit,
      offer=o,current=value(id,model.stats)}
    if o.price then
      local copy=S.clone(p)
      copy.ranks[id]=k+1
      row.after=value(id,S.compute(copy,x.L,x.level))
    end
    model.rows[i]=row
  end
  for i,id in ipairs(R.order) do
    local row=S.clone(R.talents[id])
    if s.solo and R.solo.support[id] then
      row.name=R.solo.support[id].name
      row.text=R.solo.support[id].text
    end
    row.offer=C.offer(p,id)
    row.code=R.letters[math.ceil(i/6)]..id:sub(2)
    model.skills[i]=row
  end
  return model
end
return M
