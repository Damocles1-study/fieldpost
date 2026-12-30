#!/usr/bin/env python3
"""Send an isolated browser backup through native Codable and back to the reader."""
import argparse,sys,os,subprocess,json,tempfile,math
from pathlib import Path
from playwright.sync_api import sync_playwright
from walk import Walk,A,D,S,check

def equivalent(a,b):
    if isinstance(a,dict):
        return set(a)==set(b) and all(equivalent(a[k],b[k])for k in a)
    if isinstance(a,list):
        return len(a)==len(b) and all(equivalent(i,j)for i,j in zip(a,b))
    if isinstance(a,float):return math.isclose(a,b,rel_tol=1e-14,abs_tol=1e-9)
    return a==b

def take(browser,original,directory,zone,engine,kind):
    preset=json.loads(original.read_bytes())
    returned=json.loads((directory/'fromWeb.json').read_bytes())
    # JSON sets may arrive in either order.
    for obj in (preset,returned):obj['marks'].sort()
    assert equivalent(preset,returned)
    ctx=browser.new_context(viewport={'width':392,'height':846},locale='en-GB',timezone_id=zone,
        device_scale_factor=1,accept_downloads=True,has_touch=True,reduced_motion='reduce')
    if engine!='webkit':ctx.set_offline(True)
    ctx.route('http*/**',lambda route:route.abort())
    n='trip'+kind+engine[:3]
    walk=Walk(ctx,A,n)
    batch=directory/'fromSwift.json'
    geometry=json.loads((directory/'geometry.json').read_bytes())
    walk.load(batch)
    result=walk.state()
    assert len(result['letters'])==len(geometry)==50
    source=json.loads(batch.read_bytes())
    assert equivalent(source['letters'],result['letters'])
    assert sorted(source['marks'])==sorted(result['marks'])
    assert equivalent(source['clippings'],result['clippings'])
    actual=walk.t.evaluate("""async()=>{
        const {data,nth,placement,cutSquare,handwriting,loadType,works}=pressProof
        await loadType()
        const rect=({x,y,w,h})=>[x,y,w,h]
        return data.letters.map(l=>{
          const pos=placement(l),work=works.find(a=>a.id===l.painting)
          return {position:rect(pos.target),source:rect(pos.source),stamp:rect(cutSquare(work,l.piece)),
                  date:pressProof.dateLine(l),stable:l.id,valid:handwriting(l).fits}
        })
    }""")
    delta=0
    for i,(a,b)in enumerate(zip(actual,geometry)):
        assert a.pop('valid'),(i,a)
        assert (a['date'],a['stable'])==(b['date'],b['stable'])
        for k in ['position','source','stamp']:
            delta=max(delta,max(abs(x-y)for x,y in zip(a[k],b[k])))
            assert equivalent(a[k],b[k]),(i,a,b)
    walk.load(batch)
    assert len(walk.state()['letters'])==50
    walk.clean()
    print(engine,zone,'50 letters / 150 rectangles. Largest deviation',delta,flush=True)
    ctx.close()

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('fromBrowser',type=Path,help='Use a synthetic *-letters.json made by walk.py')
    ap.add_argument('--webkit',action='store_true')
    opt=ap.parse_args()
    ex=D/'Build'/'exchange'
    if not ex.is_file():raise FileNotFoundError(ex)
    with sync_playwright()as pw,tempfile.TemporaryDirectory(prefix='fp-verify-') as bag:
        f=Path(bag)
        subprocess.run([ex,opt.fromBrowser,f],check=True,env={**os.environ,'TZ':'Pacific/Honolulu','FP_RESOURCES':str(D/'Assets')})
        engine=pw.webkit if opt.webkit else pw.chromium
        with engine.launch(**({} if opt.webkit else {'channel':'chrome'}))as browser:
            for i,zone in enumerate(['Pacific/Kiritimati','America/Los_Angeles']):
                take(browser,opt.fromBrowser,f,zone,engine.name,str(i))
if __name__=='__main__':main()
