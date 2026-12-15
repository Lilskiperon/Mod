"""No game data shipped. Pass a local base-game root to test archive merging on copies."""
import argparse
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'wotn'),str(ROOT/'tools')]
import install, content, native_package
from catalog import products

class Reader:
    def __init__(self,data):
        self.data=data
        self.pos=0

    def take(self,n):
        assert n<=len(self.data)-self.pos
        self.pos+=n
        return self.data[self.pos-n:self.pos]

    def word(self):
        return struct.unpack('<I',self.take(4))[0]

    def text(self):
        return self.take(self.word()).decode('ascii')

    def read(self,anonymous=False):
        tag=self.word()
        assert tag in (2,6)
        name=None if anonymous else self.text()
        entries=[]
        kinds=[self.word() for _ in range(self.word())]
        for kind in kinds:
            if kind==1:
                entries.append(self.read(tag==6))
            else:
                key=self.text()
                assert kind in (0,2,3,5)
                val={0:lambda:self.take(self.word()),2:lambda:self.take(2*self.word()).decode('utf-16le'),
                     3:self.text,5:self.word}[kind]()
                entries.append((key,val))
        return name,([v for _,v in entries] if tag==6 else dict(entries))

    def tree(self):
        _,data=self.read()
        assert self.pos==len(self.data)
        return data

def verify_content():
    chat,words,table=content.dialog()
    text=content.labels(words).decode('utf16')
    tree=Reader(chat).tree()
    portrait=Reader(content.actor()).tree()
    assert tree['a']==portrait['uid']==content.ACTOR and tree['uid']==content.CHAT
    action=content.item().split('ondlg=')[1].split()[0]
    start=Reader(bytes.fromhex('0'+action)).tree()['BEGIN_DIALOG']
    assert start['u']==content.CHAT and start['s']==tree['st']
    pages=tree['cs']
    seen=set()
    todo=[tree['st']]
    keys=[]
    while todo:
        key=todo.pop()
        if key in seen or key=='$eod':
            continue
        seen.add(key)
        page=pages[key]
        assert page['t'] in words and page['a']
        for choice in page['a']:
            assert choice['te'] in words
            todo.append(choice['sn'])
            if choice['ac']:
                op=choice['ac']['EXECUTE_SCRIPT']
                assert op['fname'] in ('tk_reset','tk_grow','tk_buy')
                if op['fname']=='tk_buy':
                    keys.append(op['par'])
    assert seen==set(pages)
    assert sorted(keys)==sorted(r[0] for r in products())
    files=install.resources()
    lua=table+files['combat.lua'].decode()+files['campaign.lua'].decode()
    for name in re.findall(r'<gen=(\w+)>',text):
        assert 'function '+name+'(' in lua
    for stage in content.FORMS:
        atom=content.unit(stage)
        assert atom.count('{')==atom.count('}')
        for file in re.findall(r'=([\w.]+\.(?:png|bma|bsa))',atom):
            assert 'assets/'+file in files
        assert f'zharik_{stage}_diff.dds'.encode() in files[f'assets/zharik_{stage}.bma']
        dds=files[f'assets/zharik_{stage}_diff.dds']
        assert dds[:4]==b'DDS ' and dds[84:88]==b'DXT1' and len(dds)==4224
    for name,data in files.items():
        if name.endswith('.bsa'):
            version,_,frames,bones,_=struct.unpack_from('<5I',data)
            assert bones==13 and frames>10 and len(data)==20+frames*(4+bones*28) and version==131072
        if name.endswith('.png'):
            wh=struct.unpack('>II',data[16:24])
            size=(26,26) if 'small' in name else (44,44) if 'ba1_' in name else (52,52) if 'heroitem_' in name else (106,147)
            assert wh==size,(name,wh)
    print(f'{len(pages)} dialogue pages, {len(keys)} products, {len(files)-2} assets OK')
    return lua

def balance(z,common,lua,d):
    config=z.read('hero.txt').decode('cp1251')
    leaders=re.findall(r'\bstart\s*\{\s*leadership=(\d+).*?\barmy=([^\r\n /]+)',config,re.S)
    assert len(leaders)==3
    for lead,army in leaders:
        hp=lo=hi=0
        parts=army.split('|')
        for unit,count in zip(parts[::2],parts[1::2]):
            atom=(z if unit+'.atom' in z.namelist() else common).read(unit+'.atom').decode('cp1251')
            hp+=int(re.search(r'hitpoint=(\d+)',atom)[1])*int(count)
            attack=re.search(r'moveattack\s*\{.*?physical=(\d+),(\d+)',atom,re.S)
            lo+=int(attack[1])*int(count)
            hi+=int(attack[2])*int(count)
        data=subprocess.check_output([lua,'-e','dofile("standalone.lua") Logic={hero_lu_var=function() return 0 end,hero_lu_item=function() return '+lead+' end} local t=tk_numbers() print(t.hp,t.lo,t.hi)'],cwd=d,text=True)
        a,b,c=map(int,data.split())
        print(f'L={lead}: standard {hp} HP / {lo}-{hi} vs Tykvik {a} HP / {b}-{c}')
        assert 1.15<=a/hp<=1.65 and .75<=(b+c)/(lo+hi)<=1.05

