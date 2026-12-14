local R,C,S,W,B,A=require("core.rules"),require("core.campaign"),require("core.stats"),require("core.reward"),require("core.battle"),require("core.auto")
local checks,groups=0,0
local function eq(actual,expected)
  checks=checks+1
  if actual~=expected then error(("Ожидалось %s, получено %s"):format(tostring(expected),tostring(actual)),2) end
end
local function test(name,run)
  run()
  groups=groups+1
  print("ok  "..name)
end
local function player(E,level)
  local s=C.new("A",false)
  local b=W.start(s,{id="intro",nordlig=true,level=level or 1,L=300,reward=true})
  assert(b)
  W.finish(s,"intro","win")
  assert(C.meet(s,true,{}))
  s.E,s.B=E or 60,E or 60
  return s
end
local function f(id,power)
  return {id=id or "b",L=2000,level=10,reward=true,enemies={{count=1,leadership=power or 15000}}}
end
local function win(s,info)
  assert(W.start(s,info))
  return W.finish(s,info.id,"win")
end
local function fighter(n)
  local s=player(1200)
  assert(C.buy(s,S.plan(n)))
  assert(C.prepare(s,R.builds[n].ready))
  local b=W.start(s,f())
  B.round(b,1)
  B.turn(b,1)
  return s,b
end
local function unit(i,x,hp,y)
  return {id="u"..i,cell=i,q=x,r=y or 0,hp=hp or 5000,maxHp=hp or 5000,original=true,
    speed=2,initiative=2,defense=10,attack=9}
end
local function board(...) return {pos={q=0,r=0},units={...}} end
local function act(s,g,id,v,path)
  return assert(B.act(s,g,{id=id,target=v,path=path}))
end
local function turn(b,i)
  B.round(b,i)
  B.turn(b,i)
