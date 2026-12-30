#!/usr/bin/env python3
"""Run selected Fieldpost proofs in an unpacked source tree.
No tests use the user's real letters. Use a fresh source copy because test
HTML, screenshots and synthetic downloads are written under Build/ and Proofs/.
"""
import argparse, os, subprocess, sys
from pathlib import Path
from build import ROOT, BUILD, compile_swift, ensure_assets

def shell(*argv):
    print('·', *(str(x) for x in argv), flush=True)
    subprocess.run(list(map(str, argv)), cwd=ROOT, check=True,
                   env={**os.environ, 'FP_RESOURCES': str(ROOT/'Assets')})

def native(filename, binary):
    sources = sorted((ROOT/'Swift').glob('*.swift'))
    print('Compiling', filename, flush=True)
    compile_swift(sources + [ROOT/'Tests'/filename], BUILD/binary, ['-DDEVELOPMENT'])

def test(path, *extra):
    shell(sys.executable, '-Bu', path, *extra)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('set', nargs='?', default='mac', choices=['mac','pictures','web','both'])
    parser.add_argument('--webkit', action='store_true', help='Also run the WebKit cases.')
    parser.add_argument('--every', action='store_true', help='Visit each view in the responsive matrix.')
    parser.add_argument('--touch', action='store_true', help='Also send multiple pointers on mobile Chrome.')
    args=parser.parse_args()
    BUILD.mkdir(exist_ok=True)
    (ROOT/'Proofs').mkdir(exist_ok=True)
    ensure_assets()
    if args.set=='pictures':
        native('Proof.swift','probe')
        shell(BUILD/'probe','across:1320:838:1:1:host','bloom:1180:756:1:2:en:host',
              'compare:1380:860:1:2:compare:host','stamp:1260:844:1:1:stamp:cut:host',
              'pine:970:682:2:5:card:P:v:sign:sage:pdf')
        return
    if args.set in ('mac','both'):
        native('Pocket.swift','pocket')
        shell(BUILD/'pocket')
        native('Reading.swift','reading')
        shell(BUILD/'reading')
    if args.set=='both':
        native('Exchange.swift','exchange')
    if args.set not in ('web','both'):
        return
    # Keep a release build and a distinct development edition. Only the latter exposes test hooks.
    release = BUILD/'Offline'/'寄景.html'
    test('Tools/page.py','--out',release)
    test('Tools/page.py','--dev')
    for engine in (['chromium','webkit'] if args.webkit else ['chromium']):
        flags=[] if engine=='chromium' else ['--webkit']
        size='390x844' if engine=='chromium' else '375x812'
        test('Tests/walk.py','--engine',engine,'--size',size,'--file',release)
        test('Tests/editions.py','--file',release,*flags)
        test('Tests/edges.py','--file',release,*flags,*(['--every'] if args.every else []))
        test('Tests/cards.py',*flags)
        test('Tests/reading.py',*flags)
        if args.set=='both':
            name=engine[:3]+size.split('x')[0]+'-letters.json'
            test('Tests/exchange.py', BUILD/'Walk'/name,*flags)
    if args.touch:
        test('Tests/contact.py','--file',release)
    print('All selected checks passed.', flush=True)

if __name__ == '__main__':
    main()
