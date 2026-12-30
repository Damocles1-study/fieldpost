#!/usr/bin/env python3
"""Check letter identity and deliberate backups across tabs in a clean browser profile.
All letters and faults used here are synthetic. Accepts a normal production file.
"""
import argparse, json, re
from pathlib import Path
from playwright.sync_api import sync_playwright
from walk import Walk,check,A,do
KEY='studio.borrowedlight.Fieldpost.v1'
def opened(b,src,w=930,h=620):
    ctx=b.new_context(viewport={'width':w,'height':h},device_scale_factor=1,accept_downloads=True,
                      locale='zh-CN',has_touch=True,reduced_motion='reduce',service_workers='block')
    ctx.route('http*/**',lambda r:r.abort())
    a=Walk(ctx,src,'private')
    return ctx,a

def badges(q):
    return q.t.locator('dialog[open]').count()
def gone(q):
    # Removing [open] hides the dialog immediately. The queued close event
    # clears the previous command and redraws its letter later. Require both.
    q.t.locator('dialog#leaf:not([open]):empty').wait_for(state='attached',timeout=3500)
    q.clean()
def card(z,message,id=None):
    z.click('write:'+id if id else 'compose:1');z.screen('compose')
    z.loc('#card-message').fill(message)
    z.click('keep-letter')
    z.screen('mail' if id else 'home')
    v=z.state()['letters'][0]
    check(v['message']==message,v)
    return v['id']
def extract(z):
    return {l['id']:l['message']for l in z.state()['letters']}
def menu(z,id,task=None):
    z.click('letter-menu:'+id)
    if task:z.click(task+':'+id)
def delete(z,id):
    menu(z,id,'discard');z.click('discard-now:'+id);gone(z)
    check(id not in extract(z))
def backup(z):
    z.click('options');z.click('backup')
    check('JSON'in z.loc('#leaf').inner_text() and badges(z))
def getCopy(z):
    with z.t.expect_download(timeout=6000)as act:z.click('save-backup')
    gone(z)
    return json.loads(act.value.path().read_bytes())
def shortcut(b,src):
    ctx,a=opened(b,src)
    grabs=[]
    a.t.on('download',lambda d:grabs.append(d.suggested_filename))
    for i,mod in enumerate(('Control','Meta')):
        a.click('compose:1')
        a.loc('#card-message').fill('保存中的样张 '+str(i))
        p=a.t.keyboard
        p.press(mod+'+Shift+s');a.screen('compose')
        p.press(mod+'+s');a.screen('home')
        p.press(mod+'+s');p.press(mod+'+Shift+s')
        a.click('cut:1');p.press(mod+'+s');p.press(mod+'+Shift+s')
        a.click('back');a.screen('home')
    a.t.wait_for_timeout(500)
    check(not grabs,grabs)
    check(len(extract(a))==2)
    backup(a)
    a.t.keyboard.press('Meta+s');a.t.keyboard.press('Control+Shift+s')
    a.click('close');gone(a);a.t.wait_for_timeout(380)
    check(not grabs,grabs)
    backup(a)
    pack=getCopy(a)
    check(len(grabs)==1 and pack==a.state())
    print('Save shortcuts and backup confirmation OK',flush=True)
    ctx.close()
