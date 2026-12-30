#!/usr/bin/env python3
"""Exercise a freshly built, offline Fieldpost in an isolated browser context.
The same route works with the distributed file, without any test APIs.
"""
from pathlib import Path
import sys,os,json,traceback,argparse
from playwright.sync_api import sync_playwright
from webproof import A,D,settle
import pymupdf
from PIL import Image
P=D/'Proofs'
S=D/'Build'/'Walk'

def do(k):return '[data-do="'+k+'"]'
def check(v,*e):
    if not v:raise AssertionError(e)
class Walk:
    def __init__(self,ctx,src,channel,snaps=False):
        self.name=channel
        self.shot=snaps
        self.ctx=ctx
        self.t=t=ctx.new_page()
        self.errors=[]
        self.requests=[]
        self.mobile=t.viewport_size['width']<=719
        t.on('pageerror',lambda err:self.errors.append((str(err),str(err.stack)[:180])))
        t.on('console',lambda msg:self.errors.append(msg.text[:240]) if msg.type=='error' else None)
        t.on('request',lambda r:self.requests.append(r.url[:80]) if r.url.startswith('http') else None)
        t.set_default_timeout(5200)
        t.goto(src.absolute().as_uri(),timeout=42000)
        self.loc('#folio.screen-home').wait_for()
        settle(t)
    def loc(self,q):
        return self.t.locator(q).first
    def click(self,k,exact=False):
        n=self.loc(k if exact else do(k))
        if n.is_disabled():raise AssertionError('disabled '+k)
        n.click()
        self.clean()
    def screen(self,k):
        self.loc('#folio.screen-'+k).wait_for()
        self.clean()
    def clean(self):
        check(not self.errors and not self.requests,self.errors,self.requests)
    def state(self):
        raw=self.t.evaluate("() => localStorage.getItem('studio.borrowedlight.Fieldpost.v1')")
        return json.loads(raw) if raw else {}
    def snap(self,n):
        if self.shot:
            settle(self.t)
            self.t.wait_for_timeout(100)
            self.t.screenshot(path=P/(self.name+'-'+n+'.png'),animations='disabled')
    def drag(self,select,x,y,u,v):
        page=self.t
        b=self.loc(select).bounding_box()
        px=lambda i:b['x']+b['width']*i
        py=lambda j:b['y']+b['height']*j
        page.mouse.move(px(x),py(y))
        page.mouse.down()
        page.mouse.move(px(u),py(v),steps=8)
        page.mouse.up()
        self.clean()
    def file(self,button,name):
        path=S/(self.name+'-'+name)
        with self.t.expect_download(timeout=18000) as event:self.click(button)
        event.value.save_as(path)
        check(path.stat().st_size>200)
        self.clean()
        return path
    def wait_stored(self):
        self.t.wait_for_timeout(340)
        self.clean()
        return self.state()
    def load(self,path,valid=True):
        self.click('options')
        with self.t.expect_file_chooser() as event:self.click('load-pocket')
        event.value.set_files(str(path))
        if not valid:
            self.loc('#leaf.confirm').wait_for()
            check(not self.loc(do('merge')).is_visible())
            self.click('close')
            return
        self.loc('#leaf.confirm').wait_for()
        self.snap('merge')
        self.click('merge')
        self.screen('mail')
    def test(self):
        t=self.t;c=self.click;el=self.loc;shot=self.snap
        expect=lambda selector,value:check(el(selector).text_content().strip()==value,selector,el(selector).text_content(),value)
        count=lambda selector,n:check(t.locator(selector).count()==n,selector,n,t.locator(selector).count())
        print(self.name,'started',flush=True)
        shot('first')
        c('next');expect('h1','花间过桥')
        c('index');self.screen('index');count('.pair-link',24)
        c('visit:3');self.screen('home');expect('h1','水上归人')
        t.keyboard.press('ArrowLeft');expect('h1','花间过桥')
        c('language');check(t.locator('html').get_attribute('lang')=='en')
        c('search');self.screen('gallery')
        el('#find-gallery').fill('MonéT')
        check(6<t.locator('.painting-entry').count()<35)
        c('save:2')
        c('bookmarked');count('.painting-entry',1)
        shot('search')
        c('study:2');self.screen('study')
        c('accession:2');el('#leaf.accession').wait_for()
        shot('museum');count('#leaf a',2);t.keyboard.press('Escape')
        c('power:1');expect('.percent','133%')
        c('power:0');expect('.percent','100%')
        c('quiet');self.screen('quiet')
        c('next');expect('h1','Woman with a Parasol')
        c('save:2')
        c('back');self.screen('study')
        c('back');self.screen('gallery')
        c('clear-filters');count('.painting-entry',48)
        c('density')
        c('group:1')
        check(0<t.locator('.painting-entry').count()<48)
        c('group:0')
        c('study:1');self.screen('study')
        c('edges');check(el(do('edges')).get_attribute('aria-pressed')=='true')
        c('edges')
        el('.looking').dblclick()
        expect('.percent','250%')
        prev=el('.scope img').get_attribute('style')
        self.drag('.scope',.62,.56,.3,.22)
        check(el('.scope img').get_attribute('style')!=prev)
        c('power:0')
        c('compare:1');self.screen('compare')
        c('power:1');expect('.percent','133%')
        c('link');c('choose-glass');c('power:1');expect('.percent','167%')
        c('choose-glass');expect('.percent','133%')
        c('link');c('duo:overlay')
        self.drag('.comparison',.5,.52,.78,.49)
        check(76<=int(el('.comparison').get_attribute('aria-valuenow'))<=80)
        el('.comparison').press('Home');expect('.percent','0%')
        c('split:0');expect('.percent','50%')
        c('next');c('prev')
        shot('split')
        c('duo:side')
        c('study:1');c('cut:1');self.screen('cut')
        print(self.name,'full work, gallery, modes and crop',flush=True)
        c('motif:1');expect('h1','Red wildflowers')
        self.drag('.finder',.1,.2,.34,.54)
        expect('h1','Custom')
        part=el('.window').bounding_box()
        self.drag('.window',.94,.94,1.22,1.22)
        t.wait_for_timeout(110)
        check(el('.window').bounding_box()['width']>part['width'],part,el('.window').bounding_box())
        c('scale:-1');el('.finder').press('ArrowLeft')
        shot('stamp')
        stamp=self.file('stamp-file','stamp.png')
        with Image.open(stamp)as m:
            check(m.size==(1200,1410) and m.mode=='RGBA' and m.info['Software']=='Fieldpost')
        c('start-letter');self.screen('compose')
        el('.wet-ink[data-ready]').wait_for()
        c('format:postcard');c('flip')
        check(not el('.drag-art').is_visible())
        c('flip')
        check(el('.drag-art').is_visible())
        c('fit')
        c('resize-paper:1')
        self.drag('.drag-art',.45,.55,.81,.38)
        el('#card-to').fill("Café · Eve")
        check(not el('.drag-art').is_visible())
        message='云向左。\nA quiet turn at 5 < 6 & “7”.'
        el('#card-message').fill(message)
        el('#card-from').fill("林")
        c('stock:blue');c('letter-type:brush');c('caption:0')
        check(el('#card-message').input_value()==message)
        c('language');self.screen('compose')
        el('#card-date').fill('2024-02-29');el('#card-date').press('Tab')
        el('#is-dated').uncheck(force=True)
        check(not el('#card-date').is_visible())
        el('#is-dated').check(force=True)
        c('suggest');c('close')
        check(el('#card-message').input_value()==message)
        el('#card-message').fill("河"*420)
        check(el(do('outputs:current')).is_disabled())
        shot('overset')
        el('#card-message').fill(message)
        check(not el(do('outputs:current')).is_disabled())
        c('cut:1')
        c('motif:2');c('accept-stamp');self.screen('compose')
        el('.wet-ink[data-ready]').wait_for()
        c('check-proof');el('.press-proof canvas').wait_for()
        c('peek-back')
        shot('preview')
        c('#leaf [data-do="outputs:current"]',True)
        el('.leaf.outputs').wait_for()
        shot('output')
        path=self.file('file:current:pdf','two.pdf')
        with pymupdf.open(path)as f:check(len(f)==2 and not f.is_repaired)
        c('keep-letter');self.screen('study')
        c('back');self.screen('compare')
        c('back');self.screen('study')
        c('back');self.screen('gallery')
        c('mail');self.screen('mail')
        lab=self.wait_stored()
        check(len(lab['letters'])==1,lab)
        n=lab['letters'][0]
        check(n['paperDay']==20240229,n['paperDay'])
        check(n['lang']==0 and n['message']==message and n['from']=='林')
        check(n['piece']['label'][0]=='厚云' and n['focus']['zoom']>1,n)
        check(lab['clippings']['436535']['label'][0]=='自取')
        i=n['id']
        c('search');el('#find-mail').fill('Café');count('.filed',1)
        el('#find-mail').fill('nope');count('.filed',0)
        c('all-mail');count('.filed',1)
        c('letter-menu:'+i);shot('stored');c('duplicate:'+i)
        count('.filed',2)
        c('options');shot('preferences')
        c('backup');shot('backup')
        backup=self.file('save-backup','letters.json')
        raw=json.loads(backup.read_bytes())
        check(raw==self.state())
        c('letter-menu:'+i);c('discard:'+i);shot('remove')
        c('discard-now:'+i);count('.filed',1)
        c('undo');count('.filed',2)
        c('letter-menu:'+i);c('discard:'+i);c('discard-now:'+i)
        self.load(backup);count('.filed',2)
        c('write:'+i);el('#card-message').fill('数清楚了。')
        c('keep-letter');self.screen('mail')
        # The previous text still exists as the copy, so no third item yet.
        self.load(backup);count('.filed',2)
        j=next(v['id'] for v in self.state()['letters'] if v['id']!=i)
        c('write:'+j);el('#card-message').fill('原有两份，都已经改写。')
        c('keep-letter');self.screen('mail')
        self.load(backup);count('.filed',4)
        self.load(backup);count('.filed',4)
        backup_bad=S/(self.name+'-damaged.json')
        backup_bad.write_text('{"version":1}')
        self.load(backup_bad,False)
        count('.filed',4)
        c('options');c('skin:dark');el('#reading-size').check(force=True)
        c('tips');shot('about')
        c('font-rights');count('#leaf details',3)
        c('close')
        self.wait_stored()
        t.reload(timeout=42000)
        self.screen('home')
        check('night'in el('html').get_attribute('class')and'large'in el('html').get_attribute('class'))
        c('mail');count('.filed',4)
        shot('after')
        self.clean()
        print(self.name,'passed. No web requests.',flush=True)

