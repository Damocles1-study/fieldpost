import SwiftUI
import AppKit

// Each painting keeps its aspect ratio, even the scroll. Break the whole wall into lines at once
// so that opening up the last line never strands a narrow portrait by itself.
struct Hang:Identifiable {
    let pieces:[Painting]
    let height:CGFloat
    let widths:[CGFloat]
    var id:Int {pieces[0].number}
    static func wall(_ works:[Painting],width:CGFloat,gap:CGFloat,goal:CGFloat,minLabel:CGFloat)->[Hang]{
        let count=works.count
        guard count>0 else{return []}
        var score=Array(repeating:CGFloat.greatestFiniteMagnitude,count:count+1)
        var best=Array(repeating:(end:0,h:CGFloat.zero),count:count)
        score[count]=0
        for i in stride(from:count-1,through:0,by:-1){
            var total:CGFloat=0,minAspect:CGFloat=6
            for j in i..<min(count,i+7) {
                let r=works[j].rectoRatio
                total+=r;minAspect=min(minAspect,r)
                let target=(width-gap*CGFloat(j-i))/total
                if target<50{break}
                let last=j==count-1
                let opt=last ? min(target,goal*1.27):target
                let penalty=pow(log(opt/goal),2)*6 + pow(max(0,(minLabel-opt*minAspect)/minLabel),2)*10
                let tail:CGFloat=(last && i>0) ? max(0,1-opt/target)*(j==i ? 1.58:0.71):0
                let value=penalty+tail+score[j+1]+0.53
                if value<score[i]{score[i]=value;best[i]=(j+1,opt)}
            }
        }
        var rows:[Hang]=[],i=0
        while i<count {
            let line=best[i]
            guard line.end>i else{break}
            let items=Array(works[i..<line.end])
            let widths=items.map{$0.rectoRatio*line.h}
            rows.append(Hang(pieces:items,height:line.h,widths:widths))
            i=line.end
        }
        return rows
    }
}

struct SectionTitle:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let title:String
    var number:Int?
    let point:CGFloat
    var body:some View{
        HStack(alignment:.top,spacing:12){
            Text(title).font(Face.display(desk.en,point*(desk.en ? 1.08:0.93)))
                .tracking(point*(desk.en ? -0.042:0.032))
                .foregroundStyle(ink.ink)
                .lineLimit(1).fixedSize()
                .accessibilityAddTraits(.isHeader)
            if let number{
                Text(String(number))
                    .font(Face.latin(point*0.45,true)).foregroundStyle(ink.color)
                    .padding(.top,point*0.099)
                    .monospacedDigit()
            }
        }
    }
}

struct Seek:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @FocusState private var focus:Bool
    @Binding var value:String
    let placeholder:String
    var wake:Bool=false
    var submit:()->Void={}
    var body:some View{
        let fs=14.5*desk.typeScale
        HStack(spacing:10){
            Image(systemName:"magnifyingglass").font(.system(size:fs))
                .foregroundStyle(focus ? ink.color:ink.secondary).accessibilityHidden(true)
            TextField(placeholder,text:$value,prompt:Text(placeholder).foregroundColor(ink.secondary))
                .font(.system(size:fs)).textFieldStyle(.plain).focused($focus)
                .accessibilityLabel(placeholder)
                .onSubmit{if !value.trimmed.isEmpty{submit()}}
                .onExitCommand {if value.isEmpty {focus=false}else{value=""}}
            if !value.isEmpty {
                Tool("xmark.circle.fill",desk.say("清除","Clear"),side:26,point:fs+1){
                    value="";focus=true
                }.foregroundStyle(ink.secondary)
            }
        }
        .padding(.horizontal,15).frame(height:40*desk.typeScale)
        .background(ink.ink.opacity(0.058),in:Capsule())
        .overlay {
            if focus {Capsule().stroke(ink.color,lineWidth:1.6)}
        }
        .onAppear{
            if wake {focus=true;desk.activateSearch=0}
        }.onChange(of:desk.activateSearch){_,n in
            if n != 0 {focus=true;desk.activateSearch=0}
        }
    }
}

