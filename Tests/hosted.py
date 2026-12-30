"""Run the hosted edition in a fresh Chrome context. No personal letters or external tools."""
import argparse
import hashlib
import io
from pathlib import Path
from urllib.parse import urlsplit

from PIL import Image
import pymupdf
from playwright.sync_api import sync_playwright


def run(page, base, shots):
    log = []
    page.on('pageerror', lambda error: log.append(str(error)))
    page.on('response', lambda res: log.append(res.url) if res.status >= 400 else None)
    page.on('requestfailed', lambda req: log.append(req.url) if req.failure != 'net::ERR_ABORTED' else None)
    page.set_default_timeout(15000)

    def visit(route):
        response = page.goto(base + route, timeout=60000)
        if not response:  # A new hash alone does not reload the application.
            response = page.reload(timeout=60000)
        assert response.ok
        page.evaluate('document.fonts.ready')
        page.wait_for_selector('#folio main')
        assert page.locator('input[type=file]').count() == 0

    def click(action):
        page.locator('[data-do="' + action + '"]:visible').first.click()

    def shot(name):
        page.locator('#notices > *').first.wait_for(state='detached')
        page.evaluate('document.fonts.ready')
        page.wait_for_timeout(480)
        assert page.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
        if shots:
            shots.mkdir(parents=True, exist_ok=True)
            page.screenshot(path=shots / (name + '.jpg'), quality=91, animations='disabled', caret='hide')

    def export(key):
        with page.expect_download(timeout=35000) as event:
            click(key)
        data = event.value.path().read_bytes()
        print(key, len(data), 'bytes', hashlib.sha256(data).hexdigest()[:12])
        return data

    visit('')
    page.evaluate("""() => {localStorage.setItem('studio.borrowedlight.Fieldpost.v1','preserve')
                            sessionStorage.setItem('other-project','unrelated')}""")
    page.reload()
    click('next')
    page.wait_for_timeout(500)
    click('prev')
    page.locator('[data-do="cut:1"]').first.wait_for()
    shot('wheat')
    click('cut:1')
    click('motif:1')
    click('scale:1')
    page.locator('.finder').press('ArrowLeft')
    shot('stamp')
    with Image.open(io.BytesIO(export('stamp-file'))) as im:
        assert im.format == 'PNG' and im.width >= 480
        im.verify()
    visit('#compare-3')
    click('duo:overlay')
    click('split:-1')
    click('split:-1')
    shot('bridge')
    click('back')
    page.locator('[data-do="cut:1"]').first.wait_for()
    visit('#write-5')
    click('format:portrait')
    click('letter-type:columns')
    page.locator('#card-to').fill('小舟')
    page.locator('#card-message').fill('今天的渡口很静。\n岸边有一棵树，影子一直伸到对岸。')
    page.locator('#card-from').fill('远山')
    page.locator('#card-from').blur()
    shot('ink')
    click('outputs:current')
    data = export('file:current:pdf')
    with pymupdf.open(stream=data, filetype='pdf') as pdf:
        assert len(pdf) == 1 and len(pdf[0].get_images()) >= 1
        print('portrait', len(pdf), round(pdf[0].rect.width*25.4/72), round(pdf[0].rect.height*25.4/72))
    if page.locator('dialog[open]').count():
        page.keyboard.press('Escape')
    click('format:postcard')
    click('outputs:current')
    data = export('file:current:pdf')
    with pymupdf.open(stream=data, filetype='pdf') as pdf:
        assert len(pdf) == 2
        print('two-sided', len(pdf))
    if page.locator('dialog[open]').count():
        page.keyboard.press('Escape')
    click('keep-letter')
    click('mail')
    page.wait_for_selector('.drawers')
    assert '小舟' in page.locator('main').inner_text()
    assert page.evaluate("localStorage.length===1 && localStorage.getItem('studio.borrowedlight.Fieldpost.v1')==='preserve' && sessionStorage.length===1 && sessionStorage.getItem('other-project')==='unrelated'")
    visit('#mail')
    page.wait_for_selector('.new-mail')
    assert page.locator('.drawers').count() == 0
    visit('#gallery')
    assert '48' in page.locator('main').inner_text()
    click('language')
    assert 'Collection' in page.locator('body').inner_text()
    assert not log, log
    print('PASS · 48 works, compare, stamp, export, keep, reload, storage isolation')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', default='http://127.0.0.1:8000/')
    parser.add_argument('--shots', type=Path)
    opts = parser.parse_args()
    url = urlsplit(opts.base)
    if not opts.base.endswith('/') or not (url.hostname in ('localhost', '127.0.0.1', '::1') or
                                           opts.base == 'https://damocles1-study.github.io/fieldpost/'):
        raise SystemExit('Use a local server or the published edition.')
    with sync_playwright() as pw:
        with pw.chromium.launch(channel='chrome') as browser:
            context = browser.new_context(viewport={'width':1440,'height':950}, locale='zh-CN')
            run(context.new_page(), opts.base, opts.shots)
            context.close()
