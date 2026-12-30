#!/usr/bin/env python3
"""Offline checks for new artwork, type coverage, and colours used on blank paper.
This checks source values, not every rendered pixel, assistive device, or reading condition.
"""
from pathlib import Path
import collections, json, re
from urllib.parse import urlparse
from fontTools.ttLib import TTFont
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'Assets'
W=ROOT/'Web'
def luminosity(hexcode):
    assert re.fullmatch('[0-9A-Fa-f]{6}',hexcode)
    def linear(c):
        n=int(c,16)/255
        return n/12.92 if n<=.04045 else ((n+.055)/1.055)**2.4
    return sum(k*linear(hexcode[i:i+2]) for i,k in [(0,.2126),(2,.7152),(4,.0722)])
def ratio(ink,paper):
    a,b=sorted((luminosity(v) for v in (ink,paper)))
    return (b+.05)/(a+.05)
def check():
    data=(A/'Catalog.json').read_text(encoding='utf8')
    collection=json.loads(data)
    works=collection['works']
    scenes=collection['scenes']
    assert len({w['id']for w in works})==len(works)==2*len(scenes)==48
    institutions=collections.Counter()
    for i,w in enumerate(works):
        assert w['number']==i+1
        for k in ['artist','name','museum','date','alt']:
            assert len(w[k])==2 and all(s.strip()for s in w[k]),(i,k)
        assert all(w[k].strip() for k in ['title','numberInCollection','license','credit'])
        for k in ['source','rights']:
            url=urlparse(w[k])
            assert url.scheme=='https' and url.hostname
        institutions[w['museum'][1]]+=1
        assert len(w['details'])==3
        assert all(0<=q<=1 for q in w['centre']) and len(w['centre'])==2
        for info in w['details']:
            assert len(info['label'])==2 and all(t.strip()for t in info['label'])
            assert .06<=info['side']<=1
            r=info['side']*min(w['width'],w['height'])/2
            for x,d in [('x',w['width']),('y',w['height'])]:
                assert r-3 <= info[x]*d <= d-r+3,(i,x)
        for size in ['Art','Preview']:
            with Image.open(A/size/(w['id']+'.webp'))as im:
                assert im.format=='WEBP'
                im.load()
                if size=='Art':assert im.size==(w['width'],w['height'])
                else:
                    assert max(im.size)<=720
                    assert abs(im.width/im.height-w['width']/w['height'])<.015
    print(institutions)
    readings=collections.defaultdict(list)
    for i,s in enumerate(scenes):
        assert s['number']==i+1 and s['first']==works[2*i]['id'] and s['second']==works[2*i+1]['id']
        for k in ['heading','verse','group','note']:
            assert len(s[k])==2 and all(v.strip() for v in s[k])
        assert all(len(v.splitlines())==2 for v in s['heading'])
        x,y,w,h,a,b=s['crop']
        assert min(x,y,a,b)>=0 and max(a,b)<=1 and w>0 and h>0 and x+w<=1.000001 and y+h<=1.000001
        for j in range(2):
            for q in range(2):
                text=s['folio'][j][q]
                short=s['narrowFolio'][j][q]
                gap=' ' if q else ''
                assert text.replace('\n',gap)==short.replace('\n',gap)
                assert '~'not in text+short and '|'not in text+short
        paper=s['background']
        colour=s['accent']
        for k,c,p in [('accent',colour,paper),('button','FFFFFF',colour),('Mac caption','656459',paper),
                      ('web caption','626156',paper),('body','202620',paper)]:
            readings[k].append(ratio(c,p))
    for k,values in readings.items():
        print(k,'lowest',round(min(values),3),'in view',values.index(min(values))+1)
        assert min(values)>=4.5
    text=data+''.join(p.read_text(encoding='utf-8')for p in W.glob('*.js'))
    han=set(map(ord,re.findall(r'[\u3400-\u9fff\U00020000-\U000323af]',text)))
    for family in ['fp-book','fp-brush']:
        with TTFont(A/'Font'/(family+'.woff2')) as face:
            missing=han-set(face.getBestCmap())
            assert not missing,(family,''.join(map(chr,missing)))
            print(family,len(han),'distinct Han characters covered')
    print('48 works · 144 details · 96 captions · 96 image files')
if __name__=='__main__':check()
