-- Economy of the single-unit campaign. No mutable global wallet.
local S,R=require("core.stats"),require("core.rules")
local F={}
function F.init(s)
  assert(not s.met and not s.battle and not s.pending)
  s.solo={earned=0,gold=0,ranks={}}
  s.met,s.slot,s.E,s.B=true,1,R.gift,R.gift
  return s
end
function F.armyOK(army)
  if type(army)~="table" or not army[1] then return false end
  for i in pairs(army) do if i~=1 then return false end end
  return army[1].id==R.unit.id and army[1].count==1
end
function F.check(s)
  local f=s.solo
  if not f then return end
  assert(s.met and s.slot==1 and not s.pending,"Тыквик должен оставаться в строю")
  assert(f.gold>=0 and f.gold%1==0 and f.earned>=0 and f.earned%1==0,"Неверный баланс золота")
  local spent=0
  for id,n in pairs(f.ranks) do
    local item=R.solo.items[id]
    assert(item and n%1==0 and n>=1 and n<=#item.prices and S.tier(s.E)>=item.tiers[n])
    for i=1,n do spent=spent+item.prices[i] end
  end
  assert(f.gold+spent==f.earned,"Казна повреждена")
end
function F.offer(s,id)
  local item=R.solo.items[id]
  if not item or not s.solo then return nil end
  local n=s.solo.ranks[id] or 0
  local price,tier=item.prices[n+1],item.tiers[n+1]
  local reason=""
  if s.battle then reason="Идёт бой"
  elseif not price then reason="Высший ранг"
  elseif tier>S.tier(s.E) then reason="Нужен ярус "..R.roman[tier]
  elseif price>s.solo.gold then reason="Не хватает "..(price-s.solo.gold).." золота" end
  return {id=id,name=item.name,description=item.text,rank=n,max=#item.prices,price=price,tier=tier,
    why=reason,ok=reason=="",current=n*item.step,next=(n+1)*item.step}
end
function F.buy(s,id,expected)
  local o=F.offer(s,id)
  if not o or o.rank~=expected then return false,"Предложение изменилось" end
  if not o.ok then return false,o.why end
  s.solo.gold=s.solo.gold-o.price
  s.solo.ranks[id]=o.rank+1
  F.check(s)
  return true,o.name.." · "..R.roman[o.rank+1]..". Потрачено золота — "..o.price
end
function F.encounter(s,i,hard)
  local config=R.solo.events[i]
  local scale=math.min(1.5,1+(s.E-R.gift)/2200)
  local xp=i==6 and R.boss or R.rewardForPower(config.power,1)
  local mult=hard and (1+R.solo.hardBonus/100) or 1
  return {power=config.power,experience=math.min(R.cap-s.E,xp),gold=S.round(config.gold*mult),strength=config.strength*scale*mult}
end
return F
