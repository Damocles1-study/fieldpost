#!/usr/bin/env python3
"""Use an isolated Chrome mobile viewport. Send touch sequences through the browser's
input system, without injecting application state. This is not a physical-device test.
"""
import argparse
from pathlib import Path
from playwright.sync_api import sync_playwright
from webproof import A, settle
from walk import Walk, check, do

def exercise(browser, src, width, height, ratio):
    ctx = browser.new_context(viewport={'width':width, 'height':height}, device_scale_factor=ratio,
        has_touch=True, is_mobile=True, locale='zh-CN', reduced_motion='reduce',
        color_scheme='light', service_workers='block')
    ctx.set_offline(True)
    viewer = Walk(ctx, src, 'touch'+str(width))
    p, el = viewer.t, viewer.loc
    device = ctx.new_cdp_session(p)
    def point(tag,x=.5,y=.5):
        b = el(tag).bounding_box()
        pos = (b['x']+x*b['width'],b['y']+y*b['height'])
        check(0<pos[0]<width and 0<pos[1]<height,tag,pos)
        return pos
    def touch(kind,*positions,first=1):
        pts=[dict(x=x,y=y,id=i+first,radiusX=3,radiusY=3,force=.55) for i,(x,y) in enumerate(positions)]
        device.send('Input.dispatchTouchEvent',{'type':'touch'+kind,'touchPoints':pts})
    def single(button):
        el(do(button)).tap()
        viewer.clean()
    def title():return el('h1').text_content().strip()
    def scale():return int(el('.percent').text_content().strip('% '))
    def ready():
        settle(p)
        viewer.clean()
        check(p.evaluate('visualViewport.scale')==1)
        check(not p.locator('.held').count())
    def drag(tag,x0,y0,x1,y1):
        el(tag).scroll_into_view_if_needed()
        touch('Start',point(tag,x0,y0))
        for k in range(1,8):
            touch('Move',point(tag,x0+(x1-x0)*k/7,y0+(y1-y0)*k/7))
        touch('End')
        ready()
    def pinch(tag,start,end,follow=False,cancel=False):
        el(tag).scroll_into_view_if_needed()
        def a(r):return point(tag,.5-r,.5)
        def b(r):return point(tag,.5+r,.5)
        touch('Start',a(start),b(start))
        for i in range(1,10):
            frac=start+(end-start)*i/9
            touch('Move',a(frac),b(frac))
        if follow:
            # Release the second finger. Leave the first on the glass to pan.
            touch('End',b(end),first=2)
            prev=el('.scope img').get_attribute('style')
            for i in range(1,6):touch('Move',point(tag,.5-end+.025*i,.5))
            check(el('.scope img').get_attribute('style')!=prev)
        touch('Cancel' if cancel else 'End')
        ready()
    def twice(tag):
        for _ in range(2):p.touchscreen.tap(*point(tag))
        ready()
    check(title()=='风过麦田',title())
    drag('.hero-photo',.82,.37,.22,.34)
    check(title()=='花间过桥',title())
    viewer.screen('home')
    drag('.hero-photo',.22,.28,.78,.29)
    check(title()=='风过麦田',title())
    p.wait_for_timeout(260)
    el('.hero-photo').tap()
    viewer.screen('study')
    ready()
    pinch('.looking',.12,.24,follow=True)
    check(197<=scale()<=203,scale())
    pinch('.looking',.2,.29,cancel=True)
    check(282<=scale()<=298,scale())
    single('power:0')
    twice('.looking')
    check(scale()==250,scale())
    twice('.looking')
    check(scale()==100,scale())
    before=title()
    drag('.looking',.78,.5,.23,.5)
    check(before!=title(),before,title())
    drag('.looking',.16,.54,.81,.5)
    check(before==title(),title())
    single('compare:1')
    viewer.screen('compare')
    pinch('.looking',.11,.24)
    check(212<=scale()<=224,scale())
    check(p.locator('.looking.movable').count()==2)
    single('duo:overlay')
    drag('.comparison',.5,.55,.29,.57)
    check(27<=int(el('.comparison').get_attribute('aria-valuenow'))<=31)
    single('duo:side')
    single('study:1')
    single('cut:1')
    viewer.screen('cut')
    frame=el('.window')
    w0=frame.bounding_box()['width']
    pinch('.finder',.13,.19)
    w1=frame.bounding_box()['width']
    check(1.40<w1/w0<1.52,w0,w1)
    drag('.finder',.42,.52,.56,.38)
    check(title()=='自取',title())
    check(el('#frame-size').input_value()!='1')
    single('start-letter')
    viewer.screen('compose')
    el('.wet-ink[data-ready]').wait_for()
    single('format:postcard')
    ready()
    pinch('.drag-art',.12,.236)
    check(1.92<=float(el('#image-zoom').input_value())<=2.01)
    drag('.drag-art',.35,.52,.62,.44)
    store=viewer.wait_stored()
    check(len(store['letters'])==1)
    focus=store['letters'][0]['focus']
    check(1.92<=focus['zoom']<=2.01,focus)
    twice('.drag-art')
    check(float(el('#image-zoom').input_value())==1)
    single('flip')
    check(not el('.drag-art').is_visible())
    single('flip')
    check(el('.drag-art').is_visible())
    viewer.clean()
    print(width,'×',height,'@',ratio,'swipe, pinch, lift one finger, cancel, double tap,'
        ' linked lenses, divider, crop, reframe, turn over. Passed.',flush=True)
    ctx.close()

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--file',type=Path,default=A)
    args=ap.parse_args()
    with sync_playwright() as pw, pw.chromium.launch(channel='chrome') as b:
        for size in ((393,852,3),(320,568,2),(768,1024,2)):
            exercise(b,args.file,*size)
