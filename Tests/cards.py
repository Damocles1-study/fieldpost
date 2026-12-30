#!/usr/bin/env python3
"""Exercise the offline press. No live galleries or network requests."""
from pathlib import Path
import sys,os,subprocess,io
from playwright.sync_api import sync_playwright
from PIL import Image
import pymupdf
from webproof import A,D,settle

def notes(t):
    v=t.evaluate("""async()=>{
      const f=pressProof
      await f.loadType()
      const faces=['book','brush','columns'],formats=['letter','portrait','postcard']
      const fails=[],sizes={}
      let count=0
      let limit=0
      for(const a of f.works){
        for(const lang of [0,1]){
          f.data.locale=lang
          for(const script of lang?faces.slice(0,2):faces)for(const format of formats){
            const l={...f.newCard(a),format,script}
            if(lang){l.from='Alice';l.to='Dear Louise,'}else{l.from='林';l.to='阿禾'}
            const q=f.handwriting(l)
            if(!q.fits)fails.push([a.number,lang,script,format])
            sizes[q.size]=(sizes[q.size]||0)+1
            count++
            if(q.fits&&q.size===0)limit++
          }
        }
      }
      const special=[]
      for(const [msg,script] of [
        ['留给你，\\n这束光。','columns'],['Café + 海上 E\\u0301té\\nQ1 笺。','columns'],['It’s May!\\n从早到晚','brush'],
        ['一颗树\\n🦔  Jun 8','book'],['𠮷野家\\n「月」','columns'],['\\n\\n  \\n','book'],['x'.repeat(6001),'brush'],['长'.repeat(900),'book']]){
        const l={...f.newCard(f.works[0]),message:msg,lang:0,script}
        const r=f.handwriting(l)
        special.push([r.fits,r.runs.map(u=>u.text).join('|')])
      }
      return {faces:f.legend,count,fails,sizes,special,limit}
    }""")
    print(v)
    assert v['count']==720 and v['special'][-1][0] is False and v['special'][-2][0] is False
    assert not v['fails'] and not v['limit']
    assert all(ok for ok,_ in v['special'][:-2])

def obtain(t,name,method):
    with t.expect_download(timeout=25000) as dl:
        t.evaluate(method)
    path=D/'Proofs'/name
    dl.value.save_as(path)
    assert path.is_file()
    return path

def verify(path,pages,mode):
    with pymupdf.open(path)as pdf:
        assert not pdf.is_repaired and len(pdf)==pages
        assert 'http' in pdf.metadata['subject']
        for i,page in enumerate(pdf):
            rect=page.rect
            size=tuple(round(v*25.4/72,2)for v in [rect.width,rect.height])
            assert size=={'portrait':(105,148),'sheet':(210,297)}.get(mode,(148,105)),(path,size)
            assert len(page.get_images(full=True))>=1
            page.get_pixmap(dpi=134).save(path.with_suffix('').as_posix()+'-'+str(i)+'.png')
    print(path.name,pages,size)

def inspect_png(path,target,dpi):
    im=Image.open(path)
    im.verify()
    im=Image.open(path)
    assert im.size==target and abs(im.info['dpi'][0]-dpi)<.01
    assert im.text['Software']=='Fieldpost'and 'http'in im.text['Description']
    if dpi==300:assert im.mode=='RGBA' and im.getpixel((42,0))[3]<10
    im.thumbnail((920,1070))
    im.save(path.with_name(path.stem+'-proof.png'))
    print(path.name,target,im.info.get('dpi'),im.text['Title'][:38],path.stat().st_size,flush=True)

def prints(t):
    x=obtain(t,'loose.png','''async()=>{
      const f=pressProof,a=f.works[0]
      await f.offerStamp(a,a.details[0])
    }''')
    inspect_png(x,(1200,1410),300)
    for j,(k,lang,form,style,tint)in enumerate([(1,0,'letter','book','rice'),(13,0,'portrait','columns','sage'),
            (18,1,'postcard','brush','night'),(2,1,'letter','book','blue'),(7,0,'portrait','book','pink'),(5,0,'postcard','columns','rice')]):
        t.evaluate('''([k,lang,format,script,stock])=>{
          const f=pressProof
          f.data.locale=lang
          window.copy={...f.newCard(f.nth(k)),format,script,stock,to:lang?"Dear Louise,":"阿禾",from:lang?"Alice":"林",paperDay:20261228}
        }''',[k,lang,form,style,tint])
        for how in ('png','pdf','sheet'):
            base='web'+str(j+1)+how+('.png' if how=='png'else'.pdf')
            p=obtain(t,base,"async()=>{const f=pressProof;await f.offerDownload('"+base+"',()=>f.makeCard(copy,'"+how+"'))}")
            if how=='png':
                expected={'portrait':(2100,2960),'letter':(2960,2100),'postcard':(2960,4200)}[form]
                inspect_png(p,expected,508)
            else:verify(p,2 if how=='pdf'and form=='postcard'else 1,'sheet'if how=='sheet'else form)
def browser_study(engine):
    (D/'Proofs').mkdir(exist_ok=True)
    errors=[]
    options={'channel':'chrome'} if engine.name=='chromium'else {}
    with engine.launch(headless=True,**options)as b:
        ctx=b.new_context(viewport={'width':1000,'height':864},device_scale_factor=1,locale='zh-CN',accept_downloads=True)
        if engine.name!='webkit':ctx.set_offline(True)
        ctx.route('http*/**',lambda route:route.abort())
        t=ctx.new_page()
        t.on('pageerror',lambda err:errors.append(str(err)))
        t.on('console',lambda msg: print('console',msg.text[:200]) if msg.type=='error'else None)
        t.goto(A.resolve().as_uri())
        settle(t)
        notes(t)
        if '--skip'not in sys.argv:prints(t)
        assert not errors,errors
if __name__=='__main__':
    with sync_playwright()as pw:
        browser_study(pw.webkit if '--webkit'in sys.argv else pw.firefox if '--firefox'in sys.argv else pw.chromium)
