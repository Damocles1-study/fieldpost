import SwiftUI
import AppKit

struct Diptych:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let page:Encounter
    var joined:Bool{desk.mode == .reveal}
    func glass(_ second:Bool)->Binding<Glass> {
        Binding(get:{ second && !desk.coupled ? desk.facing:desk.glass },
                set:{q in
            if second {desk.facing=q} else {desk.glass=q}
            if desk.coupled {desk.glass=q;desk.facing=q}
            if desk.rightActive != second {desk.rightActive=second}
        })
    }
    var body:some View{
        let a=desk.museum.work(page.first)
        let b=desk.museum.work(page.second)
        let small=grid.compact
        let gap=clamp(grid.inner*0.028,21,47)
        let measure=grid.inner-gap
        let target=clamp(a.rectoRatio/(a.rectoRatio+b.rectoRatio),0.35,0.65)
        let colA=measure*target
        let colB=measure-colA
        let room=grid.height-clamp(grid.head*0.84,64,85)
        let fs=(desk.en ? clamp(grid.inner*0.019,17,24):clamp(grid.inner*0.016,15.5,21))*grid.type
        VStack(spacing:0){
            FeatureBar(grid:grid,title:page.line(desk.lang)){PageArrows().padding(.trailing,8)}
            if joined && sqrt(a.rectoRatio*b.rectoRatio)*room < grid.inner*0.82 && grid.inner>=691 {
                PortraitPair(grid:grid,a:a,b:b,note:page.note,room:room,font:fs,modes:modes,mag:magnifier)
            }else{
            VStack(spacing:0){
                if joined{
                    GeometryReader{available in
                        let strip:CGFloat=small ? 62:77
                        let h=max(1,available.size.height-strip)
                        let r=sqrt(a.rectoRatio*b.rectoRatio)
                        let box=min(grid.inner,r*h)
                        let col=(min(grid.inner,max(472,box))-gap)/2
                        VStack(spacing:0){
                            Reveal(a:a,b:b,width:box).frame(height:box/r)
                            HStack(spacing:gap){
                                CompareCaption(art:a,width:col,compact:true)
                                CompareCaption(art:b,width:col,compact:true)
                            }.frame(height:strip)
                        }
                        .frame(width:available.size.width,height:available.size.height)
                    }
                }else{
                    GeometryReader{geo in
                        let labelHeight:CGFloat=small ? 68:87
                        let roomForArt=geo.size.height-labelHeight
                        let h=max(1,min(max(colA/a.rectoRatio,colB/b.rectoRatio),roomForArt))
                        let w1=min(colA,h*a.rectoRatio),w2=min(colB,h*b.rectoRatio)
                        let area1=max(min(colA,240),w1),area2=max(min(colB,240),w2)
                        VStack(spacing:0){
                            HStack(alignment:.bottom,spacing:gap){
                                Stage(lens:glass(false),art:a,single:{desk.open(.study(a.id))})
                                    .frame(width:area1,height:min(h,colA/a.rectoRatio))
                                Stage(lens:glass(true),art:b,single:{desk.open(.study(b.id))},right:true)
                                    .frame(width:area2,height:min(h,colB/b.rectoRatio))
                            }
                            HStack(spacing:gap){
                                CompareCaption(art:a,width:area1,compact:small,allowSave:min(area1,area2)>303)
                                CompareCaption(art:b,width:area2,compact:small,allowSave:min(area1,area2)>303)
                            }.frame(height:labelHeight)
                        }.frame(width:geo.size.width,height:geo.size.height)
                    }
                }
                base(fs,small:small)
            }
            .frame(width:grid.inner,height:room)
            }
        }
    }
    @ViewBuilder func base(_ size:CGFloat,small:Bool)->some View{
        let spacing=small ? 19.0:36
        let singleRow=grid.width<1000 || (grid.type>1.1 && grid.width<1180)
        let width=grid.inner*(singleRow ? 1:0.65)
        let read=Text(desk.en ? page.note[1]:balancedCue(page.note[0],size:size,width:width))
            .font(Face.display(desk.en,size))
            .tracking(desk.en ? -0.03:0.46)
            .lineSpacing(size*(desk.en ? 0.19:0.29))
            .foregroundStyle(ink.graphite)
            .fixedSize(horizontal:false,vertical:true)
            .textSelection(.enabled)
            .padding(.top,small ? 6:0)
        if singleRow {
            VStack(alignment:.leading,spacing:small ? 6:11){
                read.frame(maxWidth:.infinity,alignment:.leading)
                HStack(spacing:0){
                    modes
                    Spacer()
                    magnifier
                }
            }.padding(.bottom,small ? 10:18)
        } else {
            HStack(alignment:.center,spacing:spacing){
                read.frame(maxWidth:grid.inner*0.65,alignment:.leading)
                Spacer(minLength:0)
                VStack(alignment:.trailing,spacing:small ? 2:8){
                    modes
                    magnifier
                }
            }.padding(.top,small ? 0:9).padding(.bottom,small ? 14:27)
        }
    }
    var modes:some View{
        let p:CGFloat=(grid.narrow ? 13.5:14.4)*grid.type
        return HStack(spacing:11) {
            ForEach(LayerMode.allCases,id:\.rawValue){v in
                let juxtaposed=v == .facing
                let label=juxtaposed ? desk.say("并排","Side by side"):desk.say("叠看","Overlay")
                let active=desk.mode == v
                Button{
                    desk.mode=v
                }label:{
                    HStack(spacing:7){
                        Image(systemName:juxtaposed ? "rectangle.split.2x1":"square.on.square").font(.system(size:p+1))
                        Text(label)
                    }
                }
                .buttonStyle(InkButton(kind:active ? .wash:.plain,size:p,height:36,active:active))
                .accessibilityAddTraits(active ? .isSelected:[])
            }
        }
    }
    @ViewBuilder var magnifier:some View{
        if !joined{
            HStack(spacing:3){
                let label=desk.coupled ? desk.say("分开缩放","Zoom separately"):desk.say("同步缩放","Link zoom")
                if !desk.coupled {
                    Button{
                        desk.rightActive.toggle()
                    } label:{
                        Text(desk.rightActive ? desk.say("右幅","Right"):desk.say("左幅","Left"))
                            .accessibilityLabel(desk.say("切换缩放画幅","Switch zoom target"))
                    }.buttonStyle(InkButton(kind:.quiet,size:13*grid.type,height:34))
                }
                Tool(desk.coupled ? "link":"link.badge.plus",label,active:desk.coupled,side:36,point:16){
                    desk.coupled.toggle()
                    if desk.coupled {
                        let current=desk.rightActive ? desk.facing:desk.glass
                        desk.facing=current;desk.glass=current
                    }
                }
                ZoomStrip(lens:glass(desk.rightActive),small:true)
            }
        }else{
            HStack(spacing:5){
                Tool("chevron.left",desk.say("分界向左","Move split left"),side:35,point:15){desk.splitBy(-0.1)}
                Button{desk.divider=0.5}label:{
                    Text("\(Int((desk.divider*100).rounded()))%").monospacedDigit()
                }
                .buttonStyle(InkButton(kind:.quiet,size:13*grid.type,height:36,fixed:56))
                .accessibilityLabel(desk.say("分界居中","Centre split"))
                .help(desk.say("分界居中","Centre split"))
                Tool("chevron.right",desk.say("分界向右","Move split right"),side:35,point:15){desk.splitBy(0.1)}
            }
        }
    }
}

