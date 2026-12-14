import {call} from './bridge.js';
import {show,play} from './viewer.js';
const $=s=>document.querySelector(s), html=(sel,value)=>$(sel).innerHTML=value;
const roman=['','I','II','III','IV','V'];
const tabs=['Таланты','Параметры','Подготовка','Сборки','Опыт','Бой'];
const titles=['Росток','Цветение','Северное сияние'];
const icon=[
  'M16 2L5 7V15Q5 24 16 30Q27 24 27 15V7ZM16 25V10M16 18L10 12M16 21L23 14M12 9L16 6L20 9',
  'M3 5L12 10L20 10L29 5L27 17L16 30L5 17ZM4 6L12 17L7 15M28 6L20 17L25 15M12 22L16 26L20 22L16 21ZM16 3V7',
  'M16 29V16M16 22Q1 23 3 9Q16 10 16 22ZM16 17Q15 4 29 3Q29 19 16 17ZM16 17L24 9M9 15L16 22M8 29H24',
  'M16 1V31M3 8L29 24M3 24L29 8M11 5L16 10L21 5M11 27L16 22L21 27M4 13L11 13L10 6M28 19L21 19L22 26M4 19H11L10 26M28 13H21L22 6'
].map(d=>'<svg class="icon" aria-hidden="true" viewBox="0 0 32 32" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" fill="none"><path d="'+d+'"/></svg>');
function grove(){
  let seed=73;
  const rand=()=>((seed=seed*16807%2147483647)/2147483647);
  let lines='<g fill="none" stroke="#f8d281" stroke-width=".8" opacity=".6"><circle cx="250" cy="266" r="180"/><circle cx="250" cy="266" r="185" stroke-dasharray="1 6"/><circle cx="250" cy="266" r="158" opacity=".38"/>';
  for(let i=0;i<24;i++) lines+='<path transform="rotate('+15*i+' 250 266)" d="M250 74l4 12-4 12-4-12Z" fill="'+(i%3?'#16504e':'#f4cb70')+'"/>';
  lines+='</g>';
  for(let i=0;i<92;i++){
    let x=rand()*500,y=rand()*423;
    lines+='<path transform="translate('+x+' '+y+') scale('+(rand()+.12)+')" d="M0 -4L.8 -.8 3 0 .8 .8 0 4 -.8 .8 -3 0 -.8 -.8Z" fill="#ffdb88" opacity="'+(rand()*.65+.16)+'"/>';
  }
  for(let j=0;j<3;j++){
    const color=['#1b4e4b','#10393a','#0b292c'][j];
    for(let i=0;i<35;i++){
      const x=rand()*500,h=(50+260*Math.pow(Math.abs(x-250)/250,2))*(rand()*.7+.65)-j*17;
      lines+='<path transform="translate('+x+' 497) scale('+h/105+')" fill="'+color+'" d="M0 -109L-8 -81 -4 -82 -14 -61 -8 -63 -21 -34 -13 -36 -28 0H28L13 -36 21 -34 8 -63 14 -61 4 -82 8 -81Z"/>';
    }
  }
  html('#grove',lines+'<ellipse cx="250" cy="453" rx="190" ry="23" fill="#0c2827" stroke="#d7bb78" opacity=".42"/>');
}
grove();
const button=(text,action,cls='',off=false)=>'<button data-cmd="'+action+'" class="'+cls+'" '+(off?'disabled':'')+'>'+text+'</button>';
const row=(text,body)=>'<div class="row"><div>'+text+'</div>'+body+'</div>';
const strong=t=>'<strong>'+t+'</strong>';
const integer=(sel,max=999999)=>Math.max(1,Math.min(max,Math.floor(Number($(sel).value)||1)));
const escape=s=>String(s).replace(/[&<>"']/g,ch=>'&#'+ch.charCodeAt(0)+';');
let hard=false;
let mode='solo',save,model,cart=[],page=5,branch=0,manual,form,timer,confirmAction,taken=0,power=15000,boss=false;
const storageKey=()=> 'zharik_demo_v1_'+mode;
function load(){
  try{
    const data=JSON.parse(localStorage.getItem(storageKey()));
    if(data?.hero){
      $('#L').value=data.hero.L;
      $('#level').value=data.hero.level;
      return data.save;
    }
    return data;
  }catch{return null;}
}
function toast(text){
  if(!text)return;
  clearTimeout(timer);
  $('#toast').textContent=text;
  $('#toast').hidden=false;
  timer=setTimeout(()=>$('#toast').hidden=true,3300);
}
function modal(title,text,yes,fn,no='Отмена',extra=''){
  html('#modal','<h3>'+title+'</h3><p>'+escape(text)+'</p>'+extra+'<div class="actions">'+button(no,'cancel')+button(yes,'confirm','primary')+'</div>');
  confirmAction=fn;
  $('#modal').showModal();
}
function update(action='view',extra={}){
  const payload={mode,save,hard,action,L:integer('#L'),level:integer('#level',99),cart,taken,power,boss,...extra};
  try{model=call(payload);}
  catch(error){
    if(!save)throw error;
    console.warn(error);
    toast('Ошибка чтения данных. Открыта временная сессия.');
    model=call({...payload,save:null,action:'view',cart:[]});
    cart=[];persist=false;
  }
  if(action!=='view'&&model.ok)cart=[];
  if(!model.ok&&action==='view')cart=[];
  save=model.save;
  if(persist)try{localStorage.setItem(storageKey(),JSON.stringify({save,hero:{L:payload.L,level:payload.level}}));}
  catch{$('#status').textContent='Хранение отключено · данные только на время сеанса';}
  if(model.dialog){
    const d=model.dialog;
    $('#modal').close();
    const late=mode==='legacy'?'<label class="line"><input id="late" type="checkbox">Догнать кампанию · '+d.late+' опыта вместо '+d.gift+'</label>':'';
    html('#modal','<small style="color:#80501f">Первая победа · '+d.gift+' опыта</small><h3>'+d.title+'</h3><p>'+escape(d.text)+'</p>'+late+
      '<label class="line" style="margin:15px 0"><input type="checkbox" id="full">Все пять мест заняты</label><div class="actions">'+button('Пока побудь в мешке','meet-no')+button('Покажи, на что способен','meet-yes','primary')+'</div>');
    $('#modal').showModal();
    return;
  }
  render();
  toast(model.msg);
}
function skills(list){
  return Array.from(list,id=>{const t=model.skills.find(v=>v.id===id);return t?.action||t?.name;}).join(' · ')||'Нет подготовленных действий';
}
const strengthLabels=['Первые шаги','Быстрый натиск','Дальний бой','Магический урон','Три противника','Испытание'];
const scenarioNotes=['Два пеших отряда. Первый уже рядом.','Два всадника начинают бой вплотную.','Стрелки в четырёх и пяти клетках.','Два мага наносят урон на расстоянии.','Стража, лучники и маги атакуют вместе.','Босс сопротивляется магии и ослаблениям.'];
function gold(n){return '<span class="coins"><i aria-hidden="true"></i>'+n+' зол.</span>';}
function forgeView(m,s){
  const cards=m.forge.map(o=>{
    const base=o.id==='storm'?m.storm-o.current:0;
    const value=(base+o.current)+'%'+(o.price?' → '+(base+o.next)+'%':'');
    return '<div class="row upgrade"><div><h4>'+o.name+' · '+o.rank+'/'+o.max+'</h4><p>'+o.description+'</p><strong>'+value+'</strong></div><div class="price">'+(o.price?button(gold(o.price),'smith-'+o.id,'',!o.ok||cart.length):'')+'<span>'+(o.why||'Ярус '+roman[o.tier])+'</span></div></div>';
  }).join('');
  return '<div class="head"><h3>Кузница урожая</h3>'+gold(s.solo.gold)+'</div><p class="explain">Золота заработано — '+s.solo.earned+'. Побед — '+s.wins+'. Улучшения кузницы сохраняются при сбросе талантов. '+(cart.length?'Сначала завершите покупки за опыт.':'')+'</p>'+
    cards+'<details><summary>Журнал похода и развитие</summary><p>Пороги ярусов — '+m.progress.join(', ')+' опыта. Израсходованный опыт учитывается. На пределе золото продолжает поступать.</p><ul>'+Array.from(s.log).slice(-8).reverse().map(line=>'<li>'+escape(line)+'</li>').join('')+'</ul></details>'+button('Начать этот режим заново','restart','aux');
}
function expedition(m){
  const t=m.trial;
  if(!t){
    return '<div class="head"><h3>Один в поле</h3><label class="line"><input type="checkbox" id="hard" '+(hard?'checked':'')+'>Сложный бой</label></div>'+
      '<p class="explain">Тыквик — вся ваша армия. Побеждайте, чтобы изучать таланты за опыт и усиливать Тыквика за золото в кузнице.'+(hard?' <strong>Здоровье и урон врагов, а также добыча золота увеличены на '+m.hardBonus+'%.</strong>':'')+'</p>'+
      '<div class="ability"><div class="sigil">'+icon[2]+'</div><div><h4>Янтарная буря</h4><p>Удар по всем врагам в радиусе '+m.stormRadius+' клеток на '+m.storm+'% среднего урона магией. Без маны, раз в '+m.stormCd+' раунда.</p></div></div>'+
      '<div class="grid encounters">'+m.scenarios.map((name,i)=>{
        const prize=m.events[i];
        return '<section class="tile"><div class="kicker">'+strengthLabels[i]+'</div><h4>'+name+'</h4><p>'+scenarioNotes[i]+'</p><div class="price"><span>+'+prize.experience+' опыта · '+gold(prize.gold)+'</span>'+button('В бой','start-'+(i+1),'primary',cart.length)+'</div></section>';
      }).join('')+'</div>'+(cart.length?'<p class="explain">Сначала подтвердите или отмените покупки.</p>':'');
  }
  const opts=Array.from(t.options);
  const buttons=i=>opts.map((o,j)=>o.index===i?button(o.label,'step-'+(j+1),o.id==='storm'?'primary':''):'').join('');
  const meter=(hp,max)=>'<meter class="health" min="0" max="'+max+'" value="'+hp+'"></meter>';
  const enemy=(u,i)=>row('<strong>'+(i+1)+'. '+u.name+'</strong><p>'+(u.hp?u.hp+' / '+u.max+' · Дистанция '+u.distance:'Побеждён')+'</p>'+meter(u.hp,u.max),'<div class="actions">'+buttons(i+1)+'</div>');
  const prize=m.events[m.run.kind-1];
  return '<div class="head"><h3>'+(t.done||'Раунд '+t.round)+'</h3>'+button(t.done?'К противникам':'Отступить','stop')+'</div>'+
    '<p class="explain">'+m.scenarios[m.run.kind-1]+' · Урон '+t.total+' · Лечение '+t.healed+' · Защита '+t.blocked+'</p>'+
    '<div class="row chosen"><div><h4>Тыквик</h4><p>'+t.hp+' / '+m.stats.hp+' здоровья</p>'+meter(t.hp,m.stats.hp)+'<p>Мана '+t.mana+' · Выстрелы '+t.shots+'</p></div><div class="actions">'+buttons(0)+(t.done?'':button('Автоход','auto'))+'</div></div>'+
    (!t.done&&t.stormWait?'<p class="muted">Янтарная буря будет готова в раунде '+(t.round+t.stormWait)+'.</p>':'')+
    t.units.map(enemy).join('')+'<p class="explain">'+t.last+'</p>'+
    (t.done?'<div class="ability"><div><h4>'+m.run.reward+'</h4><p>Улучшения сохраняются между боями.</p></div></div><div class="actions">'+button('Таланты','tab-0')+button('В кузницу','tab-4','primary')+'</div>':
      '<p class="muted">За победу здесь дают '+prize.experience+' опыта и '+prize.gold+' золота. Выберите действие рядом с целью или нажмите «Автоход». Отступление завершит бой без награды.</p>');
}

function trialView(){
  const m=model,t=m.trial;
  if(!t){
    return '<h3>Пробный бой</h3><p class="explain">Проверьте сборку на учебных противниках. Каждое действие занимает один раунд. Враги ходят следом. Опыт и потери в кампании не меняются.</p>'+
      '<div class="grid">'+m.scenarios.map((name,i)=>'<section class="tile"><h4>'+name+'</h4><p>'+['Два отряда пехоты. Первый уже рядом.','Два противника вплотную. Проверьте ответы.','Два отряда с дальней атакой.','Магический урон с расстояния.','Ближний бой, стрельба и магия.','Один сильный противник с защитой от ослаблений.'][i]+'</p>'+button('Начать','start-'+(i+1),'primary',cart.length||!m.save.zharik_campaign.slot)+'</section>').join('')+'</div><p class="explain">'+(cart.length?'Сначала завершите покупки.':!m.save.zharik_campaign.slot?'Сначала возьмите Жарика в отряд.':'Используется средний урон. Характеристики противников условные.')+'</p>';
  }
  const opts=Array.from(t.options);
  const buttons=i=>opts.map((o,j)=>o.index===i?button(o.label,'step-'+(j+1)):'').join('');
  return '<div class="head"><h3>'+(t.done||'Раунд '+t.round)+'</h3>'+button('Закончить','stop')+'</div><p class="explain">'+m.scenarios[m.run.kind-1]+' · Урон за бой '+t.total+' · Лечение '+t.healed+' · Защита '+t.blocked+'</p>'+
    '<div class="row chosen"><div><h4>Жарик · '+t.hp+' здоровья</h4><p>Мана '+t.mana+' · Выстрелы '+t.shots+'</p></div><div class="actions">'+buttons(0)+(t.done?'':button('Автоход','auto','primary'))+'</div></div>'+
    t.units.map((u,i)=>row('<strong>'+(u.ally?'':(i+1)+'. ')+u.name+'</strong><p>'+(u.hp?u.hp+' / '+u.max+' здоровья · Дистанция '+u.distance:'Выбыл')+'</p>','<div class="actions">'+buttons(i+1)+'</div>')).join('')+
    '<p class="explain">'+t.last+'</p><p class="muted">Автоход сближает духа с врагом, если нет доступных действий. Смена раздела завершит тренировку.</p>';
}

function render(){
  const m=model,s=save.zharik_campaign,p=m.preview,v=m.stats,t=m.tier;
  const stage=t===5?5:t>=3?3:1;
  form=manual||stage;
  show(form);
  for(const id of ['#L','#level','#mode','#slot'])$(id).disabled=!!m.trial;
  html('#tier','Ярус '+roman[t]+' · '+m.title);
  const solo=mode==='solo';
  html('.hero h2',solo?'Тыквик':'Жарик');
  html('.brand small',solo?'Одиночный поход':'Мастерская спутника');
  $('#poster').alt=solo?'Тыквик':'Жарик';
  $('#slot').disabled=solo||!!m.trial;
  $('#slot').classList.toggle('solo',solo);
  html('#slot',solo?'Единственный боец · 1 из 1':s.slot?'В отряде · Вернуть в семечко':'В семечке · Взять в отряд');
  html('#forms',[1,3,5].map(i=>button(roman[i],'form-'+i,form===i?'on':'')).join(''));
  $('#forms').title='Облик для просмотра — '+titles[(form-1)/2];
  const stat=(label,key,end='')=>'<span>'+label+'<b class="'+(v[key]!==m.before[key]?'boost':'')+'">'+v[key]+end+'</b></span>';
  html('#numbers',stat('Здоровье','hp')+stat('Урон','low','–'+v.high)+stat('Атака','attack')+stat('Защита','defense')+stat('Инициатива','initiative')+stat('Скорость','speed'));
  html('#ranges',m.ranges||'');
  html('#prepared','Подготовлено '+(p.ready.length||0)+' / '+m.slots+'<p>'+skills(p.ready)+'</p>');
  html('#wallet','<div><div class="kicker">Свободно</div><h3>'+p.B+' <span style="font-size:15px">опыта</span></h3></div><div class="track"><div class="summary"><strong>Всего '+p.E+' / '+m.cap+'</strong><span>'+(p.E===m.cap?'Предел':(m.next-p.E)+' до '+(roman[t+1]||'предела'))+'</span></div><meter value="'+p.E+'" max="'+m.cap+'"></meter></div>');
  if(solo)$('#wallet').insertAdjacentHTML('beforeend',gold(s.solo.gold));
  const order=solo?[5,0,1,2,4,3]:[0,1,2,3,4,5];
  html('#nav',order.map(i=>button((solo&&({4:'Кузница',5:'Поход'})[i])||tabs[i],'tab-'+i,page===i?'on':'',solo&&m.trial&&!m.trial.done)).join(''));
  const purchase=(item,owned=false)=>{
    const o=item.offer;
    if(owned)return '<div class="price">'+strong(s.skills[item.id]?'Изучено':'В корзине')+'</div>';
    return '<div class="price"><span>'+(o.ok?'Ярус '+roman[o.tier]:o.why)+'</span>'+(o.price?button('+ '+o.price+' опыта','add-'+item.id,o.ok?'primary':'',!o.ok):'')+'</div>';
  };
  if(page===0){
    html('#page','<div id="branches">'+m.branches.map((name,i)=>button(icon[i]+name,'branch-'+i,i===branch?'on':'')).join('')+'</div><div class="grid">'+
      m.skills.slice(branch*6,branch*6+6).map(t=>'<section class="tile '+(p.skills[t.id]?'chosen':'')+'"><div class="head"><h4>'+t.name+'</h4><b>'+t.code+' · '+roman[t.tier]+'</b></div><p>'+t.text+'</p>'+purchase(t,p.skills[t.id])+'</section>').join('')+'</div>');
  }else if(page===1){
    html('#page','<h3>Характеристики</h3><p class="explain">Значения с учётом корзины. Зелёным показан следующий ранг.</p>'+
      m.rows.map(r=>'<div class="row"><div><strong>'+r.name+' · '+r.rank+'/'+r.max+'</strong><p>За ранг +'+r.step+'</p></div><span>'+r.current+(r.after?' → <u>'+r.after+'</u>':'')+'</span>'+purchase(r)+'</div>').join('')+
      '<p class="explain">Яд '+v.poison+'% · Мана '+v.mana+' · Выстрелы '+v.shots+' · Дальность '+v.range+'</p>');
  }else if(page===2){
    html('#page','<h3>Подготовка к бою</h3><p class="explain">Выберите до трёх действий. Базовые атаки и пассивные свойства не занимают мест. '+(cart.length?'Сначала подтвердите покупки.':'')+'</p>'+
      m.skills.filter(t=>t.active).map(t=>{
        const ready=Array.from(s.ready).includes(t.id);
        return row(strong(t.action||t.name)+'<p>'+t.text+'</p>',button(ready?'Снять':s.skills[t.id]?'Выбрать':'Не изучено','ready-'+t.id,ready?'primary':'',cart.length||!s.skills[t.id]||(!ready&&s.ready.length>=m.slots)));
      }).join(''));
  }else if(page===3){
    html('#page','<h3>Сменить сборку</h3><p class="explain">'+(mode==='sandbox'?'В песочнице сборку можно заменить целиком. В кампании для этого понадобится сброс.':'Указана полная стоимость с учётом всех рангов. Сначала сбросьте текущие покупки.')+'</p>'+
      m.builds.map((b,i)=>row('<h4>'+b.name+'</h4><p>'+b.cost+' опыта · '+b.stats.hp+' здоровья · '+b.stats.low+'–'+b.stats.high+' урона</p><p>'+skills(b.ready)+'</p><details><summary>Состав</summary>'+m.skills.filter(t=>b.skills[t.id]).map(t=>t.name).concat(m.rows.filter(r=>b.ranks[r.id]).map(r=>r.name+' '+roman[b.ranks[r.id]])).join(', ')+'</details>',
        button('Применить','preset-'+(i+1),'primary',cart.length||(mode!=='sandbox'&&(b.cost>s.B||s.E!==s.B))))).join('')+
        '<div class="row"><div>'+strong('Полный сброс')+'<p>Возврат '+(s.E-s.B)+' опыта. '+(m.wait?'Осталось побед — '+m.wait:'Следующий сброс через '+m.resetWait+' побед.')+'</p></div>'+button('Сбросить','reset','',m.wait||s.B===s.E||cart.length)+'</div>');
  }else if(page===5){
    html('#page',solo?expedition(m):trialView());
    if($('#hard'))$('#hard').onchange=e=>{hard=e.target.checked;update();};
  }else if(solo&&page===4){
    html('#page',forgeView(m,s));
  }else{
    html('#page','<h3>Как растёт Жарик</h3><p class="explain"><em>«'+m.quote+'»</em></p><p class="explain">Зачётных побед — '+s.wins+'. В строю Жарик получает всю награду, в семечке — половину с округлением вниз. Смерть в победном бою опыт не уменьшает. Потраченный опыт входит в общий итог.</p>'+
      '<div class="row">'+m.names.map((name,i)=>'<div style="text-align:center"><strong title="'+name+'">'+roman[i]+'</strong><p>'+m.progress[i]+'</p></div>').join('')+'</div>'+
      '<fieldset><legend>Пробная победа</legend><label>Лидерство врагов<input type="number" id="power" min="1" value="'+power+'"></label><label class="line"><input type="checkbox" id="boss" '+(boss?'checked':'')+'>Сюжетный босс</label>'+button('Засчитать победу','win','primary',cart.length)+'</fieldset>'+
      '<p class="explain"><strong>Тёплая сердцевина.</strong> Раз за бой в начале своего хода дух восстанавливает '+m.heart.heal+'% здоровья, если у него осталось не более '+m.heart.threshold+'%. Мана и снаряды обновляются перед боем.</p>'+
      '<h4>Журнал</h4><ul class="muted">'+Array.from(s.log).slice(-5).reverse().map(line=>'<li>'+escape(line)+'</li>').join('')+'</ul>'+
      button('Начать этот режим заново','restart','aux'));
  }
  if(solo&&!cart.length){
    html('#cart',m.trial&&!m.trial.done?'Покупки доступны между боями.':'<span class="muted">Побед — '+s.wins+' · Золота заработано — '+s.solo.earned+'</span>'+button(page===5?'В кузницу':'В поход',page===5?'tab-4':'tab-5','aux'));
    return;
  }
  html('#cart',cart.length?'<div>'+strong('В корзине · '+cart.length)+'<p class="muted">К оплате '+(s.B-p.B)+' опыта</p></div><div class="actions">'+button('Шаг назад','back','aux')+button('Отменить','clear')+button('Подтвердить','buy','primary')+'</div>':
    '<span class="muted">'+(mode==='sandbox'?'Песочница · Полный запас опыта':'Кампания · Покупки требуют подтверждения')+'</span>'+button('К сборкам','tab-3','aux'));
}
let persist=true;
$('#mode').onchange=()=>{
  $('#toast').hidden=true;
  mode=$('#mode').value;hard=false;manual=null;cart=[];page=mode==="solo"?5:0;taken=0;persist=true;save=load();update();
};
for(const id of ['#L','#level']) $(id).onchange=e=>{
  e.target.value=integer(id,id==='#level'?99:999999);
  update();
};
$('#clip').onchange=e=>play(e.target.value);
$('#slot').onclick=()=>{
  if(cart.length)return toast('Сначала завершите покупки');
  if(save.zharik_campaign.slot)update('slot');
  else modal('Взять в отряд','Жарик займёт одно свободное место. Другие отряды останутся в строю.','Взять',()=>{taken=Number($('#occupied').value);update('slot');},'Отмена','<label>Занято мест<select id="occupied">'+[0,1,2,3,4,5].map(n=>'<option>'+n+'</option>').join('')+'</select></label><br>');
};
$('#modal').oncancel=e=>{if(model.dialog)e.preventDefault();};
document.addEventListener('click',e=>{
  const cmd=e.target.closest('button')?.dataset.cmd;
  if(!cmd)return;
  const [action,value]=cmd.split('-');
  if(action==='cancel')return $('#modal').close();
  if(action==='confirm'){$('#modal').close();return confirmAction();}
  if(action==='meet'){
    const late=!!$('#late')?.checked;
    taken=$('#full').checked?5:0;
    $('#modal').close();
    return update('meet',{join:value==='yes',late});
  }
  if(action==='tab'){
    if(model.trial){
      if(mode==='solo'&&!model.trial.done)return;
      delete model.trial;delete model.run;$('#clip').value='Idle';play('Idle');
    }
    page=Number(value);return render();
  }
  if(action==='smith'){
    const o=model.forge.find(item=>item.id===value);
    if(!o?.ok||cart.length)return;
    return modal(o.name,'Улучшение до ранга '+roman[o.rank+1]+' стоит '+o.price+' золота. После покупки останется '+(save.zharik_campaign.solo.gold-o.price)+'. Сброс талантов не вернёт потраченное золото.','Улучшить',()=>update('forge',{id:value,rank:o.rank}));
  }
  if(action==='start'){manual=null;return update('trial',{kind:Number(value)});}
  if(action==='stop'){$('#clip').value='Idle';play('Idle');return update();}
  if(action==='step'||action==='auto'){
    update('trial',{run:model.run,step:true,option:value?Number(value):null});
    if(model.trial){$('#clip').value=model.trial.animation;play(model.trial.animation);}
    return;
  }
  if(action==='branch'){branch=Number(value);return render();}
  if(action==='form'){
    manual=Number(value);
    if(manual===form)manual=null;
    render();
    return toast('Просмотр · '+titles[(form-1)/2]);
  }
  if(action==='add'){
    const t=model.skills.find(t=>t.id===value);
    const add=()=>{cart.push(value);update();};
    if(t?.ultimate)return modal(t.name,'После покупки остальные три высших таланта будут закрыты до полного сброса.','В корзину',add);
    return add();
  }
  if(action==='back'){cart.pop();return update();}
  if(action==='clear'){cart=[];return update();}
  if(action==='buy')return update('buy');
  if(action==='ready'){
    const list=Array.from(save.zharik_campaign.ready),i=list.indexOf(value);
    if(i===-1)list.push(value);else list.splice(i,1);
    return update('prepare',{list});
  }
  if(action==='reset')return modal('Сбросить покупки?','Все ранги и таланты будут сняты. Подготовка очистится. Вернётся '+(model.preview.E-model.preview.B)+' опыта. Ещё один сброс будет доступен через '+model.resetWait+' побед.','Сбросить',()=>update('reset'));
  if(action==='preset'){
    const b=model.builds[Number(value)-1];
    return modal(b.name,(mode==='sandbox'?'Текущая тестовая сборка и журнал песочницы будут заменены. ':'')+'Стоимость — '+b.cost+' опыта. Подготовка — '+skills(b.ready)+'.'+(b.skills.K6||b.skills.Z6||b.skills.S6||b.skills.D6?' Остальные высшие таланты будут закрыты.':''),'Применить',()=>update('preset',{index:Number(value)}));
  }
  if(action==='restart')return modal('Новый старт','Покупки и журнал только этого режима будут удалены.','Начать заново',()=>{save=null;manual=null;hard=false;page=mode==="solo"?5:0;cart=[];persist=true;update();});
  if(action==='win'){power=integer('#power',99999999);boss=$('#boss').checked;manual=null;update('win');}
});
save=load();update();
