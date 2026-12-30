import SwiftUI
import AppKit

struct Study:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let art:Painting
    var body:some View{
        let rail=clamp(grid.inner*0.29,261,427)
        let air=clamp(grid.inner*0.058,26,94)
        let stage=Stage(lens:$desk.glass,art:art,original:desk.showOriginal,full:$desk.isImmersive)
        let side=desk.museum.pair(art)
        Group{
            if desk.isImmersive {
                QuietView(grid:grid,stage:stage)
            } else {
                VStack(spacing:0){
                    FeatureBar(grid:grid,title:side.line(desk.lang)){PageArrows().padding(.trailing,7)}
                    if art.rectoRatio>1.89 && grid.width/grid.height<2.22 {
                        ScrollPlate(grid:grid,art:art,stage:stage)
                    }else{
                    HStack(alignment:.center,spacing:air){
                        VStack(spacing:0){
                            stage.id(art.id)
                            HStack(spacing:8){
                                if art.margin.contains(where:{$0>0}){
                                    let text=desk.showOriginal ? desk.say("收起画外边缘","Trim edges"):desk.say("含画外边缘","Show edges")
                                    TextTool(title:text,icon:"viewfinder",point:13*grid.type,active:desk.showOriginal,compact:true){
                                        desk.showOriginal.toggle()
                                        desk.glass=Glass()
                                    }
                                }
                                Spacer(minLength:0)
                                ZoomStrip(lens:$desk.glass,immersive:true,small:grid.narrow)
                            }.padding(.trailing,-8)
                            .frame(height:grid.compact ? 60:84)
                        }.frame(width:grid.inner-rail-air)
                        StudyLabel(grid:grid,art:art,width:rail)
                            .padding(.bottom,grid.compact ? 18:48)
                    }
                    .padding(.top,grid.compact ? 1:13)
                    .padding(.bottom,grid.compact ? 0:15)
                    .frame(width:grid.inner)
                    }
                }
            }
        }
        .sheet(isPresented:$desk.showCredits){Accession(art:art)}
    }
}

struct StudyLabel:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let art:Painting
    let width:CGFloat
    var body:some View{
        let other=desk.museum.partner(art)
        let small=grid.height<715 || grid.narrow || grid.type>1.1
        let title=clamp(width*(desk.en ? 0.131:0.124),30,54)*(small ? 0.85:1)
        let font=(small ? 14.0:15.3)*grid.type
        let accent=ink.dark ? ink.color:Color(desk.museum.pair(art).accent,alpha:1)
        ViewThatFits(in:.vertical) {
            listing(other,small:small,title:title,font:font,accent:accent)
            ScrollView {
                listing(other,small:true,title:title,font:font,accent:accent).padding(.vertical,12)
            }
        }
        .frame(width:width,alignment:.leading)
    }
    func listing(_ other:Painting,small:Bool,title:CGFloat,font:CGFloat,accent:Color)->some View{
        let t=art.composedTitle(desk.lang)
        let en=desk.en
        let sz:CGFloat=small ? 63:82
        let v:CGFloat=small ? 24:39
        let f=desk.clip(art)
        return VStack(alignment:.leading,spacing:0){
            HStack(spacing:13){
                Text(art.stampNumber).font(Face.latin(22,true)).foregroundStyle(accent)
                Rectangle().frame(width:47,height:1).foregroundStyle(accent.opacity(0.68))
                Text(desk.str(art.date)).font(Face.display(en || art.date[0].allSatisfy({$0.isNumber}),18)).foregroundStyle(accent)
                Spacer()
                SaveArt(art:art,side:38,size:18).offset(x:5)
            }.padding(.bottom,small ? 10:17)
            Text(t)
                .font(Face.display(en,title))
                .tracking(title*(en ? -0.031:0.009))
                .lineSpacing(en ? 0:1)
                .lineLimit(3).minimumScaleFactor(0.77).fixedSize(horizontal:false,vertical:true)
                .accessibilityAddTraits(.isHeader)
            Text(desk.str(art.artist)).font(.system(size:font+0.5,weight:.medium)).foregroundStyle(ink.graphite)
                .padding(.top,small ? 7:11)
            Button{desk.showCredits=true}label:{
                HStack(spacing:6){
                    Text(desk.str(art.museum)).font(.system(size:font-1)).multilineTextAlignment(.leading)
                        .fixedSize(horizontal:false,vertical:true).lineLimit(2)
                    Image(systemName:"info.circle").font(.system(size:font-0.1))
                }.foregroundStyle(ink.secondary)
                .padding(.vertical,10)
            }.buttonStyle(InkButton(kind:.art))
            .help(desk.say("画面描述与馆藏记录","Description and credits"))
            .padding(.bottom,v)
            Button{desk.chooseStamp(art)}label:{
                HStack(spacing:19){
                    StampPaper(art:art,motif:f,width:sz)
                        .rotationEffect(.degrees(-5.1))
                        .shadow(color:.black.opacity(0.14),radius:3.2,y:2)
                    VStack(alignment:.leading,spacing:6){
                        HStack(spacing:6){
                            Text(desk.say("取枚邮票","Choose a stamp")).font(.system(size:font,weight:.medium))
                            Image(systemName:"chevron.forward").font(.system(size:font-3))
                        }
                        Text(desk.str(f.label)).font(Face.display(en,font+2,emphasis:en)).lineLimit(2)
                            .multilineTextAlignment(.leading).foregroundStyle(ink.secondary)
                    }
                }
            }.buttonStyle(InkButton(kind:.art))
                .padding(.leading,4).padding(.bottom,v+5)
            HStack(spacing:small ? 15:22){
                Primary(text:desk.say("写张画笺","Write a card"),icon:"square.and.pencil",compact:small,font:min(font,width/19.3)){desk.invite(art)}
                TextTool(title:desk.say("两幅对看","Compare"),icon:en && width<290 ? "":"rectangle.split.2x1",point:min(font-0.5,width/20.2),compact:true){
                    desk.open(.compare(art.sceneIndex))
                }
                .help(desk.say("与", "Compare with ") + desk.str(other.name) + desk.say("对看",""))
            }.fixedSize(horizontal:true,vertical:false)
        }.frame(maxWidth:.infinity,alignment:.leading)
         .padding(.trailing,6)
         .fixedSize(horizontal:false,vertical:true)
    }
}

