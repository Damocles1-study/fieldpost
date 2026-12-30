#!/usr/bin/env python3
"""Optional. Regenerate the two compact web subsets after writing new copy.
Supply the original OFL fonts along with their licences. The app ships built subsets.
"""
from pathlib import Path
import argparse,re
from fontTools.ttLib import TTFont
from fontTools import subset
D=Path(__file__).resolve().parents[1]
def chars():
    contents=''.join([f.read_text(encoding='utf-8') for f in [D/'Assets'/'Catalog.json',*(D/'Swift').glob('*.swift'),*(D/'Web').glob('*.js'),*(D/'Web').glob('*.html')] if f.exists()])
    text=''.join(sorted(set(re.findall(r'[\u2e80-\u9fff\uf900-\ufaff\ufe10-\ufe4f\uff01-\uffef\U00020000-\U000323af]',contents))))
    return text+'，。、！？：；…“”‘’《》〈〉「」『』（）【】︐︑︒︕︖︓︔︙﹁﹂﹃﹄︵︶︽︾︿﹀︱— 　舟暮柚笑昵称间自选墨伞青缎宋楷旧笺萤哥惜别灶芦柿歇祝静疏林侣闻蝉梦梢回信鸿丹遥云薄碧柳汀梁波月船西上云影半盏钟歌岚溪茶夏荷兰潮来雨北京上海生快乐新年好愿顺遂平安小满山海故乡长乐未央你好呀陌上花开亲爱晚霞陈林李刘苏周张姜徐唐吴赵黄徐朱齐杨顾王阿禾余星桥酒日黄昏汪尚吴黎何夏晨雨雅晴夜恭喜生日过年好'
def remake(src,stem):
    font=TTFont(src)
    opt=subset.Options()
    opt.name_IDs=['*'];opt.name_languages=['*']
    opt.hinting=False
    opt.layout_features=['locl','vert','vrt2','vkrn','vhal','ccmp','liga']
    opt.desubroutinize=True
    worker=subset.Subsetter(options=opt)
    worker.populate(text=chars())
    worker.subset(font)
    post='Fieldpost'+stem
    full='Fieldpost '+stem
    ids={1:full,2:'Regular',3:'FP01;'+post+'-Regular',4:full+' Regular',6:post+'-Regular',16:full,17:'Regular'}
    for record in font['name'].names:
        if record.nameID in ids:record.string=ids[record.nameID].encode(record.getEncoding())
    if 'CFF 'in font:
        cff=font['CFF '].cff
        cff.fontNames[0]=post+'-Regular'
        root=cff.topDictIndex[0]
        root.FullName=full+' Regular';root.FamilyName=full
        for i,fd in enumerate(getattr(root,'FDArray',[])): fd.FontName=post+'-'+str(i)
    dst=D/'Assets'/'Font'/('fp-'+stem.lower()+'.woff2')
    font.flavor='woff2';font.save(dst)
    print(dst.name,len(TTFont(dst).getBestCmap()),dst.stat().st_size)
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('song',type=Path,help='SourceHanSerifSC-Regular.otf')
    parser.add_argument('kai',type=Path,help='LXGWWenKai-Regular.ttf')
    args=parser.parse_args()
    remake(args.song,'Book')
    remake(args.kai,'Brush')
