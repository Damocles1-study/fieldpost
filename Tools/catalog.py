"""Build the parallel Chinese / English catalogue. One set of positions for SwiftUI and the web."""
from pathlib import Path
import re,json
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
DIR=ROOT/'Layout'
def read(file):return json.loads(file.read_text(encoding='utf8'))
def write(file,item,indent=None):
    file.write_text(json.dumps(item,indent=indent,ensure_ascii=False,separators=(',',':')if indent is None else None)+'\n',encoding='utf8')
NAMES="""梵高|文森特·梵高|Vincent van Gogh
莫奈|克劳德·莫奈|Claude Monet
尾形光琳|尾形光琳|Ogata Kōrin
石涛|石涛|Shitao
彼得·亨利·埃默森|彼得·亨利·埃默森|Peter Henry Emerson
安娜·阿特金斯|安娜·阿特金斯|Anna Atkins
赵孟頫|赵孟頫|Zhao Mengfu
葛饰北斋|葛饰北斋|Katsushika Hokusai
歌川广重|歌川广重|Utagawa Hiroshige
玛丽·卡萨特|玛丽·卡萨特|Mary Cassatt
老彼得·勃鲁盖尔|老彼得·勃鲁盖尔|Pieter Bruegel the Elder
酒井抱一|酒井抱一|Sakai Hōitsu
八大山人|八大山人|Bada Shanren
马丁·约翰逊·赫德|马丁·约翰逊·赫德|Martin Johnson Heade
据奥杜邦画稿制版|据约翰·詹姆斯·奥杜邦画稿|After John James Audubon
修拉|乔治·修拉|Georges Seurat
温斯洛·霍默|温斯洛·霍默|Winslow Homer
塞尚|保罗·塞尚|Paul Cézanne
倪瓒|倪瓒|Ni Zan
托马斯·科尔|托马斯·科尔|Thomas Cole
弗雷德里克·埃德温·丘奇|弗雷德里克·埃德温·丘奇|Frederic Edwin Church"""
NAMES={k:[cn,en]for k,cn,en in [s.split('|')for s in NAMES.splitlines()]}
HOUSES={'met':'纽约大都会艺术博物馆','ng':'华盛顿国家美术馆','get':'盖蒂博物馆','cm':'克利夫兰艺术博物馆'}
SHORT={'ng61379':'Woman with a Parasol','ng46654':'Rouen Cathedral in Sunlight','ng46524':'Rouen Cathedral, West Façade',
 '55433':'Sudden Shower at Shin-Ōhashi','45434':'Under the Wave off Kanagawa','ng61368':'Little Girl in a Blue Armchair',
 '39664':'Irises at Yatsuhashi','ng61244':'Cattleya Orchid and Three Hummingbirds','918293':'Bay-breasted Warbler',
 '49143-DP-19449-006':'Birds in a Lotus Pond','10497':'The Oxbow','20639':'The Oxbow, Study','cm125234':'Low Tide at Pourville',
 'cm136510':'Water Lilies','437658':'La Grande Jatte, Study on Canvas','459117':'La Grande Jatte, Study on Panel'}
# Recto used by gallery thumbnails and cards. The study and stamp cutter retain all photographed edges.
EDGE={'436535':(.034,.042,.035,.038),'40508':(0,.012,0,.013),'436524':(.011,.012,.011,.017),
 '435809':(.011,.011,.011,.011),'53423-DP704940':(.035,.07,.036,.068),'436527':(.042,.036,.042,.04),
 '438015':(.014,.016,.014,.016),'11145':(.01,.011,.01,.011),'436530':(.011,.012,.011,.012),
 '10497':(.014,.016,.014,.016),'20639':(.03,.043,.03,.044),'437658':(.008,.01,.01,.009),
 '459117':(.043,.066,.043,.066),'670922':(.035,0,.035,0),'10481':(.009,.009,.01,.012)}
def zhDate(v):
    return v.replace('18th century','18 世纪').replace('c. ','约 ').replace('ca. ','约 ').replace('dated ','').replace('after 1709','1709 年后')
def build():
    alt=read(DIR/'Details.json')
    collection=read(DIR/'works.json')
    keys=list(collection)
    centres={el[0]:list(map(float,el[1:])) for line in (DIR/'Print.txt').read_text().splitlines() if (el:=line.split()) and el[0]!='#'}
    assert list(centres)==keys
    works=[]
    for n,(id,q)in enumerate(collection.items()):
        src=ROOT/'Assets'/'Art'/(id+'.webp')
        with Image.open(src) as im:w,h=im.size
        art,title=q['zh'].split('　',1)
        obj=alt.get(id)
        assert obj is not None,id
        assert len(obj['details'])==3 and len(obj['alt'])==2
        for detail in obj['details']:
            r=detail['side']*min(w,h)/2
            for xy,side in [('x',w),('y',h)]:
                assert r-3<=detail[xy]*side<=side-r+3,(id,xy)
        stamp=q['date'].replace("dated ","").replace("ca. ","c.").replace("c. ","c.").replace("18th century","XVIII").replace("after ",">")
        stamp=re.sub(r'^(\d\d)(\d\d)/\1',r'\1\2/',stamp)
        works.append(dict(id=id,number=n+1,artist=NAMES[art],name=[title,SHORT.get(id,q['title'])],
            title=q['title'],date=[zhDate(q['date']),q['date']],year=stamp,
            museum=[HOUSES[q['place']],q['collection']],source=q['url'],license=q['designation'].replace('   ',' '),
            rights=q['rights_url'],numberInCollection=q['accession'],credit=q['credit'],width=w,height=h,margin=EDGE.get(id,[0]*4),centre=centres[id],**obj))
    sets=[]
    text=(DIR/'Exhibition.txt').read_text().strip().split('\n\n')
    frames=(DIR/'Frames.txt').read_text().strip().splitlines()
    assert len(works)==48 and len(frames)==len(text)==24
    def cut(s):return s.replace('|','\n')
    for n,(s,f) in enumerate(zip(text,frames)):
        z,e,t,opening,verse,cn,en,sa,sb,sc,sd=s.splitlines()
        id,bg,accent,*crop=f.split()
        assert keys[n*2]==id
        # The optional breaks are editorial marks, never part of a stored letter.
        plain=lambda zh,en: [cut(zh).replace('~',''),cut(en).replace('~',' ')]
        narrow=lambda zh,en: [cut(q).replace('~','\n') for q in (zh,en)]
        assert all(not any(not part.strip()for part in re.split(r'[|~]',line))for line in (sa,sb,sc,sd))
        sets.append(dict(number=n+1,first=id,second=keys[n*2+1],group=t.split(' '),heading=[cut(z),cut(e)],
                verse=[cut(opening),cut(verse)],note=[cn,en],folio=[plain(sa,sb),plain(sc,sd)],
                narrowFolio=[narrow(sa,sb),narrow(sc,sd)],
                background=bg,accent=accent,crop=list(map(float,crop))))
    write(ROOT/'Assets'/'Catalog.json',dict(works=works,scenes=sets))
    print('48 works,',sum(w['id']in alt for w in works),'edited,',len(sets),'encounters')
if __name__=='__main__':build()
