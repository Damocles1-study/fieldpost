#!/usr/bin/env python3
"""Build, align, sign and independently verify the offline Android edition."""
from pathlib import Path
import argparse,os,secrets,subprocess,sys,tempfile,zipfile
import page, recover
ROOT=Path(__file__).resolve().parents[1]
API='36'
TOOLS='36.0.0'
ALIAS='fieldpost'
SDK=Path(os.environ.get('ANDROID_HOME',os.environ.get('ANDROID_SDK_ROOT','')))
BIN=SDK/'build-tools'/TOOLS
PLATFORM=SDK/'platforms'/('android-'+API)/'android.jar'

def run(*args):
    subprocess.run([str(k) for k in args],check=True)

def signing(directory,create):
    # Keep the keystore and its random password outside any project or distribution.
    directory=directory.expanduser().absolute()
    if directory.is_symlink() or directory.resolve()==ROOT.parent or ROOT.parent in directory.resolve().parents:
        sys.exit('Choose a private directory outside the project.')
    key=directory/'fieldpost.p12'
    auth=directory/'signing.pass'
    if create:
        if directory.exists():
            sys.exit('Signing directory exists. To reuse a key, omit --init-key.')
        directory.parent.mkdir(exist_ok=True,parents=True,mode=0o700)
        directory.mkdir(mode=0o700)
        old=os.umask(0o077)
        try:
            with auth.open('x',encoding='ascii') as f:
                f.write(secrets.token_hex(32)+'\n')
            run('keytool','-genkeypair','-alias',ALIAS,'-keyalg','RSA','-keysize',3072,
                '-validity',10950,'-storetype','PKCS12','-keystore',key,'-storepass:file',auth,
                '-dname','CN=Fieldpost Local, O=Fieldpost')
            key.chmod(0o600)
        finally:os.umask(old)
    for f in key,auth:
        if f.is_symlink() or not f.is_file():
            sys.exit('Signing material not found. Only for a fresh installation, pass --init-key.')
        if f.stat().st_mode & 0o077 or directory.stat().st_mode & 0o077:
            sys.exit('Expected private signing files (0600) and directory (0700).')
    return key,auth

def add(z,path,name,store=False):
    item=zipfile.ZipInfo(name,(2026,1,1,0,0,0))
    item.external_attr=0o100644<<16
    z.writestr(item,path.read_bytes(),compress_type=zipfile.ZIP_STORED if store else zipfile.ZIP_DEFLATED,compresslevel=None if store else 9)

def build(args,t):
    base=t/'base.apk'
    gen=t/'gen'; obj=t/'obj'; dex=t/'dex'
    for d in gen,obj,dex:d.mkdir()
    page.build(t/'assets')
    art=recover.manifest()
    for name,data in recover.original(page.A,art):recover.check_entry(name,data,art)
    run(BIN/'aapt2','compile','--dir',ROOT/'res','-o',t/'resources.zip')
    run(BIN/'aapt2','link','-o',base,'-I',PLATFORM,'--manifest',ROOT/'AndroidManifest.xml',
        '--java',gen,'--min-sdk-version',26,'--target-sdk-version',API,t/'resources.zip')
    run('javac','-Xlint:-options','--release',8,'-encoding','UTF-8','-classpath',PLATFORM,'-d',obj,
        *sorted((ROOT/'src').glob('*.java')),*sorted(gen.rglob('*.java')))
    run(BIN/'d8','--release','--min-api',26,'--lib',PLATFORM,'--output',dex,*sorted(obj.rglob('*.class')))
    with zipfile.ZipFile(base,'a') as z:
        add(z,dex/'classes.dex','classes.dex')
        for name in ('index.html','field.css','field.js'): add(z,t/'assets'/name,'assets/'+name)
        for name in sorted(art):
            add(z,page.A/name,'assets/'+name,name.endswith('.webp'))
        for font in page.FAMILIES:
            name='Font/'+font+'.woff2'
            add(z,page.A/name,'assets/'+name,True)
    aligned=t/'aligned.apk'
    run(BIN/'zipalign','-f','-p','4',base,aligned)
    key,auth=signing(args.signing,args.init_key)
    signed=t/'signed.apk'
    run(BIN/'apksigner','sign','--ks',key,'--ks-key-alias',ALIAS,'--ks-pass','file:'+str(auth),
        '--v4-signing-enabled','false','--out',signed,aligned)
    run(BIN/'zipalign','-c','-p','4',signed)
    run(BIN/'apksigner','verify','--verbose','--print-certs',signed)
    run(BIN/'aapt2','dump','permissions',signed)
    for name,data in recover.package(signed,art):recover.check_entry(name,data,art)
    return signed

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--init-key',action='store_true',help='Only once on a new installation. Never replaces a key.')
    p.add_argument('--signing',type=Path,required=True,help='Private signing folder outside this repository')
    p.add_argument('--out',type=Path,default=ROOT/'Build'/'寄景.apk')
    args=p.parse_args()
    if not PLATFORM.exists() or not BIN.is_dir():sys.exit('Set ANDROID_HOME to SDK with android-36 and build-tools 36.0.0')
    out=args.out.expanduser().absolute()
    if out.exists() or out.is_symlink() or out.suffix!='.apk':sys.exit('Choose an APK output file.')
    out.parent.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=out.parent,prefix='.package-') as d:
        ready=build(args,Path(d))
        os.replace(ready,out)
    print(out, '·',round(out.stat().st_size/1048576,2),'MiB')

if __name__=='__main__': main()
