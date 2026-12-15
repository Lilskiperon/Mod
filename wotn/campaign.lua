-- Only scalar variables owned by this hero enter the save.
function tk_read(key)
  return tonumber(Logic.hero_lu_var("tk_"..key)) or 0
end

function tk_write(key, value)
  Logic.hero_lu_var("tk_"..key, value)
end

function tk_gold()
  return tonumber(Logic.hero_lu_item("money","count")) or 0
end

function tk_stage()
  local total = tk_read("total")
  if total >= 960 then return 5 end
  if total >= 660 then return 4 end
  if total >= 360 then return 3 end
  if total >= 160 then return 2 end
  return 1
end

function tk_form()
  local stage = tk_stage()
  if stage >= 5 then return "tykvik5" end
  if stage >= 3 then return "tykvik3" end
  return "tykvik1"
end

function tk_name(name)
  return name == "tykvik1" or name == "tykvik3" or name == "tykvik5"
end

function tk_alone()
  local army = Logic.hero_lu_army()
  local found = 0
  for i = 1,7 do
    local name,n = Logic.army_get(army,i)
    if (tonumber(n) or 0) > 0 then
      if not tk_name(name) or tonumber(n) ~= 1 or i > 5 then return false end
      found = found+1
    end
  end
  return found == 1
end

function tk_start()
  tk_write("active",1)
  tk_write("total",60)
  tk_write("free",60)
  tk_write("ready",0)
  tk_write("reset",0)
  Logic.hero_lu_army("tykvik1|1")
  Logic.hero_add_item("zharik_seed",1)
end

function tk_numbers()
  local L = math.max(1,tonumber(Logic.hero_lu_item("leadership","count")) or 1)
  local lv = math.max(1,tonumber(Logic.hero_lu_var("level")) or 1)
  local bonus = math.min(31,math.floor(0.8*(lv-1)))
  local hp = 3.2*(35+0.68*L)*(1+0.1*tk_read("hp"))*(1+0.1*tk_read("honey"))
  local factor = 2.4*(1+0.08*tk_read("damage"))*(1+0.08*tk_read("lash"))
  return {lead=L, hp=math.floor(hp+0.5), lo=math.floor((3+0.075*L)*factor+0.5),
    hi=math.floor((5+0.105*L)*factor+0.5), attack=9+bonus+3*tk_read("attack"),
    defense=8+bonus+3*tk_read("defense"), speed=3+tk_read("speed"),
    initiative=4+tk_read("initiative"), krit=5+5*tk_read("crit")}
end

function tk_label(key)
  return "<label=tk_"..key..">"
end

function tk_summary()
  if tk_read("active") ~= 1 then return tk_label("inactive") end
  local t = tk_numbers()
  local result = tk_label("stage"..tk_stage()).."   "..tk_label("total").." "..tk_read("total").."/1200"
  result = result.."<br>"..tk_label("free").." "..tk_read("free").."     "..tk_label("gold").." "..tk_gold()
  result = result.."<br>"..tk_label("life").." "..t.hp.."     "..tk_label("force").." "..t.lo.."-"..t.hi
  result = result.."<br>"..tk_label("ad").." "..t.attack.."/"..t.defense.."     "..tk_label("si").." "..t.speed.."/"..t.initiative
  if not tk_alone() then result = result.."<br>"..tk_label("mixed")
  else
    local army=Logic.hero_lu_army()
    local name=Logic.army_get(army,1)
    if name~=tk_form() then result=result.."<br>"..tk_label("growth") end
  end
  return result
end

function tk_offer(id)
  local p = tk_stock[id]
  if not p or tk_read("active") ~= 1 then return nil,tk_label("inactive") end
  local nextRank = tk_read(id)+1
  local cost = p.cost[nextRank]
  if not cost then return nil,tk_label("max") end
  if tk_stage() < p.stage[nextRank] then return nil,tk_label("stage").." "..p.stage[nextRank] end
  if p.ultimate and tk_read("crown") > 0 then return nil,tk_label("crown") end
  for i=1,table.getn(p.needs) do
    if tk_read(p.needs[i]) == 0 then return nil,tk_label("need").." "..tk_label(p.needs[i]) end
  end
  local funds = tk_read("free")
  local currency = tk_label("xp")
  if p.gold then funds = tk_gold() currency = tk_label("coins") end
  if cost > funds then return nil,tk_label("short").." "..(cost-funds).." "..currency end
  if not tk_alone() then return nil,tk_label("mixed") end
  return cost,cost.." "..currency
end

function tk_row(id)
  local cost,msg = tk_offer(id)
  local c = "<color=176,170,152>"
  if cost then c = "<color=248,202,96>" end
  return c..tk_label(id).."  "..tk_read(id).."/"..table.getn(tk_stock[id].cost).."</color>   "..msg
end

function tk_buy(id) --ftag:action
  local cost = tk_offer(id)
  if not cost then return true end
  local p = tk_stock[id]
  if p.gold then
    Logic.hero_lu_item("money","count",tk_gold()-cost)
  else
    tk_write("free",tk_read("free")-cost)
  end
  if p.ultimate then tk_write("crown",1) end
  tk_write(id,tk_read(id)+1)
  return true
end

function tk_reset() --ftag:action
  if tk_read("active")==1 and tk_alone() and tk_read("reset")==0 and tk_read("free")<tk_read("total") then
    for key,p in pairs(tk_stock) do
      if not p.gold then tk_write(key,0) end
    end
    tk_write("crown",0)
    tk_write("free",tk_read("total"))
    tk_write("reset",10)
  end
  return true
end

function tk_wait()
  return tk_label("wait").." "..tk_read("reset")
end

function tk_grow() --ftag:action
  if tk_read("active")==1 and tk_alone() then
    Logic.hero_lu_army(tk_form().."|1")
  end
  return true
end

function tk_reward(fake, amount)
  if tk_read("active")~=1 or tk_read("ready")~=1 then return end
  tk_write("ready",0)
  if fake or (tonumber(amount) or 0)<=0 then return end
  local gain = math.min(1200-tk_read("total"),tk_read("pending"))
  tk_write("total",tk_read("total")+gain)
  tk_write("free",tk_read("free")+gain)
  tk_write("reset",math.max(0,tk_read("reset")-1))
  tk_write("last",gain)
end
