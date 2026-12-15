"""Generate docs/tykvik.gif using only converted BMA/BSA models and their DDS palettes."""
import base64,json,shutil,subprocess,sys,tempfile
from pathlib import Path
from playwright.sync_api import sync_playwright
from native_model import load,dump,ROOT

assets=ROOT/'wotn/assets'
reverse=Path(sys.argv[1]).resolve()/'bma_to_glb.py'
def run(*cmd):
    subprocess.run(list(map(str,cmd)),check=True,stdout=subprocess.DEVNULL)
def encode(blob):
    return base64.b64encode(blob).decode()
with tempfile.TemporaryDirectory() as d:
    d=Path(d)
    run(ROOT/'node_modules/.bin/esbuild',ROOT/'tools/native_preview.js','--bundle','--outfile='+str(d/'show.js'))
    forms=[]
    for n,animations in [(1,['idle','run','guard']),(3,['idle','strike','shoot']),(5,['idle','cast','hurt'])]:
        form={}
        run('magick',assets/f'zharik_{n}_diff.dds','-strip',d/'palette.png')
        for action in animations:
            run(sys.executable,reverse,assets/f'zharik_{n}.bma',d/'mesh.glb','--bsa',assets/f'zharik_{action}.bsa',
                '--fps',24,'--game-scale',1.25,'--anim-game-scale',1.25)
            doc,buf=load(d/'mesh.glb')
            doc['images'][0]['uri']='data:image/png;base64,'+encode((d/'palette.png').read_bytes())
            dump(d/'ready.glb',doc,buf)
            form[action]=encode((d/'ready.glb').read_bytes())
        forms.append(form)
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("chromium"),args=['--enable-unsafe-swiftshader'])
        page=browser.new_page()
        page.on('pageerror', lambda e:print(e))
        page.add_script_tag(path=str(d/'show.js'))
        page.evaluate('data=>window.make(data)',forms)
        for i in range(84):
            (d/f'{i:03}.png').write_bytes(base64.b64decode(page.evaluate('i=>window.frame(i)',i)))
        browser.close()
    run('ffmpeg','-loglevel','error','-y','-framerate',16,'-i',d/'%03d.png','-filter_complex',
        'split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3',
        '-loop',0,ROOT/'docs/tykvik.gif')
