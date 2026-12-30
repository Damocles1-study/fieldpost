#!/usr/bin/env python3
"""Set the complete Fieldpost reader as one static offline page. No build dependencies."""
from pathlib import Path
from base64 import b64encode
from urllib.parse import quote
import argparse, json, os, re
D=Path(__file__).resolve().parents[1]
A=D/'Assets'
W=D/'Web'
STYLES=('ink','home','wall','study','cut','letters','adjust')
CODE=('collection','living','symbols','common','wander','wall','viewer','cut','typeset','press','letters','actions','begin')
FAMILIES={'news-R':('Newsreader','normal','200 800'),'news-I':('Newsreader','italic','200 800'),
          'fp-book':('FP Book','normal','400'),'fp-brush':('FP Brush','normal','400')}
def encoded(f):
    return b64encode(f.read_bytes()).decode('ascii')
def json_text(obj):
    return json.dumps(obj,ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
def build(out,dev=False):
    atlas=json.loads((A/'Catalog.json').read_bytes())
    assert len(atlas['works'])==len(atlas['scenes'])*2==48
    names=[a['id'] for a in atlas['works']]
    assert len(set(names))==48 and all(re.fullmatch(r'[\w-]+',name) for name in names)
    licences={f.stem:f.read_text('utf-8') for f in sorted((A/'License').glob('*.txt'))}
    assert len(licences)==3
    fonts=[]
    for k,(face,style,weight) in FAMILIES.items():
        data=encoded(A/'Font'/(k+'.woff2'))
        fonts.append("@font-face{font-family:'%s';font-style:%s;font-weight:%s;font-display:swap;src:url(data:font/woff2;base64,%s) format('woff2')}"%(face,style,weight,data))
    base=(W/'paper.html').read_text(encoding='utf-8')
    icon=(W/'mark.svg').read_text(encoding='utf-8').strip()
    def read(seq,ext):
        files=[W/(q+'.'+ext) for q in seq]
        if dev:files=[f for f in files if f.is_file()]
        return '\n\n'.join('/* '+f.name+' */\n'+f.read_text(encoding='utf-8') for f in files)
    css='\n'.join(fonts)+'\n'+read(STYLES,'css')
    js=read(CODE,'js')
    if dev and (W/'checks.js').exists(): js+='\n'+(W/'checks.js').read_text(encoding='utf-8')
    assert '</script' not in js.lower() and '</style' not in css.lower()
    for key,val in {'ICON':'data:image/svg+xml,'+quote(icon,safe=''),'STYLES':css,'MUSEUM':json_text(atlas),'CREDITS':json_text(licences),'CODE':js}.items():
        base=base.replace('@@'+key+'@@',val)
    before,after=base.split('@@MEDIA@@')
    out.parent.mkdir(parents=True,exist_ok=True)
    if out.is_symlink() or out.suffix!='.html':raise ValueError(out)
    if out.exists() and b'Fieldpost' not in out.read_bytes()[:1100]:raise FileExistsError(out)
    staging=out.with_suffix('.work-html')
    with staging.open('x',encoding='utf-8',newline='\n') as handle:
        handle.write(before)
        # Non-executing data blocks keep the images out of JavaScript source and the accessibility tree.
        for size,prefix in [('Preview','p'),('Art','a')]:
            for name in names:
                handle.write('<script type="application/octet-stream" id="'+prefix+'-'+name+'">')
                handle.write(encoded(A/size/(name+'.webp')))
                handle.write('</script>\n')
        handle.write(after)
    os.replace(staging,out)
    print(out.name,'·',len(css)+len(js),'characters incl. fonts ·',round(out.stat().st_size/1048576,2),'MiB')
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--out',type=Path,help='Default: Build/寄景.html or Build/Proof/寄景.html with --dev.')
    ap.add_argument('--dev',action='store_true',help=argparse.SUPPRESS)
    args=ap.parse_args()
    folder=D/'Build'/'Proof' if args.dev else D/'Build'
    build((args.out or folder/'寄景.html').absolute(),args.dev)
