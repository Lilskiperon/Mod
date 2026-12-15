"""Generate original WotN dialogue trees, localization and unit definitions."""
import struct
from catalog import STATS, FORGE, PATHS, products

CHAT, ACTOR = 1927035011, 1927035012
FORMS = (1, 3, 5)
def u(n):
    return struct.pack('<I', n)

def string(s):
    return u(len(s))+s.encode('ascii')

def field(key,value,kind=3):
    return kind, string(key)+{0:lambda:u(len(value))+value, 2:lambda:u(len(value))+value.encode('utf-16le'),
                              3:lambda:string(value),5:lambda:u(value)}[kind]()

def node(name,items,array=False):
    data = u(6 if array else 2)+(string(name) if name is not None else b'')+u(len(items))
    return 1, data+b''.join(u(t) for t,_ in items)+b''.join(b for _,b in items)

def actor():
    key=f'actor_system_{ACTOR}'
    return node('',[field('uid',ACTOR,5),field('fn',key+'_name',2),field('fd',key+'_sdesc_',2),
                    field('fp','face_tykvik.png'),field('mi',''),field('ml','tykvik')])[1]

def dialog():
    lang={}
    pages={}
    home='snap_0'
    info='<gen=tk_summary>'
    back=('Вернуться к семечку.',home)
    exit_line=('В путь, Тыквик!','$eod')
    pages[home]=('— Не тряси мешок, викинг. Я тут корни пускаю!<br>'+info+'<br>За последний бой получено опыта — <gen=tk_last>.',[
        ('Укрепить корку и шипы.','body'),('Развить ловкость и сопротивления.','magic'),
        ('Изучить таланты.','paths'),('Купить улучшения за золото.','forge'),
        ('Сменить облик или вернуть опыт.','change'),exit_line])
    pages['change']=('Облик меняется на III и V ярусах. Применить можно только к одиночной армии. Тыквик займёт первое место.<br>'+info,[
        ('Применить облик текущего яруса.',home,'tk_grow',''),
        ('Узнать о сбросе опыта.','reset'),back])
    pages['reset']=('Все характеристики и таланты за опыт будут сброшены. Золото и кузница сохранятся. После сброса нужно одержать 10 побед до следующего.<br><gen=tk_wait>',[
        ('Вернуть весь опыт, если сброс доступен.',home,'tk_reset',''),back])
    pages['paths']=('Выбери школу. До высшего таланта нужно освоить оба пути в одной школе. Высший талант может быть только один.<br>'+info,
                    [(name,key) for key,name,_ in PATHS]+[back])
    groups=[('body','Сила ростка', [row[0] for row in STATS[:5]]),
            ('magic','Северная закалка',[row[0] for row in STATS[5:]]),
            ('forge','Кузница Фрейи',[row[0] for row in FORGE])]
    groups.extend((k,name,[k+str(j) for j in range(1,7)]) for k,name,_ in PATHS)
    details={row[0]:row[1:] for row in products()}
    code=['tk_stock = {}','function tk_last() return tostring(tk_read("last")) end']
    def numbers(values):
        return '{'+','.join(map(str,values))+'}'
    for group,title,ids in groups:
        rows=[]
        for key in ids:
            name,desc,prices,gates,gold,needs,crown=details[key]
            lang['tk_'+key]=name
            req='{'+','.join('"'+pre+'"' for pre in needs)+'}'
            code.append('tk_stock.'+key+'={cost='+numbers(prices)+',stage='+numbers(gates)+',needs='+req+
                        ',gold='+str(gold).lower()+',ultimate='+str(crown).lower()+'}')
            code.append('function tk_row_'+key+'() return tk_row("'+key+'") end')
            row='<gen=tk_row_'+key+'>'
            rows.append((row,'buy_'+key))
            currency=' зол.' if gold else ' опыта'
            costs=' / '.join(str(v) for v in prices)+currency
            note=' Высший талант.' if crown else ''
            pages['buy_'+key]=(row+'<br>'+desc+'.'+note+'<br>Цена по рангам — '+costs+'.<br>'+info,[
                ('Купить следующий ранг, если доступен.',group,'tk_buy',key),('Пока оставим как есть.',group)])
        pages[group]=(title+'<br>'+info,rows+[('Назад.','paths' if len(group)==1 else home)])
    scenes=[]
    for number,(key,(question,choices)) in enumerate(pages.items()):
        prefix=f'chat_system_{CHAT}_{key}'
        lang[prefix+'_question']='^?^'+question
        answers=[]
        for index,(text,dest,*command) in enumerate(choices):
            assert dest in pages or dest=='$eod'
            label=prefix+'_answer_'+str(index)
            lang[label]='^?^'+text
            actions=[]
            if command:
                fn,param=command
                actions=[node('EXECUTE_SCRIPT',[field('fname',fn),field('par',param)])]
            answers.append(node(None,[field('te',label,2),field('he','',2),field('sn',dest),
                                      field('on',0,5),node('ac',actions,not actions)]))
        scenes.append(node(key,[field('f',0,5),field('t',prefix+'_question',2),field('r',0,5),
                                field('v',''),field('g',key),field('p',u(200+number%6*320)+u(80+number//6*220),0),
                                node('a',answers,True)]))
    fields=[field('uid',CHAT,5),field('st',home),field('f',0,5),field('a',ACTOR,5),field('p',10,5),
            field('c','Семечко Фрейи',2),node('cs',scenes)]
    lang[f'chat_system_{CHAT}_actor_description']='Тыквик, дух северного сада'
    lang[f'actor_system_{ACTOR}_name']='Тыквик'
    lang[f'actor_system_{ACTOR}_sdesc_']='Хранитель семечка Фрейи'
    return node(str(CHAT),fields)[1],lang,'\n'.join(code)+'\n'

def item():
    # In a TXT action the initial version number is written without its leading zero.
    action=node('',[node('BEGIN_DIALOG',[field('u',CHAT,5),field('s','snap_0')])])[1].hex().upper()[1:]
    return '''zharik_seed {
  category=o
  image=heroitem_zharik_seed.png
  hint_config=object_item
  label=itm_zharik_seed_name
  hint=itm_zharik_seed_hint
  information_label=itm_zharik_seed_info
  price=0
  maxcount=0
  level=1
  race=neutral
  use {}
  propbits=dialog,rare,quest
  params {}
  actions {
    onuse=60000000000000000000000
    ondlg='''+action+'''
    @=0
  }
}
tk_growth {
  category=s
  hide=1
  icon=ba1_tk_dew_small.png
  hint_config=object_spell
  school=3
  hint=tk_growth_hint
  hint_header=tk_growth_head
  params {
    no_dispell=1
    duration=-100
  }
}
'''

ABILITIES={
    'storm':('Янтарная буря','Враги в радиусе 5 клеток получают 70% урона магией. Кузница и таланты усиливают бурю.','reload=3'),
    'shot':('Ледяное семечко','Выстрел наносит 110% урона холодом. Дальше 4 клеток сила падает на 35%.','reload=2'),
    'dew':('Живительная роса','Восстанавливает 12% здоровья и даёт 6 защиты на 2 хода. Два заряда. Оставляет возможность действовать.','moves=2\n    endmove=0'),
}

def unit(stage):
    text='''main {
  class=chesspiece
  model=zharik_@.bma
  cullcat=0
  spawnscale=1
}
arena_params {
  race=neutral
  level=4
  leadership=1
  cost=0
  movetype=0
  attack=9
  defense=8
  defenseup=3
  initiative=4
  speed=3
  hitpoint=438
  krit=5
  hitback=1
  hitbackprotect=0
  features_label=cpi_tykvik_feat
  features_hints=tk_growth_head/tk_growth_hint,tk_heart_head/tk_heart_hint
  each_turn_script=tk_turn
  posthitmaster=tk_master
  posthitslave=tk_slave
  attacks=moveattack,tk_storm,tk_shot,tk_dew,use_rune1,use_rune2,use_rune3
  resistances {
    physical=0
    poison=15
    magic=0
    fire=-15
    glacial=0
  }
  moveattack {
    ad_factor=1
    damage {
      physical=34,50
    }
  }
'''.replace('@',str(stage))
    for key,(_,_,timer) in ABILITIES.items():
        name='tk_'+key
        targeting='calccells_all_enemy_actors_takes_damage' if key=='shot' else ''
        text+=f'''  {name} {{
    class=scripted
    script_attack={name}
    script_calccells={targeting}
    {timer}
    ad_factor=1
    showdmg=0
    picture=ba1_{name}_
    picture_small=ba1_{name}_small.png
    hinthead=special_{name}_head
    hint=special_{name}_hint
    custom_params {{
      nomiss=1
    }}
  }}
'''
    for n in range(1,4):
        text+=f'''  use_rune{n} {{
    class=scripted
    script_attack=unit_rune{n}_attack
    script_calccells=
    disabled=1
    log_label=null
    endmove=0
    reload=0
  }}
'''
    text+='''}
scripts {
  scenario=default_scenario
  idle=default_idle
  after_move=features_aftermove_chesspiece
}
animations {
  idle=/t:1:4:idlemain:1:1:rarelist
  rarelist=/fwd:1:rare
'''
    animations={'idle':'idlemain rare telein teleout cursor','run':'move start stop clock contra clock2 contra2 lturn rturn rush',
                'strike':'attack slew','cast':'special happy victory','guard':'guard respawn','hurt':'damage evade',
                'shoot':'cast','fall':'death'}
    for clip,keys in animations.items():
        for key in keys.split():
            text+=f'  {key}=zharik_{clip}.bsa/fr:24:48\n'
    for key,t in dict(attack=12,special=19,cast=12,guard=13,damage=2,death=4,rush=8).items():
        text+=f'  @{key} {{\n    {t}.0?x=\n    0.0=cam\n  }}\n'
    return text+'''}
editor {
  align=chessboard
  scale=1
  angle=30,90,150,210,270,330
  animations {
    default=scn_idle
    0=scn_walk
    1=scn_attack,scn_damage
    2=scn_cast,scn_damage
    4=scn_damage
    7=scn_rare
  }
}
prefetch {
'''+''.join('  zharik_'+k+'.bsa=file\n' for k in animations)+'}\n'

def labels(lang):
    lang.update({
        'itm_zharik_seed_name':'Семечко Фрейи',
        'itm_zharik_seed_hint':'^?^Поговорите с Тыквиком, чтобы потратить опыт и золото.',
        'itm_zharik_seed_info':'^?^Под коркой мерцает огонёк. Тыквик набирает силу, когда сражается один. Выберите «Поговорить».',
        'cpi_tykvik_feat':'Один за всех, Тёплая сердцевина.',
        'tk_growth_head':'Один за всех','tk_growth_hint':'Сила растёт вместе с лидерством Олафа. В армии и резерве должен быть только Тыквик. Итоговые параметры до бонусов героя смотрите в семечке.',
        'tk_heart_head':'Тёплая сердцевина','tk_heart_hint':'Раз за бой в начале хода лечит на 8%, если осталось не больше 35% здоровья.',
        'tk_stage1':'I. Росток','tk_stage2':'II. Побег','tk_stage3':'III. Цветение','tk_stage4':'IV. Золотая корка','tk_stage5':'V. Северное сияние',
        'tk_total':'Опыт','tk_free':'Свободно','tk_gold':'Золото','tk_life':'Здоровье','tk_force':'Урон','tk_ad':'Атака / защита',
        'tk_si':'Скорость / инициатива','tk_max':'Предел','tk_stage':'Нужен ярус','tk_need':'Нужно','tk_short':'Не хватает',
        'tk_xp':'оп.','tk_coins':'зол.','tk_wait':'Осталось побед до сброса —','tk_inactive':'Начните новую кампанию.',
        'tk_crown':'Высший талант уже выбран','tk_mixed':'Оставьте в армии только Тыквика, освободите резерв.',
        'tk_growth':'Готов новый облик. Откройте раздел смены облика.',
        'tk_mixed_log':'^blog_td0^В смешанной армии сила семечка не действует.',
    })
    for stage in FORMS:
        for prefix in ('cpn','cpsn'):
            lang[f'{prefix}_tykvik{stage}']='Тыквик'
    for key,(title,description,_) in ABILITIES.items():
        prefix='special_tk_'+key
        lang[prefix+'_name']=title
        lang[prefix+'_head']='^special_tC^'+('[Good]' if key=='dew' else '[Bad]')
        lang[prefix+'_hint']='^special_t^'+description
    return ('\r\n'.join(f'{k}={v}' for k,v in lang.items())+'\r\n').encode('utf-16le')
