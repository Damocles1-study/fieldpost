#!/usr/bin/env python3
"""Build a static hosted reader. The self-contained edition remains in page.py."""
import argparse
import json
from urllib.parse import quote

from page import A, W, D, CODE, FAMILIES, STYLES, json_text


def sub(source, before, after):
    if source.count(before) != 1:
        raise ValueError("Review the hosted adaptation for " + before[:60])
    return source.replace(before, after)


def scripts():
    """Keep private storage, backup import and embedded media out of the public preview."""
    parts = [(W / (name + '.js')).read_text(encoding='utf-8') for name in CODE]
    js = '\n\n'.join(parts)
    start = js.index('// Every byte comes from the page itself.')
    end = js.index('const imageSet=new Map()', start)
    js = js[:start] + """
function medium(a, small=false) {
  return 'Assets/' + (small ? 'Preview/' : 'Art/') + a.id + '.webp'
}
const previewStore = {
  packet: null,
  getItem() { return this.packet },
  setItem(_, value) { this.packet = value }
}
""" + js[end:]
    js = js.replace('localStorage.', 'previewStore.')
    start = js.index("window.addEventListener('storage'")
    end = js.index('function newCard(', start)
    js = js[:start] + js[end:]
    js = '\n'.join(line for line in js.splitlines() if "'load-pocket'" not in line)
    start = js.index('async function readPocketFile(file)')
    end = js.index('function applyImport()', start)
    js = js[:start] + js[end:]
    messages = {
        '信匣存在当前浏览器。备份含信件原文，请妥善保管。':
            '在线版刷新即清空。请用示例文字，想留底可下载备份，在离线版导入。',
        'Letters stay in this browser. Backups include the full text. Keep them private.':
            'Reloading clears this demo. Use sample text. Download a backup to import in the offline edition.',
        '改过的画笺自动存进浏览器。': '演示画笺只在本页暂存，刷新后清空。',
        'Edits save in this browser.': 'This demo clears edits on reload.',
        '换浏览器或移动网页文件前请先备份。两端可以用同一份 JSON 合并信匣。':
            '本页可导出 JSON。请在离线版合并备份。',
        'Back up before moving the file or switching browsers. Both editions can merge the same JSON.':
            'Export a JSON backup here. Use the offline edition to merge it.',
        "t('已在信匣','In Letters')": "t('刷新即清空','Clears on reload')",
        "t('已存入信匣','Saved in Letters')": "t('已暂存，刷新即清空','Saved until reload')",
        '第一张，写给谁？': '用示例文字试写。刷新后清空。',
        'Who will you write to first?': 'Try sample text. Reloading clears edits.',
    }
    for before, after in messages.items():
        js = sub(js, before, after)
    if any(term in js for term in ('localStorage', 'sessionStorage', 'read-pocket', 'indexedDB')):
        raise ValueError('Review storage and import changes')
    # The first page remains the Back target, including a link opened in a new tab.
    # Avoid pushState on startup, which would trap Back after a browser reload.
    js = sub(js, 'recordStep()\ndraw()', """
const landing = location.hash.slice(1).match(/^(gallery|mail|compare|cut|write)(?:-(\\d+))?$/)
if(landing) {
  const n=Number(landing[2]||1)
  const a=nth(n)
  if(a){
    const kind=landing[1]
    if(kind==='gallery'||kind==='mail')route={kind,scroll:0}
    else {
      const prev=route
      if(kind==='compare')route={kind,prev,p:pageOf(a).number-1,mode:'side',linked:true,
          target:n%2===0,lenses:[lens(),lens()],split:.5}
      if(kind==='cut')route={kind,prev,n,piece:zoomOf(a),edit:false}
      if(kind==='write')route={kind:'compose',prev,letter:newCard(a),backSide:false,wasKept:false}
    }
  }
}
recordStep()
draw()
notice(t('在线试用 · 请用示例文字，刷新即清空','Preview · Sample text only. Reloading clears edits.'),'info')
""")
    return js


def render():
    atlas = json.loads((A / 'Catalog.json').read_bytes())
    assert len(atlas['works']) == 2 * len(atlas['scenes']) == 48
    for a in atlas['works']:
        for folder in ['Preview', 'Art']:
            assert (A / folder / (a['id'] + '.webp')).is_file()
    credits = {p.stem: p.read_text('utf-8') for p in sorted((A / 'License').glob('*.txt'))}
    assert len(credits) == 3
    fonts = []
    for key, (family, style, weight) in FAMILIES.items():
        assert (A / 'Font' / (key + '.woff2')).is_file()
        fonts.append("@font-face{font-family:'%s';font-style:%s;font-weight:%s;font-display:swap;"
                     "src:url('Assets/Font/%s.woff2') format('woff2')}" % (family, style, weight, key))
    css = '\n'.join(fonts + [(W / (name + '.css')).read_text('utf-8') for name in STYLES])
    icon = 'data:image/svg+xml,' + quote((W / 'mark.svg').read_text('utf-8').strip(), safe='')
    html = (W / 'paper.html').read_text('utf-8')
    html = sub(html, 'img-src data: blob:; font-src data:', "img-src 'self' data: blob:; font-src 'self' data:")
    html = sub(html, '<input type="file" accept=".json,application/json" id="read-pocket" hidden>', '')
    js = scripts()
    assert '</script' not in js.lower() and '</style' not in css.lower()
    for key, value in dict(ICON=icon, STYLES=css, CODE=js, MUSEUM=json_text(atlas),
                           CREDITS=json_text(credits), MEDIA='').items():
        html = sub(html, '@@' + key + '@@', value)
    return html.encode('utf-8')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--check', action='store_true', help='Compare without writing.')
    args = p.parse_args()
    output = D / 'index.html'
    result = render()
    if args.check:
        if not output.is_file() or output.read_bytes() != result:
            raise SystemExit('Run python3 Tools/site.py and review index.html')
    else:
        if output.is_symlink() or (output.exists() and b'Fieldpost' not in output.read_bytes()[:1100]):
            raise FileExistsError(output)
        output.write_bytes(result)
    print('Fieldpost hosted reader:', len(result), 'bytes, 48 works, memory only')
