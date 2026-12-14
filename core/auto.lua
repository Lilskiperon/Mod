local S,B,R=require("core.stats"),require("core.battle"),require("core.rules")
local A={}
-- Only consider paths that the caller has actually made available.
function A.choose(s,board,paths)
  local best,priority,score=nil,0,-1
  local near=0
  for _,v in ipairs(board.units) do
    if not v.ally and v.hp>0 and B.distance(board.pos,v)==1 then near=near+1 end
  end
  local function check(id,index)
    local target=board.units[index]
    local path=(target and paths and (id=="basic" or id=="Z3" or id=="Z6")) and paths[target.id] or nil
    local cmd={id=id,target=target,path=path}
    if not B.available(s,board,cmd) then return end
    local copy=S.clone(board)
    local result=B.act(S.clone(s),copy,{id=id,target=copy.units[index],path=path})
    local p=1
    if target and not target.ally and copy.units[index].hp==0 and result.taken==0 then p=4
    elseif id=="D2" and result.healed>=S.round(s.battle.stats.hp*R.talents.D2.heal/100)*R.healAI/100 then p=3
    elseif id=="K3" and near>=2 then p=2 end
    local val=result.total+result.healed*.001
    if p>priority or (p==priority and val>score) then best,priority,score=cmd,p,val end
  end
  for i in ipairs(board.units) do
    check("basic",i)
    check("S1",i)
    for _,id in ipairs(s.ready) do if not B.selfAction(s,id) then check(id,i) end end
  end
  for _,id in ipairs(s.ready) do if B.selfAction(s,id) then check(id,0) end end
  if s.solo then check("storm",0) end
  return best
end
return A