struct Accession:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.colorScheme) private var mode
    @Environment(\.dismiss) private var dismiss
    var art:Painting
    var body:some View{
        let pigment=Pigment(mode == .dark)
        let fs=14*desk.typeScale
        VStack(alignment:.leading,spacing:0){
            HStack{
                Text(desk.say("画作资料","Object record")).font(.system(size:fs,weight:.semibold))
                Spacer()
                Tool("xmark",desk.say("关闭","Close"),side:31,point:14){dismiss()}.keyboardShortcut(.cancelAction)
            }.padding(.vertical,18)
            ScrollView {
                VStack(alignment:.leading,spacing:18){
                    VStack(alignment:.leading,spacing:5){
                        Text(desk.str(art.name)).font(Face.display(desk.en,31))
                        if art.title != desk.str(art.name){
                            Text(art.title).font(Face.latin(20,true)).foregroundStyle(pigment.graphite)
                        }
                        Text(art.byline(desk.lang)).font(.system(size:fs))
                    }
                    Text(desk.str(art.alt)).font(Face.display(desk.en,17.6*desk.typeScale)).lineSpacing(5)
                    VStack(alignment:.leading,spacing:7) {
                        Text(desk.str(art.museum)).font(.system(size:fs,weight:.medium))
                        if !desk.en {Text(art.museum[1]).font(Face.latin(17.5))}
                        Text(art.numberInCollection+"  ·  "+art.license)
                        if !art.credit.isEmpty{Text(art.credit).foregroundStyle(pigment.secondary)}
                    }.font(.system(size:fs-1))
                }.frame(maxWidth:.infinity,alignment:.leading)
                 .textSelection(.enabled)
            }
            HStack(spacing:25){
                if let url=URL(string:art.source){
                    Link(destination:url){Label(desk.say("馆藏原页","Museum record"),systemImage:"arrow.up.right")}
                }
                if let terms=URL(string:art.rights){
                    Link(destination:terms){Label(desk.say("图像使用","Image use"),systemImage:"arrow.up.right")}
                }
            }.font(.system(size:fs,weight:.medium)).tint(pigment.color)
                .padding(.vertical,23)
        }
        .padding(.horizontal,34).frame(width:521,height:455)
        .foregroundStyle(pigment.ink).background(pigment.paper)
        .environment(\.paint,pigment)
    }
}
struct ScrollPlate:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let art:Painting
    let stage:Stage
    var body:some View{
        let small=grid.compact || grid.type>1
        let fs:CGFloat=(small ? 13.5:15)*grid.type
        VStack(spacing:0){
            stage.id(art.id)
            HStack(spacing:3){
                if art.margin.contains(where:{$0>0}) {
                    TextTool(title:desk.showOriginal ? desk.say("收起画外边缘","Trim edges"):desk.say("含画外边缘","Show edges"),
                             icon:"viewfinder",point:fs-1,active:desk.showOriginal,compact:true){
                        desk.showOriginal.toggle()
                        desk.glass=Glass()
                    }
                }
                Spacer()
                ZoomStrip(lens:$desk.glass,immersive:true,small:small)
            }.frame(height:small ? 43:64)
            HStack(spacing:small ? 13:27){
                VStack(alignment:.leading,spacing:8){
                    Text(desk.str(art.name)).font(Face.display(desk.en,small ? 25:34))
                        .lineLimit(2).accessibilityAddTraits(.isHeader)
                    Button{desk.showCredits=true}label:{
                        HStack(spacing:7){
                            Text(art.byline(desk.lang)).font(.system(size:fs-0.5)).lineLimit(2).multilineTextAlignment(.leading)
                            Image(systemName:"info.circle").font(.system(size:fs))
                        }.padding(.vertical,2)
                    }.buttonStyle(InkButton(kind:.art)).help(desk.say("画面描述与馆藏记录","Description and credits"))
                }
                SaveArt(art:art,side:35,size:17)
                Spacer(minLength:3)
                Button{desk.chooseStamp(art)}label:{
                    HStack(spacing:14){
                        StampPaper(art:art,motif:desk.clip(art),width:small ? 54:75)
                            .rotationEffect(.degrees(-5.1))
                            .shadow(color:.black.opacity(0.14),radius:3.2,y:2)
                        if !small {Text(desk.say("取枚邮票","Choose a stamp")).font(.system(size:fs,weight:.medium))}
                    }
                }.buttonStyle(InkButton(kind:.art))
                    .accessibilityLabel(desk.say("取枚邮票","Choose a stamp"))
                    .help(desk.say("取枚邮票","Choose a stamp"))
                    .padding(.trailing,small ? 4:11)
                TextTool(title:desk.say("两幅对看","Compare"),icon:"rectangle.split.2x1",point:fs-0.5,compact:true){
                    desk.open(.compare(art.sceneIndex))
                }
                Primary(text:desk.say("写张画笺","Write a card"),icon:"square.and.pencil",compact:small,font:fs){desk.invite(art)}
            }.padding(.top,small ? 7:19)
            .padding(.bottom,small ? 25:47)
        }.frame(width:grid.inner)
    }
}
// A visitor looking closely at the bottom of the picture needs the tools to step aside.
// Use a single cancellable timer and leave them in place for keyboard and assistive navigation.
@MainActor final class ViewingTools:ObservableObject {
    @Published private(set) var visible=true
    private var job:Task<Void,Never>?
    private var lastMotion=ContinuousClock.Instant.now
    private var hovering=false
    func wake(pinned:Bool,over:Bool?=nil,delay:Duration = .seconds(2.35)){
        if let over {hovering=over}
        if !visible{visible=true}
        if hovering || pinned {job?.cancel();job=nil;return}
        lastMotion = .now
        if job != nil {return}
        job=Task{[weak self] in
            var left=delay
            while left > .zero{
                do{try await Task.sleep(for:left)}catch{return}
                guard let self,!Task.isCancelled else{return}
                left=delay-self.lastMotion.duration(to:.now)
            }
            guard let self,!Task.isCancelled else{return}
            self.job=nil
            if !self.hovering && !NSApp.isFullKeyboardAccessEnabled {self.visible=false}
        }
    }
    func stop(){job?.cancel();job=nil;hovering=false}
}
struct QuietView:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.accessibilityVoiceOverEnabled) private var voice
    @Environment(\.accessibilitySwitchControlEnabled) private var switches
    @Environment(\.accessibilityReduceMotion) private var still
    @StateObject private var tools=ViewingTools()
    let grid:Spread
    let stage:Stage
    var pinned:Bool{voice || switches || NSApp.isFullKeyboardAccessEnabled}
    var body:some View{
        ZStack {
            Color("101311",alpha:1).ignoresSafeArea()
            stage.padding(grid.narrow ? 6:12)
            VStack(spacing:0){
                HStack{
                    Spacer()
                    Tool("xmark",desk.say("退出看图","Exit viewer"),side:36,point:16,hint:desk.say("退出看图","Exit viewer")+"  esc"){desk.isImmersive=false}
                        .keyboardShortcut(.cancelAction)
                        .background(.black.opacity(0.72),in:Circle())
                        .onHover{tools.wake(pinned:pinned,over:$0)}
                }
                Spacer()
                HStack(spacing:18){
                    PageArrows(side:38,point:17)
                    ZoomStrip(lens:$desk.glass,immersive:true)
                }.padding(.horizontal,9).padding(.vertical,2)
                    .background(.black.opacity(0.77),in:Capsule())
                    .onHover{tools.wake(pinned:pinned,over:$0)}
            }.padding(.horizontal,21).padding(.vertical,17)
                .opacity(tools.visible || pinned ? 1:0)
                .allowsHitTesting(tools.visible || pinned)
                .animation(still ? nil:.easeOut(duration:0.18),value:tools.visible)
        }.environment(\.paint,Pigment(true))
        .onContinuousHover{phase in
            if case .active=phase {tools.wake(pinned:pinned)}
        }
        .onChange(of:stage.art.id,initial:true){tools.wake(pinned:pinned)}
        .onChange(of:desk.glass.factor){tools.wake(pinned:pinned)}
        .onChange(of:pinned){tools.wake(pinned:pinned)}
        .onDisappear{tools.stop()}
    }
}