struct CompareCaption:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let art:Painting
    var width:CGFloat
    let compact:Bool
    var allowSave:Bool?=nil
    var body:some View{
        let tiny=width<350
        let height:CGFloat=compact ? 55:75
        let p=(desk.en ? (compact ? 17.0:21):(compact ? 15:17.5))*min(desk.typeScale,tiny ? 1.092:1.2)
        let shortTitle=desk.str(art.name)
        HStack(alignment:.center,spacing:4){
            Button{desk.open(.study(art.id))}label:{
                VStack(alignment:.leading,spacing:3) {
                    Text(shortTitle).font(Face.display(desk.en,p)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(art.byline(desk.lang))
                        .font(.system(size:(compact ? 12.5:14)*desk.typeScale)).foregroundStyle(ink.secondary)
                        .lineLimit(tiny ? 2:1).minimumScaleFactor(0.90)
                        .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                }
            }.buttonStyle(InkButton(kind:.letter,height:height))
            .help(shortTitle+" · "+art.byline(desk.lang))
            Spacer(minLength:0)
            if allowSave ?? !tiny {SaveArt(art:art,side:37,size:16)}
            Tool("arrow.up.left.and.arrow.down.right",desk.say("看全画","View painting")+" "+shortTitle,side:33,point:16){desk.open(.study(art.id))}
        }.frame(width:width,height:height)
        .contextMenu{
            Button(desk.saved(art) ? desk.say("取消收藏","Remove Bookmark"):desk.say("收藏","Bookmark"),
                systemImage:desk.saved(art) ? "bookmark.slash":"bookmark"){desk.bookmark(art)}
            Button(desk.say("写张画笺","Write a Card"),systemImage:"square.and.pencil"){desk.invite(art)}
            Button(desk.say("取枚邮票","Choose a Stamp"),systemImage:"viewfinder"){desk.chooseStamp(art)}
        }
    }
}