def verify_knockout(lua):
    # Independent of the KFS fixtures: exercise the callback inserted by the installer.
    before=b'''local active,finished,handled=1,0,0
function tk_read(key) assert(key=="active") return active end
function tk_finish(v) assert(v==7) finished=finished+1 end
function common_on_knockout(n,v,w)
  handled=handled+1
  assert(n==1 and w==9)
  return v
end
'''
    header=b'function on_knockout (koN, caa, wnm) -- callback\n'
    body=b'''  return common_on_knockout(koN,caa or 0,wnm)
end
'''
    checks=b'''assert(on_knockout(1,7,9)==7)
assert(on_knockout(1,nil,9)==0)
assert(on_knockout(1,0,9)==0)
active=0
assert(on_knockout(1,7,9)==7)
assert(finished==1 and handled==4)
'''
    for newline in (b'\n',b'\r\n'):
        source=(before+header+body+checks).replace(b'\n',newline)
        result=install.hook_knockout(source)
        assert result.count(b'tk_finish(caa)')==1
        assert re.sub(rb'(?m)^  if caa~=nil .*? end\r?\n',b'',result)==source
        subprocess.run([lua,'-'],input=result,check=True)
    for bad in (body,header+body+header+body,header.replace(b'caa',b'unknown')+body):
        try:
            install.hook_knockout(bad)
        except install.Refuse:
            continue
        raise AssertionError('unsafe knockout callback accepted')
    print('Delegated on_knockout: LF/CRLF, victim, return value and signature checks OK')

def integrate(root,d,args):
    source=install.locate(root)
    folder=d/'Викинг'/'sessions'/'addon'
    folder.mkdir(parents=True)
    for f in install.FILES:
        shutil.copyfile(source/f,folder/f)
    def snapshot():
        return {f:(folder/f).read_bytes() for f in install.FILES}
    start=snapshot()
    def cli(action,ok=True):
        result=subprocess.run([sys.executable,ROOT/'Tykvik.pyz',action,folder],capture_output=True,text=True)
        assert (result.returncode==0)==ok,(result.stdout,result.stderr)
    cli('check')
    assert snapshot()==start and not (folder/'.tykvik').exists()
    cli('install')
    end=snapshot()
    assert all(end[f]!=start[f] for f in start)
    cli('install')
    assert end==snapshot()
    with zipfile.ZipFile(folder/'ses.kfs') as z, zipfile.ZipFile(source/'ses.kfs') as original:
        assert len(z.infolist())-len(original.infolist())==39
        changed={n for n in original.namelist() if z.read(n)!=original.read(n)}
        assert changed=={'arena.lua','logic_hero.lua','spells_common.lua','items.txt'}
        for name in changed:
            if name.endswith('.lua'):
                (d/name).write_bytes(z.read(name))
                subprocess.run([args.luac,'-p',d/name],check=True)
        assert z.read('arena.lua').count(b'tk_reward(fake_win,addexp)')==2
        assert z.read('arena.lua').count(b'tk_finish(caa)')==1
        assert z.read('logic_hero.lua').count(b'tk_start()')==2
        assert z.read(str(content.CHAT)+'.chat')==content.dialog()[0]
        common=source.parent.parent/'data'/'data.kfs'
        if common.is_file():
            with zipfile.ZipFile(common) as data:
                balance(original,data,args.lua,d)
    with zipfile.ZipFile(folder/'loc_ses.kfs') as z:
        assert 'Тыквик' in z.read('rus_units.lng').decode('utf16')
    (folder/'ses.kfs').write_bytes(b'external edit')
    cli('remove',False)
    assert (folder/'ses.kfs').read_bytes()==b'external edit'
    (folder/'ses.kfs').write_bytes(end['ses.kfs'])
    cli('remove')
    assert snapshot()==start
    # Failed second rename must restore the first original too.
    real=install.replace
    def fail(path,data):
        if path.name=='loc_ses.kfs':
            raise OSError('simulated read-only file')
        real(path,data)
    try:
        with patch.object(install,'replace',fail):
            install.commit(folder,start,end)
    except OSError:
        pass
    else:
        raise AssertionError('missing simulated failure')
    assert snapshot()==start
    (folder/'ses.kfs').write_bytes(b'unexpected archive')
    cli('install',False)
    assert not (folder/'.tykvik').exists()
    print('KFS',install.digest(start['ses.kfs']), 'install, Lua syntax, conflict and rollback OK')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--lua',default='lua5.0',type=lambda x:shutil.which(x) or x)
    p.add_argument('--luac',default='luac5.0',type=lambda x:shutil.which(x) or x)
    p.add_argument('game',nargs='*')
    args=p.parse_args()
    args.lua=str(Path(shutil.which(args.lua) or args.lua).resolve())
    args.luac=str(Path(shutil.which(args.luac) or args.luac).resolve())
    lua=verify_content()
    verify_knockout(args.lua)
    for root in args.game or [None]:
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp)
            (d/'standalone.lua').write_text(lua,encoding='ascii')
            native_package.build(d/'Tykvik.pyz')
            assert (d/'Tykvik.pyz').read_bytes()==(ROOT/'Tykvik.pyz').read_bytes()
            subprocess.run([args.lua,'-e','dofile("standalone.lua")',ROOT/'tests/native.lua'],cwd=d,check=True)
            if root: integrate(root,d,args)
