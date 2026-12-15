"""Reproducible, source-only Python ZIP app including the original native assets."""
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[1]
src=ROOT/'wotn'

def build(output):
    paths=[src/name for name in ('install.py','content.py','catalog.py','campaign.lua','combat.lua')]
    paths+=sorted((src/'assets').glob('*'))
    with ZipFile(output,'w') as archive:
        for path in paths:
            name='__main__.py' if path.name=='install.py' else path.relative_to(src).as_posix()
            archive.writestr(ZipInfo(name,(2026,1,1,0,0,0)),path.read_bytes(),ZIP_DEFLATED,9)
    return sha256(output.read_bytes()).hexdigest()

if __name__=='__main__':
    dest=ROOT/'Tykvik.pyz'
    print(build(dest),dest.name)
