-- Arena registers are scoped to one combatant. Never copy calculated stats to the save.
function tk_flag(i,key)
  return tonumber(Attack.val_restore(i,"tk_"..key)) or 0
end

function tk_put(i,key,n)
  Attack.val_store(i,"tk_"..key,n)
end

function tk_mod(i,stat,name,amount,turns)
  if amount~=0 then
    Attack.act_attach_modificator(i,stat,"tk_"..name,amount,0,0,turns,false,0,false)
  end
end

function tk_prepare(i)
  if tk_flag(i,"live")==1 then return end
  local t=tk_numbers()
  tk_put(i,"live",1)
  tk_put(i,"lo",t.lo)
  tk_put(i,"hi",t.hi)
  -- Add the difference over the ATOM's starting values, leaving hero bonuses in place.
  local hp=Attack.act_get_par(i,"health")+t.hp-438
  Attack.act_hp(i,hp)
  Attack.act_set_par(i,"health",hp)
  tk_mod(i,"attack","attack",t.attack-9,-100)
  tk_mod(i,"defense","defense",t.defense-8,-100)
  tk_mod(i,"speed","speed",t.speed-3,-100)
  tk_mod(i,"initiative","initiative",t.initiative-4,-100)
  tk_mod(i,"krit","krit",t.krit-5,-100)
  tk_mod(i,"hitback","vine",tk_read("k2")+2*tk_read("k6"),-100)
  for key,step in pairs({magic=8,physical=5,fire=10}) do
    if tk_read(key)>0 then
      Attack.act_attach_modificator_res(i,key,"tk_"..key,step*tk_read(key),0,0,-100,false,0,true)
    end
  end
  Attack.act_apply_spell_begin(i,"tk_growth",-100,false)
  Attack.act_apply_dmgmin_spell("physical",t.lo-34,0,0,-100,false)
  Attack.act_apply_dmgmax_spell("physical",t.hi-50,0,0,-100,false)
  Attack.act_apply_spell_end()
end

function tk_value(power,lead,boss,missing)
  if boss then return 25 end
  if missing or power<=0 then return 10 end
  local q=power/(5*lead)
  if q<0.35 then return 3 end
  if q<0.70 then return 7 end
  if q<1.20 then return 10 end
  if q<1.80 then return 14 end
  return 18
end

function tk_open_battle()
  if tk_read("active")~=1 then return end
  tk_write("ready",0)
  tk_write("last",0)
  local arena=Game.LocName()
  if arena=="train_grounds" or arena=="train1" or arena=="train2" or arena=="train3" then return end
  local solo=tk_alone()
  local power,unit,missing=0,nil,false
  for i=1,Attack.act_count()-1 do
    if Attack.act_chesspiece(i) and not Attack.act_temporary(i) and not Attack.act_pawn(i) then
      local name=Attack.act_name(i)
      if Attack.act_belligerent(i,nil)>2 then
        local lead=tonumber(Attack.atom_getpar(name,"leadership"))
        if lead and lead>0 then power=power+Attack.act_size(i)*lead else missing=true end
      elseif Attack.act_belligerent(i,nil)==1 and tk_name(name) and Attack.act_size(i)==1 then
        unit=i
      end
    end
  end
  if not unit then return end
  if not solo then
    Attack.log("tk_mixed_log")
    return
  end
  tk_prepare(unit)
  local t=tk_numbers()
  tk_write("pending",tk_value(power,t.lead,Attack.get_boss()~=nil,missing))
  tk_write("ready",1)
end

function tk_heal(i,percent,time)
  local hp=Attack.act_hp(i)
  if hp<=0 or percent<=0 then return end
  local maxhp=Attack.act_get_par(i,"health")
  local n=math.min(maxhp-hp,math.floor(maxhp*percent/100+0.5))
  if n>0 then
    Attack.atom_spawn(i,time,"effect_total_cure")
    Attack.act_cure(i,n,time)
  end
end

function tk_turn(tend)
  if tk_flag(0,"live")==1 then
    local heal=4*tk_read("k6")
    if Attack.act_hp(0)*100<=35*Attack.act_get_par(0,"health") and tk_flag(0,"heart")==0 then
      tk_put(0,"heart",1)
      heal=heal+8+10*tk_read("d4")
    end
    tk_heal(0,heal,0)
  end
  return true
end

function tk_finish(victim)
  if tk_flag(0,"live")~=1 or victim==nil then return end
  if Attack.act_belligerent(victim,nil)>2 and not Attack.act_temporary(victim) and not Attack.act_pawn(victim) and tk_flag(victim,"picked")==0 then
    tk_put(victim,"picked",1)
    tk_put(0,"kills",math.min(3,tk_flag(0,"kills")+1))
    tk_heal(0,4*tk_read("harvest"),0)
  end
end