// A sliding cut, never a stretch. Both rectos cover a common window centred on the work.
struct Reveal:View{
    @EnvironmentObject var desk:Desk
    let a:Painting,b:Painting
    let width:CGFloat
    var body:some View{
        GeometryReader { proxy in
            let ratio=sqrt(a.rectoRatio*b.rectoRatio)
            let size=CGSize(width:ratio,height:1).contained(in:proxy.size)
            let w=size.width,h=size.height
            let pos=w*desk.divider
            let caption=desk.str(a.name)+" / "+desk.str(b.name)
            ZStack(alignment:.leading){
                Artwork(art:b,crop:cropped(b.recto,ratio:ratio)).frame(width:w,height:h)
                Artwork(art:a,crop:cropped(a.recto,ratio:ratio)).frame(width:w,height:h)
                    .mask(alignment:.leading) {Rectangle().frame(width:pos)}
                Rectangle().fill(.white)
                    .frame(width:2,height:h)
                    .shadow(color:.black.opacity(0.8),radius:1)
                    .offset(x:pos-1)
                ZStack{
                    Circle().fill(Color("FFFDF4",alpha:1))
                        .shadow(color:.black.opacity(0.35),radius:4,y:2)
                    Image(systemName:"arrow.left.and.right").font(.system(size:17,weight:.semibold))
                        .foregroundStyle(Color("20281F",alpha:1))
                }.frame(width:36,height:36).offset(x:pos-18,y:h/2-19)
            }
            .frame(width:w,height:h)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0)
                .onChanged{g in desk.divider=clamp(g.location.x/max(1,w),0,1)})
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(caption)
            .accessibilityValue(desk.say("左幅","Left")+" \(Int((100*desk.divider).rounded()))%")
            .accessibilityHint(desk.say("改变两幅画的分界","Adjust the split between paintings"))
            .accessibilityAdjustableAction{direction in desk.splitBy(direction == .increment ? 0.05:-0.05)}
            .frame(width:proxy.size.width,height:proxy.size.height)
        }.frame(width:width)
    }
}
extension Desk {
    func splitBy(_ delta:CGFloat){divider=clamp(divider+delta,0,1)}
}
func balancedCue(_ text:String,size:CGFloat,width:CGFloat)->String {
    let capacity=Int((width-2)/(size+0.46))
    guard capacity>9,text.count>capacity,text.count<=2*capacity else{return text}
    let count=text.count
    let options=Array(text).enumerated().compactMap{n,c->Int? in
        if n+1<=capacity && count-n-1<=capacity && "。！？；，".contains(c) {return n+1}
        return nil
    }
    guard let n=options.min(by:{abs($0*2-count)<abs($1*2-count)}) else{return text}
    return String(text.prefix(n))+"\n"+String(text.dropFirst(n))
}
struct PortraitPair<Mode:View,Mag:View>:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let a:Painting,b:Painting
    let note:Pair
    let room:CGFloat,font:CGFloat
    let modes:Mode,mag:Mag
    var body:some View{
        let w=min(clamp(grid.inner*0.36,293,497),grid.inner-345)
        let gap=clamp(grid.inner*0.05,32,84)
        let left=grid.inner-gap-w
        let inset=clamp(room*0.06,23,58)
        HStack(alignment:.center,spacing:gap) {
            Reveal(a:a,b:b,width:left)
                .padding(.bottom,inset)
            ViewThatFits(in:.vertical) {
                legend(w,min(font,grid.compact ? 17.2:23),small:grid.compact)
                ScrollView{legend(w,min(font,17.3),small:true)}
            }.frame(width:w,alignment:.leading).padding(.bottom,inset*0.55)
        }.frame(width:grid.inner,height:room)
    }
    @ViewBuilder func legend(_ w:CGFloat,_ size:CGFloat,small:Bool)->some View{
        let h:CGFloat=small ? 65:82
        VStack(alignment:.leading,spacing:small ? 10:18){
            modes.padding(.leading,-4)
            VStack(alignment:.leading,spacing:small ? 9:16){
                forArt(a,side:true,width:w,height:h)
                forArt(b,side:false,width:w,height:h)
            }.padding(.vertical,small ? 10:19)
            Text(desk.str(note)).font(Face.display(desk.en,size))
                .lineSpacing(size*0.27).foregroundStyle(ink.graphite)
                .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
            mag.padding(.leading,-8).padding(.top,small ? 2:13)
        }.fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
    }
    func forArt(_ work:Painting,side:Bool,width:CGFloat,height:CGFloat)->some View{
        Button{desk.open(.study(work.id))}label:{
            HStack(spacing:14){
                let box=CGSize(width:height*0.94,height:height)
                let size=work.recto.size.contained(in:box)
                Artwork(art:work,crop:work.recto,preview:true)
                    .frame(width:size.width,height:size.height)
                    .frame(width:box.width,alignment:.leading)
                VStack(alignment:.leading,spacing:5){
                    HStack(spacing:8){
                        Image(systemName:side ? "rectangle.lefthalf.filled":"rectangle.righthalf.filled")
                            .foregroundStyle(ink.color)
                        Text(work.byline(desk.lang)).foregroundStyle(ink.secondary).lineLimit(2)
                    }.font(.system(size:13.3*grid.type))
                    Text(desk.str(work.name)).font(Face.display(desk.en,(desk.en ? 19:16.5)*grid.type))
                        .lineLimit(3).minimumScaleFactor(0.89).fixedSize(horizontal:false,vertical:true)
                }.multilineTextAlignment(.leading)
                Spacer(minLength:2)
                Image(systemName:"chevron.forward").font(.system(size:12)).foregroundStyle(ink.secondary)
            }.padding(.trailing,8)
        }.buttonStyle(InkButton(kind:.art))
            .accessibilityLabel((side ? desk.say("左幅","Left"):desk.say("右幅","Right"))+" "+desk.str(work.name))
            .help(desk.str(work.name))
    }
}
