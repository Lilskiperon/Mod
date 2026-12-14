local R=require("core.rules")
local S={}
function S.clone(v)
  if type(v)~="table" then return v end
  local t={}
  for k,x in pairs(v) do t[k]=S.clone(x) end
  return t
end
function S.has(list,x)
  for i,v in ipairs(list) do if v==x then return i end end
end
function S.tier(E)
  for i=#R.thresholds,1,-1 do if E>=R.thresholds[i] then return i end end
  return 0
end
function S.round(x) return math.floor(x+.5) end
function S.compute(s,L,level)
  local b,t=R.base,R.talents
  L=math.max(1,L)
  local function bonus(key) return (s.ranks[key] or 0)*R.stock[key].step end
  local function scaled(raw,rate,key)
    -- Avoid premature rounding and 32-bit integer overflow in the web VM.
    local value=(raw*1000.0+L*rate)*(100+bonus(key))
    if s.solo then
      local item=key=="hp" and "bark" or "fang"
      value=value*R.solo[key]*(100+R.soloBonus(s,item))/10000
    end
    return S.round(value/100000)
  end
  local function talent(id,field)
    return s.skills[id] and t[id][field] or 0
  end
  local up=math.min(b.levelCap,math.floor(b.levelRate*(level-1)/100))
  return {hp=scaled(b.hp,b.hpRate,"hp"),low=scaled(b.low,b.lowRate,"damage"),
    high=scaled(b.high,b.highRate,"damage"),attack=b.attack+up+bonus("attack"),
    defense=b.defense+up+bonus("defense"),crit=b.crit+bonus("crit"),
    speed=b.speed+bonus("speed"),initiative=b.initiative+bonus("initiative"),
    physical=bonus("physical"),poison=b.poison,fire=b.fire+bonus("fire"),magic=bonus("magic"),
    shots=talent("S1","shots")+talent("S2","shots"),range=math.max(talent("S1","range"),talent("S3","range")),
    mana=talent("D1","pool")+talent("D3","pool")}
end
function S.plan(n)
  local b=assert(R.builds[n])
  local list=S.clone(b.skills or {})
  if b.branch then for i=1,6 do list[#list+1]=b.branch..i end end
  for _,id in ipairs(R.stats) do
    for _=1,b.ranks[id] or 0 do list[#list+1]=id end
  end
  return list
end
return S
