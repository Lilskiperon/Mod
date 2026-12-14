"""List modding evidence in a user-owned game directory. No extraction, uploads or game writes."""
from collections import Counter
import argparse
from pathlib import Path
import re
import zipfile

EXTENSIONS={".lua", ".atom", ".txt", ".dlg", ".lng", ".eng", ".rus", ".ui", ".bma", ".bsa", ".dds", ".loc"}
SKIP={".git","save","saves","savegame","savegames","screenshots","profiles"}
CATEGORIES={
    "армия":r"army|troop|squad|unit|pawn|chesspiece|leadership",
    "итоги боя":r"battle|victory|winner|reward|expirience|experience|afterfight|autocombat",
    "кампания":r"campaign|logic|quest|save|load|variable|flag",
    "предмет и диалог":r"item|inventory|dialog|talent|ability|spell|skill",
    "эффекты":r"effect|attack|damage|heal|resurrect|counter|resist|arena",
}
PATTERNS={k:re.compile(v,re.I) for k,v in CATEGORIES.items()}

def scan(root):
    counts=Counter()
    archives=[]
    candidates=[]
    def inspect(name,stream,size):
        ext=Path(name).suffix.lower()
        if ext not in EXTENSIONS:
            return
        counts[ext]+=1
        if ext not in ('.lua','.atom','.dlg','.txt'):
            return
        if ext!='.lua':
            if any(rx.search(name) for rx in PATTERNS.values()):
                candidates.append((name,'тип файла',ext))
            return
        if size>4_000_000:
            candidates.append((name,'пропущен','более 4 МБ'))
            return
        with stream() as f:
            lines=f.read(4_000_000).decode("utf-8","replace").splitlines()
        for key,rx in PATTERNS.items():
            hits=[str(i) for i,line in enumerate(lines,1) if rx.search(line)]
            if hits:
                candidates.append((name,key,', '.join(hits[:12])))
    for path in sorted(root.rglob('*')):
        local=path.relative_to(root)
        if any(s.lower() in SKIP for s in local.parts) or path.is_symlink() or not path.is_file():
            continue
        name=local.as_posix()
        try:
            if path.suffix.lower()=='.kfs':
                with zipfile.ZipFile(path) as archive:
                    archives.append(name+' · '+str(len(archive.infolist()))+' записей')
                    for item in archive.infolist():
                        if not item.is_dir() and not any(s.lower() in SKIP for s in Path(item.filename).parts):
                            inspect(name+' / '+item.filename,lambda:archive.open(item),item.file_size)
            elif path.suffix.lower() in EXTENSIONS:
                inspect(name,lambda:path.open('rb'),path.stat().st_size)
        except (OSError,ValueError,RuntimeError,zipfile.BadZipFile,NotImplementedError):
            archives.append(name+' · не удалось прочитать')
    def safe(value):
        return str(value).replace('|','∣').replace('\\','/').replace('\n',' ').replace('\r',' ').replace('<','‹').replace('>','›').replace('`','ʼ')
    rows=['# Инвентаризация ресурсов','', 'Совпадения по ключевым словам требуют ручной проверки. Код и сохранения в отчёт не включены.',
          '', '## Архивы','']+['- `'+safe(v)+'`' for v in archives]
    rows+=['','## Типы файлов','']+['- '+k+' — '+str(n) for k,n in sorted(counts.items())]
    rows+=['','## Кандидаты','', '| Файл | Тема | Номера строк или тип |','|---|---|---|']
    rows+=['| `'+safe(n)+'` | '+k+' | '+v+' |' for n,k,v in candidates]
    return '\n'.join(rows)+'\n'

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--out',type=Path,default=Path('zharik_inventory.md'))
    args=parser.parse_args()
    root=args.folder.resolve()
    target=args.out.resolve()
    if not root.is_dir() or root in target.parents or target.exists():
        parser.error('Укажите папку игры и новый путь отчёта вне папки игры.')
    report=scan(root)
    with target.open('x',encoding='utf-8') as output:
        output.write(report)
    print(target)