function tk_master(damage,rage,a,r,mode,data,counter)
  if damage>0 and tk_flag(a,"live")==1 and Attack.atk_name()=="moveattack" then
    local pct=100+12*tk_read("z1")+5*tk_read("z5")*tk_flag(a,"kills")
    if Attack.act_size(r)*2<Attack.act_initsize(r) then pct=pct+20*tk_read("z4") end
    if Attack.act_hp(a)*2<Attack.act_get_par(a,"health") then pct=pct+50*tk_read("z6") end
    damage=math.floor(damage*pct/100+0.5)
    if mode==0 and not Attack.act_feature(r,"pawn,boss") then
      if counter then tk_mod(r,"attack","crack",-4*tk_read("k5"),1)
      else tk_mod(r,"defense","bite",-4*tk_read("z2"),1) end
    end
  end
  return damage,rage
end

function tk_slave(damage,rage,a,r,mode,data,counter)
  if damage<=0 or tk_flag(r,"live")~=1 then return damage,rage end
  if Attack.get_caa(a)~=nil and Attack.cell_dist(a,r)>=2 then damage=damage*(1-0.15*tk_read("k1")) end
  if counter then damage=damage*(1-0.25*tk_read("z3")) end
  if tk_flag(r,"ward")==1 then
    damage=damage/2
    if mode==0 then tk_put(r,"ward",0) end
  end
  damage=math.max(1,math.floor(damage+0.5))
  local rank=tk_read("autumn")
  local hp=Attack.act_hp(r)
  if damage>=hp and rank>0 and hp>0 and tk_flag(r,"saved")==0 then
    local left=math.max(1,math.floor(Attack.act_get_par(r,"health")*0.15*rank))
    damage=math.max(0,hp-left)
    if mode==0 then
      tk_put(r,"saved",1)
      Attack.atom_spawn(r,0,"effect_hard_bless")
    end
  end
  return damage,rage
end

function tk_valid(i)
  return Attack.act_enemy(i) and Attack.act_takesdmg(i) and Attack.act_applicable(i)
end

function tk_spellhit(i,pct,kind,delay)
  local lo=math.max(1,math.floor(tk_flag(0,"lo")*pct/100+0.5))
  local hi=math.max(lo,math.floor(tk_flag(0,"hi")*pct/100+0.5))
  Attack.atk_set_damage(kind,lo,hi)
  Attack.atom_spawn(i,delay,"magic_lightning")
  common_cell_apply_damage(i,delay)
end

function tk_storm()
  if tk_flag(0,"live")~=1 then return false end
  local radius=5+tk_read("d1")
  local targets={}
  for i=1,Attack.act_count()-1 do
    if tk_valid(i) and (tk_read("d6")==1 or Attack.cell_dist(0,i)<=radius) then
      table.insert(targets,i)
    end
  end
  if table.getn(targets)==0 then
    Game.InvokeMsgBox("warning","<label=sw_default>")
    Attack.log_label("null")
    return false
  end
  Attack.act_aseq(0,"special")
  local time=Attack.aseq_time(0,"x")
  for j=1,table.getn(targets) do
    local i=targets[j]
    if not Attack.act_feature(i,"pawn,boss") then tk_mod(i,"initiative","wind",-tk_read("d3"),1) end
    tk_spellhit(i,70+15*tk_read("amber"),"magic",time+0.04*j)
  end
  tk_heal(0,math.min(20,4*table.getn(targets))*tk_read("d6"),time)
  return true
end

function tk_shot()
  if tk_flag(0,"live")~=1 then return false end
  local target=Attack.get_target()
  if not target then return false end
  local pct=110+20*tk_read("s1")+15*tk_read("s2")
  if Attack.cell_dist(0,target)>4+2*tk_read("s3") then pct=pct*0.65 end
  Attack.act_aseq(0,"cast")
  local time=Attack.aseq_time(0,"x")
  if tk_read("s6")==1 then
    for i=1,Attack.act_count()-1 do
      if tk_valid(i) and Attack.cell_dist(target,i)==1 then tk_spellhit(i,pct*0.55,"magic",time+0.12) end
    end
  end
  if not Attack.act_feature(target,"pawn,boss") then
    tk_mod(target,"defense","aim",-5*tk_read("s4"),2)
    tk_mod(target,"speed","ice",-tk_read("s5"),1)
  end
  tk_spellhit(target,pct,"glacial",time)
  return true
end

function tk_dew()
  if tk_flag(0,"live")~=1 then return false end
  Attack.act_aseq(0,"guard")
  local time=Attack.aseq_time(0,"x")
  local pct=12+8*tk_read("k3")
  if Attack.act_hp(0)*2<Attack.act_get_par(0,"health") then pct=pct+10*tk_read("z6") end
  tk_heal(0,pct,time)
  tk_mod(0,"defense","bark",6+6*tk_read("k4"),2)
  tk_mod(0,"speed","dew",tk_read("d2"),2)
  tk_put(0,"ward",tk_read("d5"))
  Attack.atom_spawn(0,time,"effect_hard_bless")
  return true
end
