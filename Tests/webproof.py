#!/usr/bin/env python3
"""Private gallery proofs with local Chromium. No network traffic."""
from pathlib import Path
import os,sys,json
from playwright.sync_api import sync_playwright
D=Path(__file__).resolve().parents[1]
A=D/'Build'/'Proof'/'寄景.html'
def settle(t):
    t.evaluate("""async()=>{
        await document.fonts.ready
        await Promise.all([...document.querySelectorAll('img')].filter(im=>im.loading!=="lazy").map(im=>im.decode().catch(()=>{})))
        await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))
    }""")
def shoot(browser,tags,scale=1,source=A):
    (D/'Proofs').mkdir(exist_ok=True)
    w,h=390,844
    common=dict(viewport={'width':w,'height':h},device_scale_factor=scale,locale='zh-CN',service_workers='block',color_scheme='light',reduced_motion='reduce',has_touch=True)
    ctx=browser.new_context(**common)
    ctx.set_offline(True)
    t=ctx.new_page()
    t.on('pageerror',lambda err:print('page',err))
    t.on('console',lambda k: print(k.type,k.text[:220])if k.type in ['warning','error']else None)
    t.goto(source.resolve().as_uri())
    if os.environ.get('SKETCH'):
        t.add_style_tag(path=D/'Build'/(os.environ['SKETCH']+'.css'))
    for q in tags:
        nm,x,y,kind,num,*options=q.split(':')
        w,h=int(x),int(y)
        t.set_viewport_size({'width':w,'height':h})
        t.evaluate("([k,n,o])=>pressProof.route(k,n,o)",[kind,int(num),options])
        settle(t)
        if kind=='compose':t.wait_for_selector('.wet-ink[data-ready="yes"]',timeout=3000)
        if 'wait'in options:t.wait_for_timeout(570)
        if 'idle'in options:t.wait_for_timeout(3000)
        dest=D/'Proofs'/(nm+'.png')
        if 'only'in options:t.locator('.spread').screenshot(path=dest)
        else:t.screenshot(path=dest,animations='disabled',full_page='full'in options)
        check=t.evaluate("""()=>[document.documentElement.scrollWidth-innerWidth,...[...document.querySelectorAll('[data-scroll]')].map(el=> [el.scrollWidth-el.clientWidth,el.scrollHeight-el.clientHeight])]""")
        print(nm,check,flush=True)
    ctx.close()
if __name__=='__main__':
    with sync_playwright() as pw:
        browser=pw.chromium.launch(channel='chrome',headless=True)
        shoot(browser,sys.argv[1:],float(os.getenv('DPR','1')))
        browser.close()
