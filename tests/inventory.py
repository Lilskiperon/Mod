from pathlib import Path
from tempfile import TemporaryDirectory
import sys
import zipfile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from tools.inventory import scan
with TemporaryDirectory() as tmp:
    root=Path(tmp)
    (root/'save').mkdir()
    (root/'save/secret.lua').write_text('reward')
    (root/'broken.kfs').write_bytes(b'unknown')
    with zipfile.ZipFile(root/'test.kfs','w') as archive:
        archive.writestr('scripts/battle.lua','-- fixture\n-- victory\n-- unit\n-- campaign\n')
        archive.writestr('units/unit.atom','sample')
    report=scan(root)
    assert 'secret' not in report and 'fixture' not in report
    assert 'итоги боя | 2' in report and 'армия | 3' in report and 'кампания | 4' in report
    assert 'не удалось прочитать' in report and 'unit.atom' in report
    assert not (root/'scripts').exists()
    print('Inventory checks passed')
