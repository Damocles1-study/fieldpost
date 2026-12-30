import SwiftUI
import AppKit

// The left page has three measures: the title, its short reading line, and a slightly wider footer.
// Keep the physical mark at the gutter. Leave its die-cut edge free of the text, even at 780 pt.
struct Wander:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    let grid: Spread

    var body: some View {
        let page=desk.front,work=desk.museum.work(page.first)
        let left=grid.inner*(grid.narrow ? 0.405:0.39)
        let right=grid.inner-left
        let foot=clamp(grid.height*0.146,76,145)
        let h=min(grid.height-grid.head-foot,right*1.25)
        let stamp=min(grid.width*0.097,h*0.202)
        let offset=min(grid.width*0.079,left-230)
        let w=left-max(12,offset)
        VStack(spacing:0){
            HStack(spacing:0){
                Lead(grid:grid,work:work,page:page,width:w,total:left,height:h)
                    .frame(width:left,height:h,alignment:.leading)
                Button{desk.open(.study(work.id))}label:{
                    Artwork(art:work,crop:page.window(in:work.size,ratio:right/h))
                        .frame(width:right,height:h)
                }
                .buttonStyle(InkButton(kind:.art))
                .accessibilityLabel(desk.str(work.name))
                .accessibilityValue(desk.str(work.alt))
                .accessibilityHint(desk.say("查看全画","See the full painting"))
                .help(desk.say("看全画","View painting"))
                .overlay(alignment:.topLeading) {
                    GutterStamp(art:work,size:stamp)
                        .offset(x:-stamp*0.35,y:h*0.045)
                }
            }
            .id(page.id)
            .transition(still ? .identity : .opacity)
            .animation(still ? nil:.easeInOut(duration:0.32),value:page.id)
            HStack(spacing:0) {
                Folio(grid:grid,page:page,width:w)
                    .frame(width:left,alignment:.leading)
                PaintingCaption(art:work,space:right,type:grid.type,large:!grid.narrow) {
                    desk.open(.study(work.id))
                }
            }.frame(height:foot)
        }.frame(width:grid.inner,height:grid.height-grid.head,alignment:.center)
    }
}

struct GutterStamp:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var over=false
    let art:Painting
    let size:CGFloat
    var body:some View{
        let detail=desk.clip(art)
        Button{desk.chooseStamp(art)}label:{
            Postage(art:art,motif:detail,size:size)
                .rotationEffect(.degrees(!still && over ? -3.8:0))
                .scaleEffect(!still && over ? 1.065:1)
                .offset(y:!still && over ? -2:0)
        }
        .buttonStyle(InkButton(kind:.art))
        .onHover{over=$0}
        .animation(still ? nil:.easeOut(duration:0.22),value:over)
        .accessibilityLabel(desk.say("选取邮票","Choose a stamp"))
        .accessibilityValue(desk.str(detail.label))
        .help(desk.say("从画里取一枚邮票","Cut a stamp from this painting"))
    }
}

struct Lead:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let work:Painting
    let page:Encounter
    let width:CGFloat,total:CGFloat,height:CGFloat
    var en:Bool{desk.en}
    var length:CGFloat{min(total*1.36,height)}
    var call:CGFloat{min(17*grid.type,max(13,grid.width*0.012)*grid.type)}
    var headline:CGFloat{
        let n = min(total*0.24,height*(grid.type>1 ? 0.161:0.177))
        return n * (en ? 0.84:1)
    }
    var body:some View{
        let wide=max(width,total-24)
        let size=clamp(length*(en ? 0.0395:0.0312),en ? 16:14.5,en ? 30:23.5)*grid.type
        let short=height<485 || grid.narrow || grid.type>1
        VStack(alignment:.leading,spacing:0){
            if en {
                HStack(spacing:13){
                    Text(page.numberString).monospacedDigit()
                    Rectangle().frame(width:clamp(0.066*length,22,44),height:0.9)
                    Text(page.group[1].uppercased())
                }
                .font(.system(size:clamp(0.023*length,11.5,17)*grid.type,weight:.medium))
                .tracking(1.3).foregroundStyle(ink.color)
            } else {
                Text(page.line(1)).font(Face.latin(clamp(length*0.036,16,28)*grid.type,true))
                .tracking(-0.1).foregroundStyle(ink.color)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth:width*0.718,alignment:.leading)
            }
            DisplayType(page:page,point:headline,width:wide)
                .padding(.top,length*(short ? 0.021:0.042))
                .padding(.bottom,length*(short ? 0.025:(en ? 0.069:0.053)))
            VStack(alignment:.leading,spacing:0){
                ForEach(Array(desk.str(page.verse).components(separatedBy:"\n").enumerated()),id:\.offset){_,line in
                    Text(verbatim:line)
                        .font(Face.display(en,size))
                        .tracking(size*(en ? -0.009:0.043))
                        .lineLimit(1).minimumScaleFactor(0.69)
                        .frame(height:size*(en ? 1.37:1.69),alignment:.leading)
                }
            }
            .foregroundStyle(ink.ink)
            .accessibilityElement(children:.ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(desk.str(page.verse).replacingOccurrences(of:"\n",with:desk.en ? " ":""))
            .padding(.bottom,length*(short ? 0.036:0.067))
            HStack(spacing:clamp(grid.width*0.025,16,39)){
                Primary(text:desk.say("写张画笺","Write a card"),icon:"square.and.pencil",compact:short,font:call){desk.invite(work)}
                TextTool(title:desk.say("两幅对看","Compare"),icon:"rectangle.split.2x1",point:call-0.7,compact:true){desk.open(.compare(page.id))}
            }.fixedSize(horizontal:true,vertical:false)
        }.frame(width:wide,alignment:.leading)
    }
}
struct DisplayType:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let page:Encounter
    let point:CGFloat,width:CGFloat
    var body:some View{
        let en=desk.en
        let lines=desk.str(page.heading).components(separatedBy:"\n")
        let setDown = !en && [3,7,12,18].contains(page.number)
        Group{
            if setDown {
                HStack(alignment:.top,spacing:point*0.13) {
                    ForEach([1,0],id:\.self){n in
                        VStack(spacing:0){
                            ForEach(Array(lines[n].enumerated()),id:\.offset){_,c in
                                Text(verbatim:String(c)).font(Face.song(point*0.91)).fixedSize().frame(height:point*1.01)
                            }
                        }.padding(.top,n==1 ? point*0.31:0)
                    }
                }.padding(.leading,point*0.19)
            } else {
                VStack(alignment:.leading,spacing:0){
                    ForEach([0,1],id:\.self){n in
                        let indent = n==0 ? 0 : (en ? 0:(lines[1].count==1 ? 1.21:0.715))
                        Text(verbatim:lines[n])
                            .font(Face.display(en,point,emphasis:en && n==1))
                            .tracking(point*(en ? -0.048:0.019))
                            .lineLimit(1).minimumScaleFactor(0.59).fixedSize(horizontal:false,vertical:true)
                            .frame(height:point*(en ? 0.982:1.093))
                            .padding(.leading,indent*point)
                            .frame(maxWidth:en ? width*(n==0 ? 0.77:0.94):width,alignment:.leading)
                    }
                }
            }
        }.accessibilityElement(children:.ignore)
            .accessibilityLabel(page.line(desk.lang)).accessibilityAddTraits(.isHeader)
            .foregroundStyle(ink.ink)
    }
}

