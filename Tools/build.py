#!/usr/bin/env python3
"""Build, sign locally and verify a self-contained native bundle. Needs Apple command line tools."""
from pathlib import Path
import os, sys, subprocess, plistlib, shutil, platform, json, argparse
ROOT=Path(__file__).resolve().parents[1]
BUILD=Path(os.environ.get("FIELDPOST_BUILD", ROOT/"Build")).resolve()
ID='studio.borrowedlight.Fieldpost.preview'
def run(*items):
    subprocess.run(list(map(str,items)),cwd=ROOT,check=True)
def compile_swift(sources,out,swiftflags=()):
    target=platform.machine()+'-apple-macosx15.0'
    run("xcrun","swiftc","-parse-as-library","-swift-version","6","-target",target,*swiftflags,*sources,"-o",out)
def ensure_assets():
    art=ROOT/'Assets'
    if not (art/'Catalog.json').exists():raise SystemExit('Run python3 Tools/recover.py first.')
    after=json.loads((art/'Catalog.json').read_text(encoding="utf-8"))
    assert len(after["works"])==48 and len(after["scenes"])==24
    for data in after['works']:
        for variant in ('Art','Preview'):
            item=art/variant/(data['id']+'.webp')
            if not item.is_file() or item.stat().st_size<1024:raise FileNotFoundError(item)
def build(dest,debug=False):
    ensure_assets()
    BUILD.mkdir(parents=True,exist_ok=True)
    assert dest.name.endswith('.app')
    stage=BUILD/'package'/dest.name
    if stage.is_dir():shutil.rmtree(stage)
    mac=stage/'Contents'/'MacOS'
    res=stage/'Contents'/'Resources'
    mac.mkdir(parents=True);res.mkdir(parents=True)
    compile_swift([ROOT/'Tools'/'Icon.swift'],BUILD/'drawIcon')
    icons=BUILD/'Fieldpost.iconset'
    run(BUILD/'drawIcon',icons,'1')
    run('iconutil','-c','icns','-o',res/'Fieldpost.icns',icons)
    for folder in ('Art','Preview'):
        (res/folder).mkdir()
        for f in (ROOT/'Assets'/folder).glob('*.webp'):
            shutil.copyfile(f,res/folder/f.name)
    shutil.copyfile(ROOT/'Assets'/'Catalog.json',res/'Catalog.json')
    options=['-Onone'] if debug else ['-O','-whole-module-optimization','-Xlinker','-dead_strip']
    compile_swift(sorted((ROOT/'Swift').glob('*.swift')),mac/'Fieldpost',options)
    if not debug:run('strip','-x',mac/'Fieldpost')
    report={'CFBundleDevelopmentRegion':'zh-Hans','CFBundleDisplayName':'寄景','CFBundleName':'寄景',
        'CFBundleExecutable':'Fieldpost','CFBundleIdentifier':ID,
        'CFBundleIconFile':'Fieldpost.icns','CFBundleInfoDictionaryVersion':'6.0','CFBundlePackageType':'APPL',
        'CFBundleShortVersionString':'1.0','CFBundleVersion':'2','LSMinimumSystemVersion':'15.0',
        'NSPrincipalClass':'NSApplication','NSHighResolutionCapable':True,'NSSupportsAutomaticGraphicsSwitching':True,
        'LSApplicationCategoryType':'public.app-category.graphics-design',
        'NSHumanReadableCopyright':'寄景 · Fieldpost   |   Artwork credits in each object record.'}
    (stage/'Contents'/'Info.plist').write_bytes(plistlib.dumps(report))
    for loc,title in [('zh-Hans','寄景'),('en','Fieldpost')]:
        p=res/(loc+'.lproj')
        p.mkdir()
        (p/'InfoPlist.strings').write_text(f'"CFBundleDisplayName" = "{title}";\n"CFBundleName" = "{title}";\n',encoding='utf-16')
    run('plutil','-lint',stage/'Contents'/'Info.plist')
    if b'com.apple.FinderInfo' in subprocess.check_output(['/usr/bin/xattr',str(stage)]).splitlines():
        run('/usr/bin/xattr','-d','com.apple.FinderInfo',stage)
    run('codesign','--force','--sign','-','--timestamp=none',stage)
    run('codesign','--verify','--deep','--strict','--verbose=2',stage)
    dest.parent.mkdir(parents=True,exist_ok=True)
    # Even another preview may be in use. Build into an empty destination.
    if dest.is_symlink() or dest.exists():
        raise FileExistsError(dest)
    shutil.move(stage,dest)
    run('codesign','--verify','--strict',dest)
    print('Built',dest)
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('--out',type=Path,default=BUILD/'寄景.app')
    a.add_argument('--debug',action='store_true')
    p=a.parse_args();build(p.out.absolute(),p.debug)
