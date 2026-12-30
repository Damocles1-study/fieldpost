#!/usr/bin/env python3
"""Optional offline route. Re-encode the 48 works from the two books' master JPEGs.
Use recover.py with either published app for the fast route without cwebp.
"""
import argparse, hashlib, json, re, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from recover import ROOT, manifest

def seek(row, folders):
    name=row['file']
    if Path(name).name!=name or not re.fullmatch(r'[a-zA-Z0-9_-]+',row['id']):
        raise ValueError(name)
    for folder in folders:
        p=folder/name
        if p.is_file() and hashlib.sha256(p.read_bytes()).hexdigest()==row['sha256']:
            return p.resolve()
    raise ValueError('Need this original JPEG: '+name)

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('libraries',type=Path,nargs='+',help='One or more folders of matching originals.')
    ap.add_argument('--out',type=Path,default=ROOT/'Build/Decoded')
    opts=ap.parse_args()
    out=opts.out.resolve()
    if any((out/channel).exists() or (out/channel).is_symlink() for channel in ['Art','Preview']):
        ap.error('Choose a folder without existing Art or Preview folders.')
    table=manifest()
    rows=json.loads((ROOT/'Layout/originals.json').read_bytes())
    paths=[(row,seek(row,opts.libraries))for row in rows]
    if len(paths)!=48 or len({r['id']for r,p in paths})!=48:
        raise ValueError('Expect 48 distinct photographs.')
    out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out,prefix='.art-') as work:
        base=Path(work)
        for channel in ['Art','Preview']:
            (base/channel).mkdir()
        def encode(item):
            row,src=item
            width,height=row['source_px']
            wide=max(width,height)/min(width,height)>2.26
            matches=0
            for channel,bound,q in [('Art',3200 if wide else 2400,89),('Preview',720 if wide else 582,82)]:
                key=channel+'/'+row['id']+'.webp'
                dst=base/key
                w,h=(bound,0) if width>height else (0,bound)
                resize=['-resize',str(w),str(h)] if max(width,height)>bound else []
                args=['cwebp','-quiet','-q',str(q),'-m','5','-sharp_yuv','-metadata','icc']+resize+[str(src),'-o',str(dst)]
                subprocess.run(args,check=True)
                data=dst.read_bytes()
                if [len(data),hashlib.sha256(data).hexdigest()]==table[key]:
                    matches+=1
            return matches
        with ThreadPoolExecutor(max_workers=3)as pool:
            identical=sum(pool.map(encode,paths))
        for channel in ['Art','Preview']:
            (base/channel).rename(out/channel)
    print('48 verified masters ·',identical,'/ 96 WebP files identical to this edition.')
    if identical<96:
        print('Check the version of cwebp before comparing images.')
    print(out)

if __name__=='__main__':
    main()
