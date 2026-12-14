-- End-to-end solo progression through the same command layer used by the browser.
local M,C,F,R=require("core.menu"),require("core.campaign"),require("core.forge"),require("core.rules")
local x={mode="solo",L=5000,level=25,cart={}}
local function send(action,params)
  local cmd={action=action}
  for k,v in pairs(x) do cmd[k]=v end
  for k,v in pairs(params or {}) do cmd[k]=v end
  local m=M.request(cmd)
  assert(m.ok,m.msg)
  x.save=m.save
  return m
end
local s=send("view").save.zharik_campaign
local plan={"Z1","attack","Z2","Z3","damage","Z4","Z5","damage","damage","Z6",
  "damage","damage","attack","attack","speed","initiative","defense","crit"}
local nextPurchase=1
local function improve()
  while plan[nextPurchase] and C.offer(s,plan[nextPurchase]).ok do
    s=send("buy",{cart={plan[nextPurchase]}}).save.zharik_campaign
    nextPurchase=nextPurchase+1
  end
  for _,id in ipairs(R.solo.order) do
    local o=F.offer(s,id)
    if o.ok then s=send("forge",{id=id,rank=o.rank}).save.zharik_campaign end
  end
end
local function fight(index)
  local before=s
  local m=send("trial",{kind=index})
  local expected=m.events[index]
  for _=1,12 do
    m=send("trial",{run=m.run,step=true})
    if m.run.done then break end
  end
  assert(m.run.done)
  s=C.load(m.save,"solo")
  assert(s.E==before.E+(m.run.win and expected.experience or 0))
  assert(s.solo.earned==before.solo.earned+(m.run.win and expected.gold or 0))
  assert(s.wins==before.wins+(m.run.win and 1 or 0))
  x.save=C.save(s)
end
improve()
for i=1,120 do
  fight((i-1)%6+1)
  improve()
  if s.E==R.cap then break end
end
assert(s.E==R.cap and s.B==10 and not plan[nextPurchase])
for id,item in pairs(R.solo.items) do assert(s.solo.ranks[id]==#item.prices) end
print(("Предел за %d побед из %d попыток. Заработано %d, осталось %d."):format(
  s.wins,s.solo.attempt,s.solo.earned,s.solo.gold))
local balance=s.solo.gold
fight(1)
assert(s.E==1200 and s.B==10 and s.solo.gold==balance+R.solo.events[1].gold)
print("Опыт ограничен. После достижения предела золото поступает.")