def parallel(b,src):
    ctx,a=opened(b,src)
    grabs=[]
    a.t.on('download',lambda d:grabs.append(d.suggested_filename))
    id=card(a,'第一封，公用。')
    j=card(a,'另一封。')
    a.click('mail')
    z=Walk(ctx,src,'writer')
    z.click('mail')
    menu(a,id,'outputs')
    card(z,'私人新稿。',id)
    gone(a)
    check(not grabs and extract(a)[id]=='私人新稿。')
    menu(a,id,'discard')
    card(z,'不要删除。',id)
    gone(a)
    check(not a.t.locator(do('discard-now:'+id)).count() and extract(a)[id]=='不要删除。')
    # An unrelated letter must not invalidate this choice.
    menu(a,id)
    card(z,'另一封，改过。',j);a.t.wait_for_timeout(350)
    check(badges(a))
    a.click('duplicate:'+id);gone(a)
    values=list(extract(a).values())
    check(len(values)==3 and values.count('不要删除。')==2 and '另一封，改过。'in values,values)
    z.t.wait_for_timeout(350)
    menu(a,id,'outputs')
    delete(z,id)
    gone(a)
    check(not grabs and id not in extract(a) and len(extract(a))==2)
    backup(a)
    card(z,'另一封，再改。',j)
    gone(a)
    check(not grabs and extract(a)[j]=='另一封，再改。')
    # A same-document write sends no storage event to this page. This emulates
    # having received the disk change before the browser delivers the event.
    z.t.close()
    a.t.wait_for_timeout(120)
    for step in ['copy','discard','download','edit','missing']:
        if step in ('missing','download'):menu(a,j,'outputs')
        elif step=='discard':menu(a,j,'discard')
        else:menu(a,j)
        v=a.state()
        if step=='missing':v['letters']=[l for l in v['letters'] if l['id']!=j]
        else:next(l for l in v['letters'] if l['id']==j)['message']='刚才改过 '+step
        a.t.evaluate("([k,v])=>localStorage.setItem(k,JSON.stringify(v))",[KEY,v])
        a.t.wait_for_timeout(80)
        check(badges(a),step)
        name={'copy':'duplicate:','discard':'discard-now:','download':'file:','edit':'write:','missing':'file:'}[step]
        a.click('#leaf '+do(name+j+(':png' if name=='file:' else '')),True);gone(a);a.screen('mail')
        a.t.wait_for_timeout(100)
        check(not grabs and a.state()==v and len(extract(a))==(1 if step=='missing' else 2),step)
        if step!='missing':check(extract(a)[j]=='刚才改过 '+step,step)
    a.t.wait_for_timeout(350)
    check(not grabs,grabs)
    a.clean();z.clean()
    ctx.close()
    print('Same letter, unrelated letter, deletion, delayed or missing events OK',flush=True)
def drafts(b,src):
    ctx,a=opened(b,src)
    i=card(a,'当时')
    a.click('mail');a.click('write:'+i)
    z=Walk(ctx,src,'writer')
    z.click('mail')
    card(z,'乙先写',i)
    a.loc('#card-message').fill('甲没有交卷')
    a.t.wait_for_timeout(380)
    a.click('keep-letter');a.screen('compose')
    check(extract(z)[i]=='乙先写')
    a.loc('#disk-state').wait_for(state='visible')
    a.click('backup');mine=getCopy(a)
    check(mine['letters'][0]['message']=='甲没有交卷')
    check(extract(z)[i]=='乙先写')
    print('Competing editors keep disk and local draft separate OK',flush=True)
    ctx.close()
def recovery(b,src):
    for fault in ('damaged','quota','blocked'):
        ctx,a=opened(b,src,375,812)
        if fault=='damaged':
            a.t.evaluate("k=>localStorage.setItem(k,'(incomplete JSON')",KEY)
            a.t.reload(timeout=42000)
        elif fault=='quota':
            a.t.evaluate("""()=>{Storage.prototype.setItem=function(){throw new DOMException('full','QuotaExceededError')}}""")
        else:
            a.t.evaluate("""()=>{Object.defineProperty(window,'localStorage',{get(){throw new Error('blocked')}})}""")
            # The page is already open. Mimic losing access on the next read.
            a.t.evaluate("""()=>window.dispatchEvent(new StorageEvent('storage'))""")
        a.click('compose:1');a.loc('#card-message').fill('没丢掉 '+fault)
        a.click('keep-letter');a.loc('#disk-state').wait_for(state='visible')
        a.click('backup');mine=getCopy(a)
        check(mine['letters'][0]['message']=='没丢掉 '+fault)
        if fault=='damaged':check(a.t.evaluate('k=>localStorage.getItem(k)',KEY)=='(incomplete JSON')
        elif fault=='quota':check(not a.state())
        a.clean();ctx.close()
    print('Unreadable original, denied storage and full storage recoverable OK',flush=True)
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--file',type=Path,default=A)
    parser.add_argument('--webkit',action='store_true')
    parser.add_argument('cases',nargs='*')
    args=parser.parse_args()
    with sync_playwright()as pw:
        engine=pw.webkit if args.webkit else pw.chromium
        with engine.launch(headless=True,**({} if args.webkit else {'channel':'chrome'}))as b:
            print(engine.name,b.version,flush=True)
            for trial in (shortcut,parallel,drafts,recovery):
                if not args.cases or trial.__name__ in args.cases:trial(b,args.file)