struct Blank:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    var symbol:String
    var text:String
    var detail:String=""
    var label:String
    var icon:String=""
    var action:()->Void
    var body:some View {
        VStack(spacing:14){
            Image(systemName:symbol).font(.system(size:35,weight:.light)).foregroundStyle(ink.secondary)
                .accessibilityHidden(true)
            Text(text).font(Face.display(desk.en,27*desk.typeScale))
                .lineLimit(2).multilineTextAlignment(.center)
            if !detail.isEmpty {
                Text(detail).font(.system(size:14*desk.typeScale)).foregroundStyle(ink.graphite)
            }
            TextTool(title:label,icon:icon,point:15*desk.typeScale,active:true,action:action)
        }.padding(20)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

struct Gallery:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    var results:[Painting] {desk.searchResults}
    var gap:CGFloat {clamp(grid.inner*(desk.dense ? 0.016:0.026),16,49)}
    var goal:CGFloat{
        if desk.dense {return clamp(grid.inner / 6.4,155,312)}
        return clamp(grid.inner/4.08,225,440)
    }
    var filter: String {desk.search+"—"+(desk.group ?? "")+"—\(desk.savedOnly)"}
    var body:some View{
        let list=results
        VStack(spacing:0) {
            HStack(alignment:.center,spacing:12) {
                SectionTitle(title:desk.say("画集","Collection"),number:list.count,point:grid.title)
                Spacer(minLength:12)
                Seek(value:$desk.search,placeholder:desk.say("画名、画家、年份","Title, artist or year"),wake:desk.activateSearch>0){
                    if let a=list.first {desk.open(.study(a.id))}
                }.frame(width:clamp(grid.inner*0.27,228,356))
            }
            .padding(.top,grid.compact ? 0:8)
            .frame(width:grid.inner)
            groups.frame(width:grid.inner).padding(.top,grid.compact ? 3:10)
                .padding(.bottom,grid.compact ? 13:23)
            if list.isEmpty{
                unavailable
            }else{
                let rows=Hang.wall(list,width:grid.inner,gap:gap,goal:goal,minLabel:(desk.dense ? 111:173)*grid.type)
                wall(rows)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
    }
    @ViewBuilder var groups:some View{
        let p=(grid.narrow ? 13.5:15)*grid.type
        let links=desk.groups
        let gap=clamp(grid.inner*(desk.en ? 0.018:0.026),14,37)
        HStack(spacing:gap){
            select(nil,point:p)
            ForEach(links,id:\.self){name in select(name,point:p)}
            Spacer(minLength:4)
            HStack(spacing:6){
                let on=desk.savedOnly
                Button{desk.savedOnly.toggle()}label:{
                    HStack(spacing:7){
                        Image(systemName:on ? "bookmark.fill":"bookmark")
                        if !(grid.narrow && desk.en && grid.type>1){
                            Text(desk.say("已收藏","Saved"))
                        }
                    }
                }.buttonStyle(InkButton(kind:.plain,size:p,active:on))
                    .accessibilityLabel(desk.say("只看收藏","Show bookmarks only"))
                    .accessibilityAddTraits(on ? .isSelected:[])
                    .help(desk.say("只看收藏","Show bookmarks only"))
                let describe=desk.dense ? desk.say("大图","Larger images"):desk.say("小图","Smaller images")
                Tool(desk.dense ? "square.grid.2x2":"square.grid.3x3",describe,side:37,point:p+2){desk.dense.toggle()}
            }.padding(.trailing,-8)
        }
    }
    func select(_ name:String?,point:CGFloat) ->some View{
        let scene=desk.museum.scenes.first{$0.group[0]==name}
        let title=scene?.group[desk.lang] ?? desk.say("全部","All")
        let active=desk.group==name
        return Button{desk.group=name}label:{
            Text(title).overlay(alignment:.bottom) {
                if active {
                    Rectangle().fill(ink.color).frame(height:1.5).offset(y:8)
                }
            }
        }.buttonStyle(InkButton(kind:.letter,size:point,height:37,active:active))
        .accessibilityAddTraits(active ? .isSelected:[])
    }
    @ViewBuilder var unavailable:some View{
        let none=desk.savedOnly && desk.cabinet.marks.isEmpty
        if none {
            Blank(symbol:"bookmark",text:desk.say("还没有收藏","No bookmarks yet"),label:desk.say("回到画集","See all paintings")){reset()}
        } else {
            Blank(symbol:"magnifyingglass",text:desk.say("没找到画作","No paintings found"),label:desk.say("清除筛选","Clear filters")){reset()}
        }
    }
    func reset(){desk.savedOnly=false;desk.group=nil;desk.search=""}
    @ViewBuilder func wall(_ rows:[Hang])->some View{
        ScrollViewReader{reader in
            ScrollView{
                LazyVStack(alignment:.leading,spacing:desk.dense ? 23:36){
                    ForEach(rows){row in
                        HStack(alignment:.top,spacing:gap){
                            ForEach(Array(row.pieces.enumerated()),id:\.element.id){i,a in
                                Placard(art:a,width:row.widths[i],height:row.height,small:desk.dense)
                            }
                        }.id(row.id)
                    }
                }
                .scrollTargetLayout()
                .frame(width:grid.inner,alignment:.leading)
                .padding(.leading,grid.edge)
                .padding(.top,2)
                .padding(.bottom,grid.head)
                .frame(maxWidth:.infinity,alignment:.leading)
            }
            .scrollPosition(id:$desk.galleryAnchor,anchor:.top)
            .onChange(of:filter){_,_ in
                if let h=rows.first{reader.scrollTo(h.id,anchor:.top)}
            }
        }
    }
}

struct Placard:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var over=false
    var art:Painting
    var width:CGFloat,height:CGFloat
    var small:Bool
    var body:some View{
        let p=(small ? 14:(desk.en ? 19:17))*desk.typeScale
        let fs=(small ? 12:13)*desk.typeScale
        let saveWidth:CGFloat=width>178 ? 33:26
        VStack(alignment:.leading,spacing:0){
            Button{desk.open(.study(art.id))}label:{
                Artwork(art:art,crop:art.recto,preview:width<=595).frame(width:width,height:height)
                    .scaleEffect(!still && over ? 1.013:1)
                    .animation(still ? nil:.easeOut(duration:0.19),value:over)
            }
            .buttonStyle(InkButton(kind:.art))
            .onHover{over=$0}
            .accessibilityLabel(desk.str(art.name)+", "+art.byline(desk.lang))
            .accessibilityValue(desk.str(art.alt))
            .help(desk.str(art.name)+" · "+art.byline(desk.lang))
            HStack(alignment:.top,spacing:2){
                Button{desk.open(.study(art.id))}label:{
                    VStack(alignment:.leading,spacing:4){
                        Text(desk.str(art.name)).font(Face.display(desk.en,p)).lineLimit(2)
                            .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                        if !small {
                            Text(art.byline(desk.lang)).font(.system(size:fs)).foregroundStyle(ink.secondary)
                                .lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.buttonStyle(InkButton(kind:.art))
                .accessibilityHidden(true)
                SaveArt(art:art,side:saveWidth,size:small ? 13:15)
                    .offset(x:4,y:-(saveWidth-p)/2+2)
            }.padding(.top,small ? 10:15)
        }.frame(width:width,alignment:.leading)
        .accessibilityElement(children:.contain)
        .contextMenu{PaintingMenu(art:art)}
    }
}

struct PaintingMenu:View {
    @EnvironmentObject var desk:Desk
    let art:Painting
    var body: some View{
        Button(desk.say("查看作品","View painting"),systemImage:"arrow.up.left.and.arrow.down.right"){desk.open(.study(art.id))}
        Button(desk.say("两幅对看","Compare"),systemImage:"rectangle.split.2x1"){desk.open(.compare(art.sceneIndex))}
        Divider()
        Button(desk.say("取枚邮票","Choose a stamp"),systemImage:"squareshape.dotted.split.2x2"){desk.chooseStamp(art)}
        Button(desk.say("写张画笺","Write a card"),systemImage:"square.and.pencil"){desk.invite(art)}
        Divider()
        Button(desk.saved(art) ? desk.say("取消收藏","Remove bookmark"):desk.say("收藏","Bookmark"),systemImage:desk.saved(art) ? "bookmark.slash":"bookmark"){desk.bookmark(art)}
    }
}
