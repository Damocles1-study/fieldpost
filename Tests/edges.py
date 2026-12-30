#!/usr/bin/env python3
"""Run responsive, keyboard and field checks on a standalone edition.
With --every, walk all twenty-four encounters at each chosen width.
"""
import argparse
from webproof import A,settle
from walk import check
from editions import opened
from playwright.sync_api import sync_playwright
from pathlib import Path
def geometry(a,every=False):
    p=a.t
    def size(w,h):
        p.set_viewport_size(dict(width=w,height=h))
        # Playwright WebKit may finish two animation frames before dispatching resize.
        p.wait_for_timeout(150)
        settle(p)
    def active(selector):
        check(p.evaluate("q=>document.activeElement.matches(q)",selector),selector,p.evaluate("document.activeElement.outerHTML.slice(0,110)"))
    def overflow():
        return p.evaluate("()=>[...document.querySelectorAll('[data-scroll]')].map(v=>v.scrollWidth-v.clientWidth)")
    def resize_read(w,h):
        size(w,h)
        return a.loc('.comparison').evaluate("e=>[e.clientWidth,e.clientHeight,e.getAttribute('aria-valuenow')]")
    c=a.click
    val=a.loc
    # Three controls open one painting. Focus should go to the one that was used.
    for q in ['.signature','.hero-photo','.caption .actions [data-do^="study"]']:
        val(q).focus()
        p.keyboard.press('Enter');a.screen('study')
        p.keyboard.press('Escape');a.screen('home');active(q)
    for w,h,key in [(930,620,'/'),(930,620,'Control+f'),(375,812,''),(820,1080,'')]:
        size(w,h)
        if key:p.keyboard.press(key)
        else:c('search')
        a.screen('gallery')
        active('#find-gallery')
        p.keyboard.type('Monet')
        check(val('#find-gallery').input_value()=='Monet')
        check(p.locator('.painting-entry').count()==12)
        check(max(overflow())<=1,overflow(),w)
        p.keyboard.press('Enter');a.screen('study')
        c('back');a.screen('gallery');active('#find-gallery')
        c('home');a.screen('home')
    print('Search and keyboard focus OK',flush=True)
    size(930,620)
    c('language');c('compose:1')
    settle(p)
    msg=val('#card-message')
    check(msg.evaluate("e=>e.scrollHeight<=e.clientHeight+1"),msg.evaluate("e=>[e.scrollHeight,e.clientHeight]"))
    c('format:postcard')
    check(max(overflow())<=1,overflow())
    base=msg.input_value()
    for field in ('to','from','message'):
        q=val('#card-'+field)
        q.fill('W'*(500 if field=='message' else 165))
        problem=p.locator('[aria-invalid="true"]')
        check(problem.count()==1 and problem.first.get_attribute('id')=='card-'+field,field,problem.count())
        check(q.get_attribute('aria-describedby')=='fit-advice')
        q.fill(base if field=='message'else '')
        check(not problem.count())
    c('back');a.screen('home')
    print('Editor height and invalid field association OK',flush=True)
    size(820,905)
    c('compare:1');c('duo:overlay')
    seam=val('.comparison')
    for w,h in [(1300,540),(820,905),(375,812),(1024,600),(1080,1200)]:
        seam.focus()
        p.keyboard.press('ArrowRight')
        fraction=seam.get_attribute('aria-valuenow')
        resize=resize_read(w,h)
        check(fraction==resize[-1],fraction,resize)
        active('.comparison')
        c('duo:side');c('duo:overlay');fresh=resize_read(w,h)
        check(all(abs(aa-bb)<=1 for aa,bb in zip(resize[:2],fresh[:2])),w,h,resize,fresh)
    c('back');a.screen('home')
    print('Live overlay sizing, focus and divider OK',flush=True)
    c('options')
    val('#reading-size').check(force=True)
    c('close')
    checks=0
    def check_turn(i,w):
        nonlocal checks
        p.wait_for_function("x=>document.querySelector('.spread')?.dataset.view===String(x)",arg=i)
        values=p.evaluate("""()=>{
            const $=q=>document.querySelector(q)
            const edge=q=>$(q).getBoundingClientRect()
            const turns=edge('.number'),stick=edge('.side-stamp'),keep=edge('.calls .keep')
            const area=$('.wander')
            area.scrollTop=area.scrollHeight
            const rect=area.getBoundingClientRect()
            const points=[]
            for(const place of ['.number','.calls .keep','.calls .primary','.calls .text-button']){
              const el=$(place)
              if(!el.offsetWidth)continue
              const v=edge(place)
              if(v.right>innerWidth-3||v.left<3)points.push([place,v.left,v.right])
              for(const y of [v.top+6,v.top+v.height/2,v.bottom-6]){
                if(y<rect.top+1||y>rect.bottom-1)continue
                const hit=document.elementFromPoint(v.left+v.width/2,y)?.closest('[data-do]')
                if(el!==hit)points.push([place,'blocked',hit?.dataset.do,y,rect.bottom,v.top,v.bottom])
              }
            }
            return {over:area.scrollWidth-area.clientWidth,gap:keep.width?turns.top-stick.bottom:null,points}
        }""")
        check(values['over']<=1 and not values['points'],w,i,values)
        check(values['gap'] is None or values['gap']>=2,w,i,values)
        checks+=1
    for w in (320,360,370,371,375,390,405,410,414,430,533,600,768,820,834,1024):
        size(w,812 if w<500 else 1080 if w<834 else 1370)
        check_turn(1,w)
    for lang,large in ((1,True),(1,False),(0,False),(0,True)):
        if not lang and not large:c('language')
        if (lang and not large)or(not lang and large):
            c('options');p.locator('#reading-size').set_checked(large,force=True);c('close')
        for w,h in ([(320,568),(375,812),(390,844),(430,932),(600,1080),(768,960),(820,1080),(1024,1370)] if every else [(375,812),(820,1080)]):
            size(w,h)
            if every:
                for i in range(1,25):
                    check_turn(i,w)
                    p.keyboard.press('ArrowRight')
            else:
                c('index');c('visit:13');a.screen('home');settle(p)
                check_turn(13,w)
                c('index');c('visit:1');a.screen('home')
            a.clean()
    print(checks,'compositions, regions and hit tests OK',flush=True)
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--file',type=Path,default=A)
    parser.add_argument('--webkit',action='store_true')
    parser.add_argument('--every',action='store_true')
    args=parser.parse_args()
    with sync_playwright()as pw:
        engine=pw.webkit if args.webkit else pw.chromium
        with engine.launch(headless=True,**({} if args.webkit else {'channel':'chrome'}))as b:
            print(engine.name,b.version)
            ctx,a=opened(b,args.file)
            try:geometry(a,args.every)
            finally:ctx.close()
