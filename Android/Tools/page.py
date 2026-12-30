#!/usr/bin/env python3
"""Build the reader. Images and type will be served separately from the APK."""
from pathlib import Path
import json, re
D=Path(__file__).resolve().parents[1]
A=D.parent/'Assets'
W=D/'Web'
STYLES=('ink','home','wall','study','cut','letters','adjust','device')
CODE=('device','collection','living','symbols','common','wander','wall','viewer','cut','typeset','press','letters','actions','begin')
FAMILIES={'news-R':('Newsreader','normal','200 800'),'news-I':('Newsreader','italic','200 800'),
          'fp-book':('FP Book','normal','400'),'fp-brush':('FP Brush','normal','400')}
def json_text(obj):
    return json.dumps(obj,ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
def physical(css):
    # The UI is always horizontal LTR (ink on the canvas may be vertical).
    # Android 11's original WebView has longhand logical properties but no
    # two-edge shorthands. Preserve the cascade by resolving them at build time.
    def declaration(m):
        prop,axis,raw=m.groups()
        prefix='' if prop=='inset' else prop+'-'
        ends=('left','right') if axis=='inline' else ('top','bottom')
        depth=0
        pair=[raw,raw]
        for i,s in enumerate(raw):
            if s=='(': depth+=1
            if s==')': depth-=1
            if depth==0 and s==' ':
                pair=[raw[:i],raw[i+1:]]
                break
        return ';'.join(prefix+k+':'+v for k,v in zip(ends,pair))
    css=re.sub(r'(?<![-\w])(padding|margin|inset)-(block|inline):([^;}]+)',declaration,css)
    return re.sub(r'(?<![-\w])inset:0(?=[;}])','top:0;right:0;bottom:0;left:0',css)

def build(out):
    atlas=json.loads((A/'Catalog.json').read_bytes())
    assert len(atlas['works'])==len(atlas['scenes'])*2==48
    names=[a['id'] for a in atlas['works']]
    assert len(set(names))==48 and all(re.fullmatch(r'[\w-]+',name) for name in names)
    licences={f.stem:f.read_text('utf-8') for f in sorted((A/'License').glob('*.txt'))}
    assert len(licences)==3
    fonts=[]
    for k,(face,style,weight) in FAMILIES.items():
        assert (A/'Font'/(k+'.woff2')).is_file()
# Variable axis ranges are kept in the source fonts.
        fonts.append("@font-face{font-family:'%s';font-style:%s;font-weight:%s;font-display:swap;src:url('Font/%s.woff2') format('woff2')}"%(face,style,weight,k))
    def read(seq,ext):
        files=[W/(q+'.'+ext) for q in seq]
        return '\n\n'.join('/* '+f.name+' */\n'+f.read_text(encoding='utf-8') for f in files)
    base=(W/'paper.html').read_text(encoding='utf-8')
    base=base.replace('@@MUSEUM@@',json_text(atlas)).replace('@@CREDITS@@',json_text(licences))
    css='\n'.join(fonts)+'\n'+physical(read(STYLES,'css').replace('dvh','vh'))
    js="(()=>{\n'use strict';\n"+read(CODE,'js')+"\n})();\n"
    out.mkdir(exist_ok=True,parents=True)
    for filename,data in [('index.html',base),('field.css',css),('field.js',js)]:
        (out/filename).write_text(data,encoding='utf-8')
