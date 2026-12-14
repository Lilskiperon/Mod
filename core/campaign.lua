local R,S=require("core.rules"),require("core.stats")
local C={}
local F=require("core.forge")
function C.new(id,legacy)
  assert(type(id)=="string" and id~="")
  return {version=R.schema,id=id,legacy=not not legacy,met=false,slot=0,E=0,B=0,ranks={},
    skills={},ready={},wins=0,processed={},log={},capShown=false}
end
function C.log(s,msg)
  s.log[#s.log+1]=msg
  if #s.log>80 then table.remove(s.log,1) end
  return msg
end
function C.cost(s)
  local sum=0
  for k,n in pairs(s.ranks) do
    assert(n>=1 and n%1==0 and n<=#R.stock[k].costs and R.stock[k].tiers[n]<=S.tier(s.E))
    for i=1,n do sum=sum+R.stock[k].costs[i] end
  end
  local ultimate=false
  for id,owned in pairs(s.skills) do
    local t=R.talents[id]
    assert(owned==true and t.tier<=S.tier(s.E))
    for _,key in ipairs(t.requires) do assert(s.skills[key]) end
    if t.ultimate then assert(not ultimate) ultimate=true end
    sum=sum+t.cost
  end
  return sum
end
local function prepared(s,list)
  if #list>R.slots then return false end
  for i,key in ipairs(list) do
    if not s.skills[key] or not R.talents[key].active or S.has(list,key)~=i then return false end
  end
  return true
end
function C.check(s)
  F.check(s)
  assert(s.version==R.schema and s.E%1==0 and s.B>=0 and s.E<=R.cap and s.B+C.cost(s)==s.E,"Кошелёк повреждён")
  assert((s.met and s.E>=R.gift) or (not s.met and s.E==0 and s.slot==0))
  assert(s.slot%1==0 and s.slot>=0 and s.slot<=5 and prepared(s,s.ready))
  assert(s.wins>=0 and (not s.resetAt or s.resetAt<=s.wins))
  if s.battle then assert(s.battle.id and not s.processed[s.battle.id] and s.battle.L>=1) end
  return s
end
function C.save(s) return {zharik_campaign=S.clone(C.check(s))} end
function C.load(data,id)
  local s=S.clone(data.zharik_campaign)
  assert(s.id==id,"Другая кампания")
  return C.check(s)
end
-- Occupied slots refer to the five main places, excluding Zharik's own slot.
function C.place(s,join,occupied)
  if s.solo then return false,"Вся армия — Тыквик. Он всегда в строю" end
  if not s.met or s.battle then return false,"Недоступно сейчас" end
  if not join then s.slot=0 return true,"Жарик вернулся в семечко" end
  if s.slot>0 then return true,"Уже в строю" end
  for i=1,5 do
    if not occupied[i] then s.slot=i return true,"Жарик занял место "..i end
  end
  return false,"Все пять мест заняты. Жарик остался в семечке"
end
function C.gift(level,late)
  if not late then return R.gift end
  return math.min(R.lateCap,R.gift+R.catchup*math.max(0,level-1))
end
function C.meet(s,join,occupied,late)
  if not s.pending or s.met or s.battle then return false,"Нет события" end
  local amount=C.gift(s.pending.level,late and s.legacy)
  s.E,s.B,s.met,s.pending=amount,amount,true,nil
  local _,msg=C.place(s,join,occupied)
  return true,C.log(s,msg..". Получено опыта — "..amount)
end
function C.offer(s,key)
  local reasons={}
  local rank,price,tier
  local t,a=R.talents[key],R.stock[key]
  if s.battle or not s.met then reasons[#reasons+1]="Покупка сейчас недоступна" end
  if a then
    rank=(s.ranks[key] or 0)+1
    price,tier=a.costs[rank],a.tiers[rank]
    if not price then reasons[#reasons+1]="Максимальный ранг" end
  elseif t then
    price,tier=t.cost,t.tier
    if s.skills[key] then reasons[#reasons+1]="Уже изучено" end
    for _,id in ipairs(t.requires) do
      if not s.skills[id] then reasons[#reasons+1]="Требуется «"..R.talents[id].name.."»" end
    end
    if t.ultimate then
      for id in pairs(s.skills) do
        if id~=key and R.talents[id].ultimate then reasons[#reasons+1]="Высший талант уже выбран" end
      end
    end
  else return nil,"Нет такого улучшения" end
  if tier and tier>S.tier(s.E) then reasons[#reasons+1]="Нужен ярус "..R.roman[tier] end
  if price and price>s.B then reasons[#reasons+1]="Не хватает "..(price-s.B).." опыта" end
  return {price=price,tier=tier,rank=rank,ok=#reasons==0,why=table.concat(reasons,". ")}
end
-- The preview has no controller references. Only these fields can change on commit.
function C.preview(s,cart)
  local p={solo=S.clone(s.solo),E=s.E,B=s.B,met=s.met,battle=s.battle~=nil and true or nil,
    skills=S.clone(s.skills),ranks=S.clone(s.ranks),ready=S.clone(s.ready)}
  for _,key in ipairs(cart) do
    local o,err=C.offer(p,key)
    if not o or not o.ok then return nil,err or o.why end
    if o.rank then p.ranks[key]=o.rank else
      p.skills[key]=true
      if R.talents[key].active and #p.ready<R.slots then p.ready[#p.ready+1]=key end
    end
    p.B=p.B-o.price
  end
  return p
end
function C.buy(s,cart)
  if #cart==0 then return false,"Корзина пуста" end
  local p,err=C.preview(s,cart)
  if not p then return false,err end
  assert(p.B+C.cost(p)==s.E)
  local total=s.B-p.B
  s.B,s.skills,s.ranks,s.ready=p.B,p.skills,p.ranks,p.ready
  return true,C.log(s,"На развитие потрачено "..total.." опыта")
end
function C.prepare(s,list)
  if not s.met or s.battle or not prepared(s,list) then return false,"Набор действий недоступен" end
  s.ready=S.clone(list)
  return true,"Подготовка сохранена"
end
function C.wait(s)
  return s.resetAt and math.max(0,R.resetWait-(s.wins-s.resetAt)) or 0
end
function C.reset(s,confirm)
  if not confirm or not s.met or s.battle or C.wait(s)>0 or s.B==s.E then return false,"Сброс недоступен" end
  s.ranks,s.skills,s.ready,s.B,s.resetAt={},{},{},s.E,s.wins
  return true,C.log(s,"Сборка сброшена. Свободно "..s.B.." опыта")
end
return C
