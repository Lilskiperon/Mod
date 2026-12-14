-- Lua 5.1+. UTF-8. Percentages are expressed in percentage points.
local R = {
  schema=1, cap=1200, gift=60, catchup=15, lateCap=660, resetWait=10, slots=3,
  thresholds={60,160,360,660,960}, tierNames={"Росток","Побег","Цветение","Золотая корка","Северное сияние"},
  roman={"I","II","III","IV","V"}, rewards={{35,3},{70,7},{120,10},{180,14},{math.huge,18}},
  boss=25, fallback=10, base={hp=35, hpRate=680, low=3,lowRate=75,high=5,highRate=105,
    attack=9,defense=8,levelRate=80,levelCap=31,speed=3,initiative=4,crit=5,poison=15,fire=-15},
  heart={threshold=35,heal=8}, minDirect=50, far=50, healAI=70,
  unit={id="zharik_spirit",count=1,level=4,leadership=1,ground=true,cells=1,race="neutral",
        moraleAura=false,clone=false,sacrifice=false,resurrect=false,sell=false,split=false},
  item={id="zharik_seed",title="Семечко Фрейи",equip=false,sell=false,donate=false},
  quotes={"Не тряси мешок, я тут корни пускаю!","А ну покажи, кто там шуршит громче меня?",
    "Да, цвету. Нет, в вазу не полезу.","Корка крепкая. Теперь бы ещё сапоги по размеру.",
    "Гляди, викинг, у меня под рёбрами целое северное небо!"},
  meeting="Кто шуршит в мешке?",
  story="Из мешка с провизией доносится сердитое сопение. Между репами сидит крохотный дух в чашечке из тыквенной корки. На голове у него ветвистые рожки, а под рёбрами тлеет янтарное семечко.\n— Ещё раз положишь меня к овощам, викинг, и сам будешь чистить картошку!",
  branches={"Хранитель корней","Янтарный зверь","Сеятель","Дух зимнего сада"},
  codes={"K","Z","S","D"}, letters={"К","З","С","Д"}, stats={}, talents={}, stock={}, order={}
}

