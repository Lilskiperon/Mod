local R,S,C=require("core.rules"),require("core.stats"),require("core.campaign")
local W={}
local F=require("core.forge")
local function potential(f,L)
  if f.boss then return R.boss end
  if f.L==nil then return R.fallback,"Неизвестно постоянное лидерство" end
  if not f.enemies or #f.enemies==0 then return R.fallback,"Нет исходного состава врагов" end
  local power=0.0
  for _,v in ipairs(f.enemies) do
    if not (v.friendly or v.summon or v.reinforcement or v.revived) then
      if not v.count or not v.leadership then return R.fallback,"Неполные данные об исходном отряде" end
      power=power+1.0*v.count*v.leadership
    end
  end
  return R.rewardForPower(power,L)
end
function W.start(s,f)
  if s.pending or s.battle or type(f.id)~="string" or f.id=="" or s.processed[f.id] then
    return nil,"Нельзя начать этот бой"
  end
  if s.solo then
    if not F.armyOK(f.army) or s.slot~=1 then return nil,"Нужен только один Тыквик" end
    if f.gold and (f.gold<0 or f.gold%1~=0 or f.gold>1000000) then return nil,"Неверная добыча" end
  end
  local L=math.max(1,f.L or 1)
  local v=S.compute(s,L,f.level)
  local amount,reason=potential(f,L)
  local b={id=f.id,gold=s.solo and (f.gold or 0) or nil,L=L,level=f.level,stats=v,active=s.slot>0,eligible=f.reward==true and not (f.tutorial or f.training),
    nordlig=f.nordlig,boss=f.boss,reward=amount,reason=reason,hp=v.hp,mana=v.mana,shots=v.shots,round=0,
    cooldown={},once={},bonus=0,turns={},effects={},ward={},responses=0,seen={},loss=false}
  s.battle=b
  return b
end
function W.finish(s,id,result)
  local b=s.battle
  if not b or b.id~=id or s.processed[id] then return 0,"Повтор или чужой бой" end
  assert(result=="win" or result=="retreat" or result=="loss")
  s.battle=nil
  s.processed[id]=true
  if s.solo and b.loss then result="loss" end
  if result~="win" or not b.eligible then return 0,C.log(s,"Бой без опыта"),b.loss end
  if not s.met then
    if not b.boss and (b.nordlig or s.legacy) then s.pending={level=b.level} end
    return 0,s.pending and R.meeting or "До знакомства"
  end
  s.wins=s.wins+1
  if b.reason then C.log(s,b.reason..". Базовая награда "..R.fallback) end
  local gain=math.min(R.cap-s.E,b.active and b.reward or math.floor(b.reward/2))
  s.E,s.B,s.lastAward=s.E+gain,s.B+gain,id
  local msg="Жарик получил "..gain.." опыта. Свободно "..s.B.."."
  if s.solo then
    s.solo.gold,s.solo.earned=s.solo.gold+b.gold,s.solo.earned+b.gold
    msg="Победа! Тыквик получил "..gain.." опыта и "..b.gold.." золота."
  end
  local tier=S.tier(s.E)+1
  if s.E==R.cap then
    if not s.capShown then msg=msg.." Достигнут предел опыта." s.capShown=true end
  else
    msg=msg.." До отметки «"..(R.tierNames[tier] or "Предел").."» ещё "..((R.thresholds[tier] or R.cap)-s.E).."."
  end
  return gain,C.log(s,msg),b.loss
end
return W