end
test("Событие, старое сохранение, пять мест и один дух",function()
  local s=C.new("B",true)
  local info=f() info.level=99
  win(s,info)
  eq(C.gift(s.pending.level,true),660)
  eq(C.gift(7,true),150)
  assert(C.meet(s,true,{1,2,3,4,5},true))
  eq(s.slot,0) eq(s.E,660)
  eq(C.meet(s,false,{}),false)
  assert(C.place(s,true,{true,true}))
  eq(s.slot,3)
  assert(C.place(s,true,{}))
  eq(s.slot,3)
  assert(C.place(s,false,{}))
  eq(s.slot,0)
  local fresh=C.new("C")
  win(fresh,f())
  eq(fresh.pending,nil)
  local intro=f("x") intro.nordlig=true intro.boss=true
  win(fresh,intro) eq(fresh.pending,nil)
  intro.id="y" intro.boss=false
  win(fresh,intro) assert(C.meet(fresh,false,{},true))
  eq(fresh.E,60) eq(fresh.slot,0)
end)
test("Границы q, состав на старте, босс, резерв и журнал",function()
  for _,row in ipairs({{3499,3},{3500,7},{6999,7},{7000,10},{11999,10},{12000,14},{15000,14},{17999,14},{18000,18}}) do
    local info=f("b",row[1])
    for _,flag in ipairs({"friendly","summon","reinforcement","revived"}) do
      table.insert(info.enemies,{count=90,leadership=100,[flag]=true})
    end
    local s=player() assert(W.start(s,info))
    info.enemies[1].count=200 info.L=1
    eq(W.finish(s,"b","win"),row[2])
    eq(W.finish(s,"b","win"),0) eq(s.wins,1)
    eq(W.start(C.load(C.save(s),"A"),f("b")),nil)
  end
  local s=player() C.place(s,false,{})
  eq(win(s,f()),7)
  local boss=f("boss") boss.boss=true boss.enemies=nil
  eq(win(s,boss),12)
  C.place(s,true,{})
  local fallback=f("x") fallback.enemies=nil
  eq(win(s,fallback),10)
  assert(s.log[#s.log-1]:find("исходного"))
  local l=f("min",5) l.L=0
  eq(win(s,l),10)
end)
test("Нет зачёта за обучение, тренировку, поражение или отступление",function()
  local s=player()
  for _,key in ipairs({"tutorial","training","reward"}) do
    local info=f(key) info[key]=key~="reward"
    eq(win(s,info),0)
  end
  for _,key in ipairs({"loss","retreat"}) do
    assert(W.start(s,f(key))) eq(W.finish(s,key,key),0)
  end
  eq(s.E,60) eq(s.wins,0)
end)
test("Порог 159 → 160, предел 1197 → 1200, повторный сброс",function()
  local s=player(159)
  -- A weak battle from the seed grants exactly one.
  C.place(s,false,{}) eq(win(s,f("small",1)),1)
  eq(S.tier(s.E),2)
  s=player(1197)
  local amount,msg=win(s,f("large",19000))
  eq(amount,3) eq(s.E,1200) assert(msg:find("предел"))
  assert(C.buy(s,{"K1"})) eq(C.reset(s,false),false) eq(s.resetAt,nil)
  assert(C.reset(s,true)) eq(s.B,1200) eq(#s.ready,0)
  assert(C.buy(s,{"D1"}))
  for i=1,10 do
    eq(C.reset(s,true),false)
    local gained,text=win(s,f("m"..i))
    eq(gained,0) eq(text:find("предел"),nil)
  end
  assert(C.reset(s,true)) eq(s.B,1200) eq(#s.ready,0)
end)
test("59 против 60, последовательные ранги, атомарность, один высший",function()
  local s=player(79) assert(C.buy(s,{"hp"})) eq(s.B,59)
  eq(C.buy(s,{"S1"}),false)
  eq(C.buy(s,{"hp"}),false)
  eq(C.buy(s,{"attack","S5"}),false) eq(s.ranks.attack,nil)
  s=player() assert(C.buy(s,{"S1"})) eq(s.B,0)
  s=player(1200) assert(C.buy(s,{"K1","K2","K3","K4","K5","K6","D1","D2","D3","D4","D5"}))
  eq(C.offer(s,"D6").ok,false) eq(#s.ready,3)
  eq(C.prepare(s,{"D1","D1"}),false) eq(C.prepare(s,{"D1","D2","D4","D5"}),false)
end)
test("Округление, контрольные значения и пять сборок",function()
  local s=player()
  for _,row in ipairs({{300,239,26,37},{1000,715,78,110},{5000,3435,378,530},{15000,10235,1128,1580},{30000,20435,2253,3155}}) do
    local v=S.compute(s,row[1],1)
    eq(v.hp,row[2]) eq(v.low,row[3]) eq(v.high,row[4])
  end
  for i,total in ipairs({1200,1190,1200,1200,1200}) do
    s=player(1200) assert(C.buy(s,S.plan(i))) eq(C.cost(s),total) eq(s.B,1200-total)
    local x=0 for k in pairs(s.skills) do x=x+R.talents[k].cost end
    eq(x,({580,625,635,595,600})[i])
    assert(C.prepare(s,R.builds[i].ready))
    local v=S.compute(s,5000,100)
    if i==1 then eq(v.hp,5153) end
    if i==3 then eq(v.hp,3435) eq(v.low,529) eq(v.high,742) eq(v.range,6) end
  end
end)
test("Все покупки Снайпера без сброса",function()
  local s=player()
  for _,v in ipairs({{60,0,"S1"},{160,0,"S3","damage"},{360,15,"S5","damage"},
    {660,0,"S2","S4","damage","damage","crit"},{960,20,"S6","initiative","attack"},
    {1200,0,"damage","initiative","crit"}}) do
    s.B=s.B+v[1]-s.E s.E=v[1]
    local list={} for i=3,#v do table.insert(list,v[i]) end
    assert(C.buy(s,list)) eq(s.B,v[2])
  end
end)
test("Две кампании, десять загрузок, снимки до и после покупки",function()
  local s=player(160)
  local before=C.save(s)
  assert(C.buy(s,{"hp","hp"}))
  local after=C.save(s)
  for _=1,10 do
    s=C.load(after,"A") eq(S.compute(s,1000,2).hp,858) after=C.save(s)
  end
  eq(C.load(before,"A").B,160)
  local other=C.save(C.new("B"))
  eq(C.load(other,"B").met,false)
  eq(pcall(C.load,after,"B"),false)
  after.zharik_campaign.B=1 eq(pcall(C.load,after,"A"),false)
end)
test("Смерть между ударами, учёт потери, восстановление и сохранение покупок",function()
  local s,b=fighter(2)
  local v=unit(1,1) v.counter=100000
  eq(#act(s,board(v),"Z6",v).hits,1) eq(b.loss,true) eq(B.heal(b,100),0)
  eq(C.place(s,false,{}),false) eq(C.reset(s,true),false) eq(C.prepare(s,{}),false)
  local _,_,loss=W.finish(s,"b","retreat") eq(loss,true)
  b=W.start(s,f("new")) eq(b.hp,b.stats.hp) eq(s.skills.Z6,true)
  s=player(100) assert(W.start(s,f())) B.hit(s,10000,{}) eq(W.finish(s,"b","win"),14)
end)
test("Корни, сердцевина, укрытие, четыре ответа, запрет ответа и ослабление",function()
  local s,b=fighter(1)
  b.hp=1 turn(b,2) local healed=b.hp
  eq(B.turn(b,2),0) turn(b,3) eq(b.hp,healed)
  act(s,board(),"K3") eq(b.hp,healed+S.round(.12*b.stats.hp))
  eq(B.hit(s,100,{rangedCreature=true}),56)
  eq(B.hit(s,100,{indirect=true}),100)
  local ally=unit(54,1) ally.ally=true
  eq(B.hit(s,100,{ally=ally,adjacent=true}),80)
  for i,pct in ipairs({100,65,45,45}) do
    local v=unit(i,1)
    local h=B.reply(s,v)
    eq(S.round(h.hits[1].low*100/b.stats.low),pct)
    eq(B.value(b,v,"attack"),5)
    B.startTarget(b,v.id) B.endTarget(b,v.id) eq(B.value(b,v,"attack"),9)
    if i==2 then eq(B.reply(s,v),nil) end
  end
  eq(B.reply(s,unit(7,1)),nil)
  turn(b,4) local v=unit(8,1) v.forbidReply=true eq(B.reply(s,v),nil)
  eq(b.root,false) eq(B.available(s,board(),{id="K3"}),nil)
  turn(b,6) assert(act(s,board(),"K3"))
end)
test("Путь, разворот, укус, добивание, сосед и единственный крит",function()
  local s,b=fighter(2)
  local v=unit(1,3)
  local path={{q=1,r=0},{q=2,r=0}}
  local g=board(v)
  eq(B.available(s,g,{id="basic",target=v,path={{q=2,r=0}}}),nil)
  eq(B.available(s,g,{id="basic",target=v,path={path[1],g.pos,path[1],path[2]}}),nil)
  act(s,g,"Z3",v,path) eq(g.pos.q,0)
  turn(b,2) local r=act(s,g,"basic",v,path)
  eq(#r.hits,2) eq(r.hits[2].canCrit,false) eq(B.value(b,v,"defense"),6)
  eq(S.round(r.hits[1].low*100/b.stats.low),110)
  turn(b,3) v.hp=1 local x,y=unit(2,1,55),unit(3,2,65,1)
  g.units={v,x,y}
  r=act(s,g,"Z6",v) eq(r.hits[2].id,x.id) eq(b.bonus,5) eq(r.hits[2].canCrit,false)
  turn(b,4) eq(B.available(s,g,{id="Z6",target=y}),nil)
end)
test("Блокировка, дальность, дуплет, босс, заряды, снимок в бою",function()
  local s,b=fighter(3)
  local x,y=unit(1,1),unit(2,7)
  local g=board(x,y)
  eq(B.act(s,g,{id="S1",target=y}),nil) eq(b.shots,7)
  x.hp=0
  local r=act(s,g,"S5",y) eq(#r.hits,2) eq(r.hits[2].canCrit,false)
  eq(S.round(r.hits[1].high*100/b.stats.high),29)
  s=C.load(C.save(s),"A") b=s.battle eq(b.shots,5) eq(b.L,2000)
  B.turn(b,2) eq(B.act(s,g,{id="S5",target=y}),nil)
  y.boss=true
  act(s,g,"S4",y) eq(B.value(b,y,"speed"),2)
  turn(b,3) act(s,g,"S5",y)
  turn(b,4) act(s,g,"S6",y)
  turn(b,5) eq(b.shots,0) eq(B.act(s,g,{id="S1",target=y}),nil)
  y.q=1 r=act(s,g,"basic",y) eq(S.round(r.hits[1].low*100/b.stats.low),70)
end)
test("Звёздный посев, порядок целей и союзники",function()
  local s=fighter(3)
  local v,x,y,z,w=unit(1,3),unit(2,4),unit(3,3,5000,1),unit(4,2,6000),unit(5,3,8000,-1)
  w.ally=true
  local r=act(s,board(v,y,x,z,w),"S6",v)
  eq(#r.hits,3) eq(r.hits[2].id,z.id) eq(r.hits[3].id,x.id) eq(w.hp,8000)
end)
test("Магия, 7+3+3, иммунитет, отмена и фактическое лечение",function()
  local s,b=fighter(4)
  local v,x=unit(1,3),unit(2,2)
  v.magicImmune=true x.ally=true x.hp=100 x.topMissing=13
  local g=board(v,x)
  eq(B.act(s,g,{id="D6",target=v,cancel=true}),nil) eq(b.mana,13) eq(b.once.D6,nil)
  local r=act(s,g,"D6",v) eq(r.total,0) eq(r.healed,13)
  v.magicImmune=false v.magic=50
  for i=2,3 do turn(b,i) eq(act(s,g,"D1",v).total,S.round((b.stats.low+b.stats.high)*.225)) end
  eq(b.mana,0) turn(b,4) eq(B.act(s,g,{id="D2",target=x}),nil)
  s,b=fighter(4) r=act(s,board(v),"D6",v) eq(r.healed,0) assert(r.total>0)
end)
test("Оберег, истечение, максимум снижения, стылый свет",function()
  local s=player(1200)
  assert(C.buy(s,{"K1","K3","K4","D1","D3","D4","D2","D5"}))
  assert(C.prepare(s,{"D4","D5","K3"}))
  local b=W.start(s,f()) turn(b,1)
  local x,v=unit(1,1),unit(2,3)
  x.ally=true local g=board(x,v)
  act(s,g,"D5",x)
  eq(B.hit(s,100,{ally=x,indirect=true}),100) eq(B.hit(s,100,{ally=x}),65)
  eq(B.hit(s,100,{ally=x}),100)
  turn(b,2) act(s,g,"D4",v) eq(B.value(b,v,"initiative"),2)
  turn(b,3) eq(B.value(b,v,"initiative"),1) act(s,g,"D5",x)
  turn(b,4) eq(B.value(b,v,"initiative"),2) eq(B.hit(s,100,{ally=x}),100)
end)
test("Автобой выбирает добивание, лечение и защиту",function()
  local s,b=fighter(5)
  local x,y=unit(1,3,1),unit(2,2)
  y.ally=true y.hp=111
  local g=board(x,y)
  eq(A.choose(s,g).target,x) eq(b.shots,7)
  x.hp=5000 eq(A.choose(s,g).id,"D2")
  local r=act(s,g,"D2",y) eq(r.healed,S.round(b.stats.hp*.12))
  s,b=fighter(1) eq(A.choose(s,board(unit(1,1),unit(2,-1))).id,"K3")
end)
test("Тренировки изолированы, автобой завершается на каждом сценарии",function()
  local T=require("core.training")
  local s=player(1200)
  assert(C.buy(s,S.plan(5)))
  assert(C.prepare(s,R.builds[5].ready))
  for i=1,6 do
    local run=T.new(s,5000,25,i)
    local limit=12
    while not run.done and limit>0 do T.step(run) limit=limit-1 end
    eq(run.done~=nil,true)
    eq(s.battle,nil) eq(s.wins,0) eq(s.E,1200)
  end
end)
test("Отмена, минимум скорости, предел оберега, иммунитет и смерть от ответа",function()
  local s,b=fighter(3)
  local v=unit(1,3)
  v.speed=1
  act(s,board(v),"S4",v)
  eq(B.value(b,v,"speed"),1)
  s,b=fighter(5)
  local ally=unit(3,1,10000) ally.ally=true
  act(s,board(ally),"D5",ally)
  local _,saved=B.hit(s,5000,{ally=ally})
  eq(saved,S.round(b.stats.hp*.18))
  s,b=fighter(1)
  local x=unit(8,1) x.immune={attack=true}
  B.reply(s,x) eq(B.value(b,x,"attack"),9)
  s,b=fighter(2)
  x=unit(1,1) x.counter=100000
  eq(#act(s,board(x),"basic",x).hits,1)
  eq(B.turn(b,2),0)
end)
test("Масштабирование С1 для ответов и активных ударов, накопление З5",function()
  local s=player(1200)
  assert(C.buy(s,{"S1","Z1","Z2","Z3","Z4","Z5","Z6","K1","K2"}))
  local b=W.start(s,f())
  turn(b,1)
  local v=unit(1,1,1)
  local x=unit(2,1,5000,-1)
  local r=act(s,board(v,x),"Z6",v)
  eq(S.round(r.hits[1].low*1000/b.stats.low),595)
  eq(S.round(r.hits[2].low*1000/b.stats.low),595)
  eq(S.round(B.reply(s,x).hits[1].low*1000/b.stats.low),735)
  for i=2,6 do
    turn(b,i)
    local target=unit(i+50,1,1)
    target.original=i~=2
    act(s,board(target),"basic",target)
    eq(b.bonus,math.min(15,5*(i-1)))
  end
end)
local F,M=require("core.forge"),require("core.menu")
local function solo(E,gold)
  local s=F.init(C.new("solo"))
  s.solo.earned,s.solo.gold=gold or 0,gold or 0
  s.E,s.B=E or 60,E or 60
  return s
end
local function duel(s,id)
  local info=f(id) info.army={R.unit} info.gold=200
  local b=assert(W.start(s,info))
  turn(b,1)
  return b
end
test("Соло · в строю строго один Тыквик",function()
  local s=solo()
  eq(C.place(s,false,{}),false) eq(s.slot,1)
  local info=f() info.army={R.unit,R.unit}
  eq(W.start(s,info),nil) info.army={}
  eq(W.start(s,info),nil) info.army={{id=R.unit.id,count=2}}
  eq(W.start(s,info),nil)
  local b=duel(s)
  local friend=unit(4,1) friend.ally=true
  eq(B.available(s,board(friend),{id="storm"}),nil)
  eq(b.stats.hp,2511)
  eq(W.finish(s,b.id,"win"),14) eq(s.solo.gold,200)
  eq(W.finish(s,b.id,"win"),0) eq(s.solo.gold,200)
  eq(W.start(s,info),nil)
end)
test("Соло · награда, поражение, отступление и потолок опыта",function()
  local s=solo(1200)
  local b=duel(s,"lose") B.hit(s,50000,{})
  eq(W.finish(s,b.id,"win"),0) eq(s.solo.gold,0)
  b=duel(s,"flee") eq(W.finish(s,b.id,"retreat"),0)
  eq(s.solo.gold,0)
  b=duel(s,"cap") eq(W.finish(s,b.id,"win"),0)
  eq(s.solo.gold,200) eq(s.wins,1)
  local opts=f("trial") opts.army={R.unit} opts.gold=700 opts.training=true
  assert(W.start(s,opts)) W.finish(s,"trial","win") eq(s.solo.gold,200)
end)
test("Соло · кузница, проверка цен и независимость кошельков",function()
  local s=solo(60,149)
  eq(F.buy(s,"storm",0),false) eq(s.solo.gold,149)
  s=solo(60,150)
  assert(F.buy(s,"storm",0)) eq(s.solo.gold,0) eq(s.B,60)
  eq(F.buy(s,"storm",0),false)
  assert(C.buy(s,{"S1"})) eq(s.B,0)
  assert(C.reset(s,true)) eq(s.solo.gold,0) eq(s.solo.ranks.storm,1)
  local after=C.load(C.save(s),"solo")
  eq(after.solo.earned,150) eq(after.B,60)
  after.solo.gold=20 eq(pcall(C.check,after),false)
  s=solo(60,1500)
  eq(F.buy(s,"autumn",0),false)
  duel(s) eq(F.buy(s,"storm",0),false)
  eq(F.buy(player(),"storm",0),false)
end)
test("Соло · буря поражает врагов в радиусе, сбор урожая лечит",function()
  local s=solo(160,330)
  assert(F.buy(s,"storm",0)) assert(F.buy(s,"harvest",0))
  local b=duel(s) b.hp=500
  local v,x,y,z=unit(1,1,1),unit(2,5),unit(3,6),unit(4,2)
  z.magicImmune=true
  local g=board(v,x,y,z)
  local r=act(s,g,"storm")
  eq(#r.hits,3) eq(r.hits[1].canCrit,false)
  eq(r.hits[2].dealt,S.round((b.stats.low+b.stats.high)*.425))
  eq(y.hp,5000) eq(z.hp,5000) eq(b.hp,500+S.round(b.stats.hp*.04))
  turn(b,3) eq(B.available(s,g,{id="storm"}),nil)
  turn(b,4) assert(B.available(s,g,{id="storm"}))
end)
test("Соло · Вторая осень и самоисцеление действуют без союзников",function()
  local s=solo(1200,800)
  assert(F.buy(s,"autumn",0))
  assert(C.buy(s,S.plan(4)))
  assert(C.prepare(s,{"D2","D5","D6"}))
  local b=duel(s)
  local v=unit(1,2) local g=board(v)
  eq(B.available(s,g,{id="D2"}),nil)
  B.hit(s,99999,{}) eq(b.hp,S.round(.15*b.stats.hp)) eq(b.loss,false)
  eq(act(s,g,"D2").healed,S.round(.12*b.stats.hp))
  turn(b,2) act(s,g,"D5") eq(B.hit(s,100,{}),65)
  eq(B.hit(s,100,{}),100)
  s=C.load(C.save(s),"solo") eq(s.battle.once.autumn,true)
  B.hit(s,99999,{}) eq(s.battle.hp,0) eq(s.battle.loss,true)
  s=solo(1200) assert(C.buy(s,S.plan(4))) assert(C.prepare(s,{"D6"}))
  b=duel(s) b.hp=300
  eq(act(s,g,"D6",v).healed,S.round(.15*b.stats.hp))
end)
test("Соло · шесть походов, начисление только по итогам и защита от дубля",function()
  for i=1,6 do
    local x={mode="solo",action="trial",L=5000,level=25,kind=i,cart={}}
    local m=M.request(x)
    for _,v in ipairs(m.trial.units) do eq(v.ally,nil) end
    eq(m.save.zharik_campaign.solo.gold,0)
    local expected=m.events[i]
    for _=1,12 do
      x.step,x.run,x.save=true,m.run,m.save
      m=M.request(x)
      if m.run.done then break end
    end
    eq(m.run.win,true)
    local s=m.save.zharik_campaign
    eq(s.E,60+expected.experience) eq(s.solo.gold,expected.gold) eq(s.wins,1)
    x.run,x.save=m.run,m.save
    local copy=M.request(x).save.zharik_campaign
    eq(copy.wins,1) eq(copy.solo.gold,expected.gold)
    x.action="win"
    eq(M.request(x).ok,false)
  end
end)
test("Соло · сложный бой даёт больше золота при победе, смерть обнуляет добычу",function()
  for _,kind in ipairs({1,6}) do
    local x={mode="solo",action="trial",L=5000,level=25,kind=kind,cart={},hard=true}
    local m=M.request(x)
    for _=1,12 do
      x.step,x.run,x.save=true,m.run,m.save
      m=M.request(x)
      if m.run.done then break end
    end
    local s=m.save.zharik_campaign
    eq(s.E,kind==1 and 70 or 60)
    eq(s.solo.gold,kind==1 and 203 or 0)
    eq(s.wins,kind==1 and 1 or 0)
  end
end)
print(("Всего %d групп, %d сравнений"):format(groups,checks))