local function stat(id,name,step,costs,tiers,unit)
  R.stats[#R.stats+1]=id
  R.stock[id]={id=id,name=name,step=step,costs=costs,tiers=tiers or {1,2,3,4,5},unit=unit or ""}
end
stat("hp","Мякоть",10,{20,35,55,80,110},nil,"% здоровья")
stat("damage","Шипы",8,{25,40,60,85,115},nil,"% урона")
stat("attack","Напор",3,{15,25,40,60,85})
stat("defense","Плотная корка",3,{15,25,40,60,85})
stat("speed","Прыть",1,{65,125},{2,4})
stat("initiative","Ранний всход",1,{45,85},{2,4})
stat("crit","Острые семечки",5,{35,60,95},{2,3,5}," п. п.")
stat("physical","Смола",5,{40,70,110},{2,3,5}," п. п.")
stat("fire","Иней",10,{20,35,55},{1,2,3}," п. п.")
stat("magic","Оберег",8,{30,55,90},{2,3,5}," п. п.")
local function talent(id,name,cost,requires,data,description)
  local rank=tonumber(id:sub(2))
  data.id, data.name, data.cost, data.requires=id,name,cost,requires
  data.tier=({1,2,2,3,3,4})[rank]
  data.ultimate=rank==6
  data.text=description:gsub("{(%w+)}",function(k) return tostring(assert(data[k],k)) end)
  if data.cd then data.text=data.text.." Повтор через "..data.cd.." раунда." end
  if data.ultimate then data.text=data.text.." Один раз за бой. Закрывает другие высшие таланты." end
  R.talents[id]=data
  R.order[#R.order+1]=id
end
talent("K1","Щит из листьев",40,{}, {block=20},"−{block}% прямого урона от выстрелов существ.")
talent("K2","Колючая лоза",65,{"K1"},{hit=65},"Второй ответ в раунде с силой {hit}%.")
talent("K3","Пустить корни",70,{"K1"},{active=true,cd=3,block=30},"До своего следующего хода нельзя двигаться. Прямой урон снижен на {block}%.")
talent("K4","Укрытие",95,{"K3"},{block=20},"Под корнями соседи-союзники получают на {block}% меньше прямого урона.")
talent("K5","Трещины в коре",90,{"K2"},{down=4},"После ответа −{down} к атаке цели до конца её следующего хода.")
talent("K6","Живая изгородь",220,{"K4","K5"},{heal=12,limit=4,hit=45},"Корни лечат на {heal}% и дают до {limit} ответов в раунд. С третьего по {hit}% новым нападающим.")
talent("Z1","Разбег",40,{}, {step=5,cap=15},"Обычная атака получает +{step}% за клетку пути, до +{cap}%.")
talent("Z2","Хруст",70,{"Z1"},{down=4},"Первый обычный удар в свой ход снижает защиту на {down} на следующий ход цели.")
talent("Z3","Отскок",75,{"Z1"},{active=true,hit=90,cd=2},"Удар на {hit}% и возврат после возможного ответа.")
talent("Z4","Второй укус",135,{"Z2"},{hit=35},"После атаки и ответа ещё {hit}% без крита и ответа, если оба живы и рядом.")
talent("Z5","Запах победы",85,{"Z3"},{step=5,cap=15},"За первый в раунде добитый исходный отряд +{step}% к ближнему урону со следующего действия, до +{cap}%.")
talent("Z6","Полная луна",220,{"Z4","Z5"},{active=true,hit=85},"Два удара по {hit}% с ответом между ними. При гибели цели второй удар достаётся слабейшему соседу.")
talent("S1","Плевок семечкой",60,{}, {hit=85,shots=4,range=4,melee=70},"Выстрел на {hit}%, запас {shots}, дальность {range}. Все ближние удары и ответы на {melee}%.")
talent("S2","Сухой запас",45,{"S1"},{shots=3},"Ещё {shots} выстрела за бой.")
talent("S3","Меткий глаз",75,{"S1"},{range=6},"Оптимальная дальность увеличена до {range}.")
talent("S4","Цепкие всходы",90,{"S2"},{active=true,ammo=1,hit=75,down=1,cd=3},"За {ammo} заряд удар на {hit}%, −{down} к скорости на следующий ход.")
talent("S5","Дуплет",145,{"S3"},{active=true,ammo=2,hit=58,cd=2},"За {ammo} заряда два попадания по {hit}%.")
talent("S6","Звёздный посев",220,{"S4","S5"},{active=true,ammo=2,hit=100,splash=35,limit=2},"За {ammo} заряда удар на {hit}% и по {splash}% до {limit} самых крепких врагов рядом с целью.")
talent("D1","Светлячок",50,{}, {active=true,action="Искра",pool=8,mana=3,hit=90,range=5},"Запас маны {pool}. Искра за {mana} маны бьёт магией на {hit}% среднего урона. Радиус {range}.")
talent("D2","Роса",70,{"D1"},{active=true,mana=4,heal=12,range=4,cd=2},"За {mana} маны лечит союзника на {heal}% здоровья Жарика. Радиус {range}.")
talent("D3","Полая ветвь",60,{"D1"},{pool=5},"Ещё {pool} маны за бой.")
talent("D4","Стылый свет",100,{"D3"},{active=true,mana=5,hit=70,down=2,range=5,cd=3},"За {mana} маны удар на {hit}% магией, −{down} инициативы в следующем раунде. Радиус {range}.")
talent("D5","Садовый оберег",95,{"D2"},{active=true,mana=4,block=35,cap=18,range=4,cd=2},"За {mana} маны блокирует {block}% следующего прямого урона, до {cap}% здоровья Жарика. Радиус {range}, до своего хода.")
talent("D6","Полярная ночь",220,{"D4","D5"},{active=true,mana=7,hit=130,heal=15,range=5},"За {mana} маны удар на {hit}% магией в радиусе {range} и лечение самого раненого союзника на {heal}% здоровья Жарика.")
R.builds={
  {name="Неприступный",branch="K",ranks={hp=5,defense=4,physical=2,fire=2,attack=1},ready={"K3"}},
  {name="Разоритель",branch="Z",ranks={damage=5,attack=3,speed=1,initiative=1,defense=1,crit=1},ready={"Z3","Z6"}},
  {name="Снайпер",branch="S",ranks={damage=5,initiative=2,crit=2,attack=1},ready={"S5","S4","S6"}},
  {name="Хранитель огня",branch="D",ranks={damage=5,hp=4,magic=1,initiative=1,defense=1},ready={"D1","D2","D6"}},
  {name="Стрелок-лекарь",skills={"S1","S2","S3","S5","D1","D2","D3","D5"},ranks={damage=5,hp=4,speed=1,fire=1},ready={"S5","D2","D5"}}
}
-- Solo balance is separate from the original companion profile.
R.solo={
  hp=180,damage=165,storm=70,radius=5,cd=3,hardBonus=35,
  events={
    {power=5,gold=150,strength=.92},{power=7,gold=190,strength=1.05},
    {power=7,gold=205,strength=1.12},{power=7,gold=220,strength=1.17},
    {power=10,gold=270,strength=1.28},{power=12,gold=400,strength=1.4}
  },
  order={"storm","harvest","bark","fang","autumn"},
  items={
    storm={name="Янтарная буря",text="Урон бури всем врагам в радиусе пяти клеток",step=15,prices={150,420,950},tiers={1,2,3}},
    harvest={name="Сбор урожая",text="Лечение за каждый уничтоженный исходный отряд, от максимума здоровья",step=4,prices={180,500,1100},tiers={1,2,4}},
    bark={name="Медовая броня",text="Дополнительное здоровье",step=10,prices={200,540,1200},tiers={1,2,4}},
    fang={name="Колючая плеть",text="Дополнительный базовый урон",step=8,prices={250,620,1300},tiers={1,3,5}},
    autumn={name="Вторая осень",text="Один раз за бой вместо смертельного удара остаётся доля здоровья",step=15,prices={800,1700},tiers={2,4}}
  },
  support={
    K4={name="Зимняя кора",text="Под корнями дополнительно снижает прямой урон по Тыквику на 20%. Общий предел защиты 50%."},
    D2={name="Медовая роса",text="За 4 маны лечит Тыквика на 12% здоровья. Повтор через 2 раунда."},
    D5={name="Оберег осени",text="За 4 маны блокирует 35% следующего прямого урона по Тыквику, до 18% его здоровья. Действует до своего хода. Повтор через 2 раунда."},
    D6={name="Полярная ночь",text="За 7 маны наносит 130% среднего урона магией в радиусе 5 и лечит Тыквика на 15% здоровья. Один раз за бой. Закрывает другие высшие таланты."}
  }
}
function R.rewardForPower(power,L)
  for _,row in ipairs(R.rewards) do if power*100.0<row[1]*5.0*L then return row[2] end end
end
function R.soloBonus(s,id)
  return (s.solo and s.solo.ranks[id] or 0)*R.solo.items[id].step
end
return R
