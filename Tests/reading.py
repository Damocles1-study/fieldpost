#!/usr/bin/env python3
"""Check the exact breaks, letters and punctuation on all 720 signed presets.
Try preferred families and an independent pass with the embedded web fonts.
"""
import argparse, json
from playwright.sync_api import sync_playwright
from webproof import A, D, settle
from pathlib import Path

def inspect(t, backup):
    return t.evaluate(r"""async offlineFaces=>{
      const f=pressProof
      await f.loadType()
      if(offlineFaces) Object.assign(f.legend,{song:'"FP Book"',black:'"FP Book"',brush:'"FP Brush"',roman:'"Newsreader"',italic:'"Newsreader"'})
      const close={'︒':'。','︐':'，','︑':'、','︕':'！','︖':'？','︓':'：','︔':'；'}
      const proofs=[]
      for(const a of f.works)for(const lang of [0,1]){
        const scene=f.scenes[Math.floor((a.number-1)/2)]
        const side=(a.number-1)%2
        const long=scene.folio[side][lang],short=scene.narrowFolio[side][lang]
        for(const format of ['portrait','letter','postcard'])for(const script of (lang?['book','brush']:['book','brush','columns'])){
          const l={...f.newCard(a),lang,format,script,message:long}
          l.to=lang?'Dear June,':'阿禾，'
          l.from=lang?'Julian':'远舟'
          const q=f.handwriting(l)
          const columns=[]
          let x=null
          for(const r of q.runs){
            if(script!=='columns'||r.x!==x){x=r.x;columns.push('')}
            columns[columns.length-1]+=close[r.text]??r.text
          }
          const body=columns.slice(1,-1).join('\n')
          const choice=body===long?'long':body===short?'short':'auto'
          const okay=q.fits&&l.message===long&&body.replace(/\s/g,'')===long.replace(/\s/g,'')
          proofs.push({work:a.number,lang,script,format,size:q.size,okay,choice,body})
        }
      }
      return proofs
    }""",backup)

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--webkit',action='store_true')
    ap.add_argument('--file',type=Path,default=A)
    args=ap.parse_args()
    with sync_playwright()as pw:
        engine=pw.webkit if args.webkit else pw.chromium
        with engine.launch(**({} if args.webkit else {'channel':'chrome'}))as browser:
            ctx=browser.new_context(locale='zh-CN')
            ctx.route('http*/**',lambda route:route.abort())
            t=ctx.new_page()
            t.goto(args.file.resolve().as_uri(),timeout=40000)
            settle(t)
            for backup,name in [(False,'preferred'),(True,'bundled')]:
                table=inspect(t,backup)
                path=D/'Build'/('reading-'+engine.name+'-'+name+'.json')
                path.write_text(json.dumps(table,ensure_ascii=False,indent=1)+'\n',encoding='utf8')
                unknown=[r for r in table if r['choice']=='auto']
                wrong=[r for r in table if not r['okay']]
                print(engine.name,name,'total',len(table),'alternate',sum(r['choice']=='short'for r in table),
                      'automatic reflow',len(unknown),'missing or changed',len(wrong),flush=True)
                if unknown:print(unknown[:3])
                assert len(table)==720 and not wrong,wrong[:2]
                assert not unknown,unknown[:2]

if __name__=='__main__':
    main()