def exercise(engine,src,channel,width,height,shots):
    options={'channel':'chrome'} if engine.name=='chromium'else {}
    with engine.launch(headless=True,**options)as b:
        ctx=b.new_context(viewport={'width':width,'height':height},device_scale_factor=1,locale='zh-CN',has_touch=True,
                          reduced_motion='reduce',accept_downloads=True,color_scheme='light',service_workers='block',timezone_id='Asia/Shanghai')
        # WebKit's offline mode blocks file:// too. Reject all network URLs explicitly.
        if engine.name!='webkit':ctx.set_offline(True)
        ctx.route('http*/**',lambda route:route.abort())
        walk=Walk(ctx,src,channel,shots)
        try:
            walk.test()
        except:
            print('Stopped',channel,'errors',walk.errors)
            walk.t.screenshot(path=P/(walk.name+'-stop.png'))
            raise
        finally:ctx.close()
if __name__=='__main__':
    S.mkdir(exist_ok=True,parents=True);P.mkdir(exist_ok=True)
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--engine',choices=['chromium','webkit','firefox'],default='chromium')
    ap.add_argument('--size',default='393x852')
    ap.add_argument('--shots',action='store_true')
    ap.add_argument('--file',type=Path,default=A)
    opt=ap.parse_args()
    w,h=(int(v)for v in opt.size.split('x'))
    with sync_playwright()as pw:
        exercise(getattr(pw,opt.engine),opt.file,opt.engine[:3]+str(w),w,h,opt.shots)