struct Folio:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let page:Encounter
    let width:CGFloat
    var body:some View{
        let s:CGFloat=(grid.narrow ? 20:24)*grid.type
        HStack(spacing:0){
            Button{desk.open(.index)}label:{
                HStack(spacing:width<260 ? 8:14){
                    Text(page.numberString).font(Face.latin(s)).monospacedDigit()
                    Rectangle().fill(ink.secondary.opacity(0.65))
                        .frame(width:clamp(width*0.14,18,52),height:1)
                    Text(String(desk.museum.scenes.count)).font(Face.latin(s*0.76)).foregroundStyle(ink.secondary)
                }
            }
            .buttonStyle(InkButton(kind:.letter))
            .accessibilityLabel(desk.say("全部主题","All encounters"))
            .accessibilityValue("\(page.number) / \(desk.museum.scenes.count)")
            .help(desk.say("全部主题","All encounters"))
            Spacer(minLength:4)
            PageArrows(side:grid.narrow ? 40:47,point:s*0.96)
                .padding(.trailing,grid.narrow ? 0:-11)
        }.frame(width:width)
    }
}

struct PageArrows:View{
    @EnvironmentObject var desk:Desk
    var side:CGFloat=40
    var point:CGFloat=18
    var body: some View {
        let prefix=desk.pairing && desk.mode == .reveal ? "  ⌘":"  "
        let previous=desk.pairing ? desk.say("上一对","Previous pair"):desk.say("上一页","Previous")
        let next=desk.pairing ? desk.say("下一对","Next pair"):desk.say("下一页","Next")
        HStack(spacing:side*0.15){
            Tool("arrow.left",previous,side:side,point:point,hint:previous+prefix+"←"){desk.pageBy(-1)}
            Tool("arrow.right",next,side:side,point:point,hint:next+prefix+"→"){desk.pageBy(1)}
        }
    }
}

struct PaintingCaption:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    var art:Painting
    let space:CGFloat,type:CGFloat
    var large=true
    let action:()->Void
    var body:some View{
        let a=desk.en
        let fs:CGFloat=large ? (a ? 22:18.5):(a ? 18:16)
        let side:CGFloat=large ? 43:38
        let s=large ? min(1.13,0.00149*space):1
        HStack(spacing:9) {
            Button(action:action){
                ViewThatFits(in:.horizontal){
                    HStack(alignment:.firstTextBaseline,spacing:13){
                        Text(desk.str(art.name)).font(Face.display(a,fs*type))
                        Text(art.byline(desk.lang)).font(.system(size:(large ? 14.5:13.5)*type))
                            .foregroundStyle(ink.secondary)
                    }.fixedSize()
                    VStack(alignment:.leading,spacing:3) {
                        Text(desk.str(art.name)).font(Face.display(a,fs*type))
                        Text(art.byline(desk.lang)).font(.system(size:(large ? 14:12.5)*type))
                            .foregroundStyle(ink.secondary)
                    }
                }.lineLimit(1)
            }
            .buttonStyle(InkButton(kind:.letter,height:max(56,50*type)))
            .help(desk.say("查看作品","View painting"))
            Spacer(minLength:0)
            HStack(spacing:0) {
                SaveArt(art:art,side:side,size:max(16,18*s))
                Tool("arrow.up.left.and.arrow.down.right",desk.say("看全画","View full painting"),side:side,point:max(16,18*s),action:action)
            }.padding(.trailing,-8)
        }.frame(width:space)
    }
}
