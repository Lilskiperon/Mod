"""Run from repository root with Python Playwright and Chromium."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import shutil
from threading import Thread
from playwright.sync_api import sync_playwright

class OnlyHTML(SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path!='/Zharik.html':
            self.send_error(404)
            return
        super().do_GET()

server=ThreadingHTTPServer(('127.0.0.1',0),partial(OnlyHTML,directory=str(Path.cwd())))
Thread(target=server.serve_forever,daemon=True).start()
try:
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("chromium"),args=['--enable-unsafe-swiftshader'])
        p=browser.new_page(viewport={"width":1400,"height":1000},reduced_motion="reduce")
        errors=[]
        p.on("pageerror",lambda e: errors.append(str(e)))
        p.on("console",lambda m: errors.append(m.text[:400]) if m.type in ('warning','error') and 'GL Driver' not in m.text else None)
        p.set_default_timeout(7000)
        url='http://127.0.0.1:%s/Zharik.html'%server.server_port
        p.goto(url)
        def cmd(key):
            p.locator('[data-cmd="'+key+'"]').first.click()
            assert not errors,errors
        def text(selector): return p.locator(selector).inner_text()
        def screen(name):
            if os.environ.get('ZHARIK_SCREENSHOTS'):
                p.screenshot(path=str(Path(os.environ['ZHARIK_SCREENSHOTS'])/(name+'.png')),full_page=True)
        p.wait_for_selector('#stage[data-model="1"]')
        screen('solo')
        p.check('#hard')
        assert '203 зол.' in text('#page')
        p.uncheck('#hard')
        assert 'Тыквик' in text('.hero') and p.locator('#slot').is_disabled()
        cmd('start-1')
        assert 'Союзник' not in text('#page')
        p.get_by_role('button',name='Янтарная буря').click()
        assert 'Раунд 2' in text('#page')
        screen('solo-round')
        for _ in range(10):
            if p.locator('[data-cmd="auto"]').count()==0:
                break
            cmd('auto')
        assert 'Победа' in text('#page') and '150 зол.' in text('#wallet')
        assert 'Всего 70' in text('#wallet')
        cmd('tab-4')
        screen('forge')
        cmd('smith-storm')
        cmd('cancel')
        assert '150 зол.' in text('#wallet')
        cmd('smith-storm')
        cmd('confirm')
        assert '0 зол.' in text('#wallet')
        cmd('tab-0')
        cmd('add-K1')
        cmd('buy')
        assert '30 опыта' in text('#wallet')
        p.reload()
        p.wait_for_selector('#wallet h3')
        assert '30 опыта' in text('#wallet') and '85%' in text('#page')
        cmd('start-4')
        cmd('stop')
        assert 'Всего 70' in text('#wallet') and '0 зол.' in text('#wallet')
        p.set_viewport_size({'width':390,'height':844})
        screen('solo-mobile')
        for i in range(6):
            cmd('tab-'+str(i))
            assert p.evaluate('document.documentElement.scrollWidth <= innerWidth'),i
        p.set_viewport_size({'width':1400,'height':1000})
        p.select_option('#mode','sandbox')
        p.wait_for_selector('#stage[data-model="5"]')
        screen('desktop')
        for n in (1,3,5):
            cmd('form-'+str(n))
            p.wait_for_selector('#stage[data-model="'+str(n)+'"]')
        for clip in ['Run','Cast','Strike','Shoot','Guard','Hurt','Fall','Idle']:
            p.select_option('#clip',clip)
        cmd('add-K1')
        cmd('add-K3')
        assert '1090' in text('#wallet')
        cmd('clear')
        cmd('tab-1')
        cmd('add-hp')
        cmd('buy')
        assert '3779' in text('#numbers')
        p.reload()
        p.wait_for_selector('#wallet h3')
        p.select_option('#mode','sandbox')
        assert '1180' in text('#wallet')
        cmd('tab-3')
        for index,hp in [(1,'5153'),(2,'3435'),(4,'4809'),(5,'4809'),(3,'3435')]:
            cmd('preset-'+str(index))
            cmd('confirm')
            assert hp in text('#numbers'),text('#numbers')
        assert '529–742' in text('#numbers')
        cmd('tab-2')
        cmd('ready-S6')
        cmd('ready-S6')
        cmd('tab-5')
        cmd('start-3')
        cmd('step-1')
        assert 'Раунд 2' in text('#page')
        cmd('auto')
        screen('battle')
        cmd('stop')
        p.select_option('#mode','new')
        p.check('#full')
        cmd('meet-yes')
        assert 'В семечке' in text('#slot')
        p.click('#slot')
        cmd('confirm')
        cmd('branch-2')
        cmd('add-S1')
        cmd('buy')
        cmd('tab-4')
        p.fill('#L','2000')
        p.locator('#L').blur()
        p.fill('#power','15000')
        cmd('win')
        assert 'Всего 74' in text('#wallet')
        p.select_option('#mode','legacy')
        p.check('#late')
        cmd('meet-no')
        assert 'Всего 420' in text('#wallet')
        p.select_option('#mode','sandbox')
        assert '529–742' in text('#numbers')
        p.set_viewport_size({'width':390,'height':844})
        screen('mobile')
        for i in range(6):
            cmd('tab-'+str(i))
            assert p.evaluate('document.documentElement.scrollWidth <= innerWidth'),i
        assert not errors,errors
        browser.close()
        print('Browser checks passed')
finally:
    server.shutdown()
