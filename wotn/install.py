"""Offline installer for the Russian base campaign. Python 3.9+, stdlib only."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import zipfile
import content

VERSION='0.3.1'
FILES=('ses.kfs','loc_ses.kfs')
REQUIRED=('arena.lua','logic_hero.lua','spells_common.lua','viking.atom','items.txt',
          'rune_knowledge.lua','addon_arena.lua','valkyres.txt','unit_special_attacks.lua')
SOURCE=Path(__file__).resolve().parent

class Refuse(Exception):
    pass

def digest(data):
    return hashlib.sha256(data).hexdigest()

def resources():
    if SOURCE.is_dir():
        return {str(p.relative_to(SOURCE).as_posix()):p.read_bytes() for p in
                [SOURCE/'campaign.lua',SOURCE/'combat.lua',*(SOURCE/'assets').glob('*')] if p.is_file()}
    with zipfile.ZipFile(SOURCE) as src:
        return {p:src.read(p) for p in src.namelist() if p.endswith('.lua') or p.startswith('assets/')}

def lines(s):
    return s.replace('\r\n','\n').replace('\n','\r\n').encode('ascii')

def change(src,function,pattern,replace):
    # Match exactly one line inside the named function. Ignore comments elsewhere.
    definitions=list(re.finditer(rb'(?m)^function[ \t]+'+function.encode()+rb'[ \t]*\(',src))
    if len(definitions)!=1:
        raise Refuse('Неизвестная версия функции '+function)
    start=definitions[0].start()
    end=re.search(rb'(?m)^function[ \t]+',src[start+1:])
    stop=start+1+end.start() if end else len(src)
    block=src[start:stop]
    result,n=re.subn(pattern,replace,block,flags=re.M)
    if n!=1:
        raise Refuse('Несовместимый скрипт '+function+' (совпадений '+str(n)+')')
    return src[:start]+result+src[stop:]

def hook_knockout(arena):
    # Some builds delegate to common_on_knockout and have no local is_pawn_caa.
    # Use the victim argument before the engine substitutes actor 0 for nil.
    header=(rb'^function[ \t]+on_knockout[ \t]*\(\s*[a-zA-Z_]\w*\s*,\s*caa\s*'
            rb'(?:,\s*[a-zA-Z_]\w*\s*)*\)[ \t]*(?:--(?!\[\[)[^\r\n]*)?(\r?\n)')
    def insert(match):
        return (match[0]+b'  if caa~=nil and caa~=0 and tk_read("active")==1 then tk_finish(caa) end'
                +match[1])
    return change(arena,'on_knockout',header,insert)

def patch(src,assets):
    chat,_,table=content.dialog()
    hero=src['logic_hero.lua']
    if b'tk_start(' in hero or b'zharik_seed' in src['items.txt']:
        raise Refuse('В файлах уже есть Тыквик. Сначала удалите предыдущую версию.')
    army=rb'^[ \t]*Logic\.hero_lu_army\(\s*army\s*\)'
    hero=change(hero,'generation_hero',army,b'  tk_start()')
    hero=change(hero,'hero_rebirth',army,
        b'  if tk_read("active")==1 then\r\n    Logic.hero_lu_army(tk_form().."|1")\r\n  else\r\n    Logic.hero_lu_army(army)\r\n  end')
    hero+=lines('\n\n'+assets['campaign.lua'].decode('ascii')+'\n'+table)
    arena=change(src['arena.lua'],'on_round_start',
        rb'^[ \t]*tend\s*=\s*on_battle_start_pretactics\(\s*tend\s*\)',
        lambda m:b'    tk_open_battle()\r\n'+m[0])
    arena=hook_knockout(arena)
    # Do not let the reserve/recruitment stage add troops to an eligible solo party.
    arena=change(arena,'calc_bonus',rb'^[ \t]*army_update_postcombat\(\s*\)',
                 b'    if tk_read("ready")~=1 then army_update_postcombat() end')
    for fun in ('calc_bonus_simple','calc_bonus'):
        arena=change(arena,fun,rb'^[ \t]*Bonus\.exp\(\s*addexp\s*(?:,\s*addlevel\s*)?\)\s*;?',
                     lambda m:b'  tk_reward(fake_win,addexp)\r\n'+m[0])
    arena+=lines('\n\n'+assets['combat.lua'].decode('ascii'))
    spells=src['spells_common.lua']
    for fun,key in [('calccells_sacrifice','i'),('calccells_sacrifice','j'),('calccells_phantom','i')]:
        k=key.encode()
        spells=change(spells,fun,rb'Attack\.act_ally\(\s*'+k+rb'\s*\)',
                       lambda m:m[0]+b' and not tk_name(Attack.act_name('+k+b'))')
    for fun in ('calccells_all_need_resurrect_ally','calccells_all_need_resurrect_ally_simple'):
        for target in (b'cell',b'Attack.cell_get_corpse(cell)'):
            spells=change(spells,fun,rb'Attack\.act_applicable\('+re.escape(target)+rb'\)',
                           lambda m:m[0]+b' and not tk_name(Attack.act_name('+target+b'))')
    updated={'logic_hero.lua':hero,'arena.lua':arena,'spells_common.lua':spells,
             'items.txt':src['items.txt']+lines('\n\n'+content.item())}
    additions={f'{content.CHAT}.chat':chat,f'{content.ACTOR}.act':content.actor()}
    for n in content.FORMS:
        additions[f'tykvik{n}.atom']=lines(content.unit(n))
    additions.update({k.split('/')[1]:v for k,v in assets.items() if k.startswith('assets/')})
    required={f'tykvik{n}.png' for n in content.FORMS} | {'face_tykvik.png','heroitem_zharik_seed.png'}
    required.update(f'zharik_{n}{ext}' for n in content.FORMS for ext in ('.bma','_diff.dds'))
    required.update(f'zharik_{clip}.bsa' for clip in ('idle','run','guard','strike','shoot','cast','hurt','fall'))
    required.update(f'ba1_tk_{key}_{state}.png' for key in content.ABILITIES
                    for state in ('disabled','normal','onmouse','onpress','small'))
    if len(additions)!=len(required)+5 or required.difference(additions):
        raise Refuse('Неполный комплект ресурсов Тыквика.')
    return updated,additions

def rebuild(data,local=False):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        files=archive.infolist()
        names={e.filename.lower():e.filename for e in files}
        if len(files)!=len(names) or sum(e.file_size for e in files)>200*1024*1024:
            raise Refuse('Неожиданный размер архива или одинаковые имена файлов.')
        for name in (('rus_units.lng',) if local else REQUIRED):
            if name not in names:
                raise Refuse('Нет '+name+'. Нужна русская базовая кампания «Воин Севера».')
        if local:
            _,lang,_=content.dialog()
            raw=archive.read(names['rus_units.lng'])
            if not raw.startswith(b'\xff\xfe') or 'cpn_tykvik1'.encode('utf-16le') in raw:
                raise Refuse('Неизвестная или уже изменённая русская локализация.')
            updated={'rus_units.lng':raw.decode('utf-16le').rstrip('\0').encode('utf-16le')+
                     '\r\n'.encode('utf-16le')+content.labels(lang)}
            additions={}
        else:
            updated,additions=patch({n:archive.read(names[n]) for n in REQUIRED},resources())
            if set(additions).intersection(names):
                raise Refuse('В архиве уже есть файлы с именами ресурсов мода.')
        target=io.BytesIO()
        with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED) as out:
            out.comment=archive.comment
            for entry in files:
                content_bytes=updated.get(entry.filename.lower())
                if content_bytes is None:
                    content_bytes=archive.read(entry)
                out.writestr(entry,content_bytes)
            for name,blob in sorted(additions.items()):
                out.writestr(zipfile.ZipInfo(name,(2026,1,1,0,0,0)),blob,zipfile.ZIP_DEFLATED)
        with zipfile.ZipFile(target) as check:
            if check.testzip() is not None:
                raise Refuse('Ошибка проверки собранного архива.')
        return target.getvalue()

def locate(given):
    if given:
        root=Path(given).expanduser().resolve()
        candidates=[root,root/'sessions'/'addon']
    else:
        roots=[Path.cwd(),Path(sys.argv[0]).resolve().parent]
        candidates=[p/'sessions'/'addon' for p in roots]
        steam_paths=[Path.home()/s for s in ('.local/share/Steam','.steam/steam',
            '.var/app/com.valvesoftware.Steam/.local/share/Steam')]
        libraries=set(steam_paths)
        for steam in steam_paths:
            vdf=steam/'steamapps/libraryfolders.vdf'
            if vdf.is_file():
                libraries.update(Path(p) for p in re.findall(r'"path"\s+"([^"]+)"',vdf.read_text(errors='replace')))
        for steam in libraries:
            acf=steam/'steamapps/appmanifest_203350.acf'
            if acf.is_file():
                match=re.search(r'"installdir"\s+"([^"]+)"',acf.read_text(errors='replace'))
                if match:
                    candidates.append(acf.parent/'common'/match[1]/'sessions'/'addon')
    valid={p.resolve() for p in candidates if p.name.lower()=='addon' and p.parent.name.lower()=='sessions'
           and all((p/f).is_file() for f in FILES)}
    if len(valid)!=1:
        raise Refuse('Укажите путь к папке игры в кавычках. Нужны sessions/addon/ses.kfs и loc_ses.kfs.')
    folder=valid.pop()
    if any((folder/f).is_symlink() for f in FILES) or (folder/'.tykvik').is_symlink():
        raise Refuse('Не изменяю символические ссылки на файлы игры или копии.')
    return folder

def replace(path,data):
    name=None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as tmp:
            name=Path(tmp.name)
            tmp.write(data)
            tmp.flush()
            os.fsync(tmp.fileno())
        if path.exists():
            name.chmod(path.stat().st_mode & 0o777)
        os.replace(name,path)
    finally:
        if name is not None and name.exists():
            name.unlink()

def commit(folder,previous,outputs):
    done=[]
    try:
        for f in FILES:
            path=folder/f
            if path.read_bytes()!=previous[f]:
                raise Refuse('Во время операции изменился '+f)
            if previous[f]!=outputs[f]:
                replace(path,outputs[f])
                done.append(f)
                if path.read_bytes()!=outputs[f]:
                    raise Refuse('Ошибка записи '+f)
    except BaseException:
        for f in reversed(done):
            replace(folder/f,previous[f])
        raise

def run(action,folder):
    if action not in ('check','install','remove'):
        raise Refuse('Неизвестная команда.')
    current={f:(folder/f).read_bytes() for f in FILES}
    backup=folder/'.tykvik'
    record=backup/'state.json'
    if record.is_file():
        state=json.loads(record.read_text(encoding='ascii'))
        originals={f:(backup/(f+'.bak')).read_bytes() for f in FILES}
        for f in FILES:
            if digest(originals[f])!=state['original'][f]:
                raise Refuse('Повреждена резервная копия '+f)
            if digest(current[f]) not in (state['installed'][f],state['original'][f]):
                raise Refuse('После установки изменился '+f+'. Автозамена отключена. Резервные копии в .tykvik.')
        if action=='remove':
            commit(folder,current,originals)
            # Keep a versioned archive without blocking a future Steam update.
            if any(current[f]!=originals[f] for f in FILES):
                previous=Path(tempfile.mkdtemp(prefix='.tykvik-restored-',dir=folder))
                backup.rename(previous/'originals')
            print('Оригиналы восстановлены. Проверены обе контрольные суммы.')
            return
        if all(digest(current[f])==state['installed'][f] for f in FILES):
            print('Тыквик уже установлен. Оба архива совпадают с записью установки.')
            return
        if any(current[f]!=originals[f] for f in FILES):
            raise Refuse('Установка прервалась. Сначала выполните remove для восстановления.')
    elif action=='remove':
        raise Refuse('В этой папке нет записи об установке Тыквика.')
    elif backup.exists():
        raise Refuse('В .tykvik уже есть файлы без записи установки. Копии оставлены на месте.')
    for f in FILES:
        print(f,digest(current[f]))
    outputs={f:rebuild(current[f],f=='loc_ses.kfs') for f in FILES}
    if action=='check':
        print('Сборка и проверка двух KFS прошли без записи на диск. Запуск игры не проверялся.')
        return
    if not record.is_file():
        backup.mkdir()
        for f in FILES:
            replace(backup/(f+'.bak'),current[f])
            if (backup/(f+'.bak')).read_bytes()!=current[f]:
                raise Refuse('Не удалось сохранить копию '+f)
    report={'version':VERSION,'original':{f:digest(current[f]) for f in FILES},
            'installed':{f:digest(outputs[f]) for f in FILES}}
    replace(record,json.dumps(report,indent=2).encode('ascii'))
    commit(folder,current,outputs)
    print('Установлено. Выберите новую базовую кампанию. Откат командой remove.')

def main():
    parser=argparse.ArgumentParser(description='Тыквик '+VERSION+' — Воин Севера, русская базовая кампания')
    parser.add_argument('--version',action='version',version='Тыквик '+VERSION)
    parser.add_argument('action',choices=['check','install','remove'],default='check',nargs='?')
    parser.add_argument('game',nargs='?',help='Папка игры или sessions/addon. Linux Steam определяется автоматически.')
    args=parser.parse_args()
    print('Тыквик '+VERSION,flush=True)
    try:
        run(args.action,locate(args.game))
    except (Refuse,OSError,zipfile.BadZipFile,ValueError,KeyError,RuntimeError) as error:
        print('Остановка —',error,file=sys.stderr)
        return 1
    return 0

if __name__=='__main__':
    sys.exit(main())
