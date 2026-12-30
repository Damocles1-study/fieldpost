import SwiftUI
import AppKit

struct Spread {
    var width:CGFloat
    var height:CGFloat
    var type:CGFloat
    var narrow:Bool{width<1050}
    var compact:Bool {height<690 || narrow}
    var page:CGFloat{min(width,height*2.19,1952)}
    var inner:CGFloat{floor(page*(narrow ? 0.914:0.888))}
    var edge:CGFloat{(width-inner)/2}
    var inset:CGFloat{min(64,edge)}
    var head:CGFloat{clamp(height*0.12,72,116)}
    var title:CGFloat {clamp(inner*0.047,34,66)}
    var margin:CGFloat{clamp(width*0.029,20,52)}
}

struct Shell:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var still
    var body:some View{
        let home=desk.tab == .wander && desk.top==nil
        let ink=Pigment(scheme == .dark,home ? desk.front:nil,stronger:contrast == .increased)
        GeometryReader{proxy in
            let grid=Spread(width:proxy.size.width,height:proxy.size.height,type:desk.typeScale)
            ZStack{
                ink.paper.ignoresSafeArea()
                routed(grid)
                if let info=desk.remark {Notice(remark:info).transition(.opacity)}
            }
            .foregroundStyle(ink.ink)
            .environment(\.paint,ink)
            .frame(width:grid.width,height:grid.height)
            .animation(still ? nil:.easeOut(duration:0.17),value:desk.remark?.id)
        }
        .ignoresSafeArea(.container,edges:.top)
        .environment(\.locale,Locale(identifier:desk.en ? "en_US":"zh_CN"))
        .tint(ink.action)
    }
    @ViewBuilder func routed(_ grid:Spread)->some View{
        switch desk.top {
        case nil:
            VStack(spacing:0){
                MainNav(grid:grid)
                switch desk.tab {
                case .wander:Wander(grid:grid)
                case .gallery: Gallery(grid:grid)
                case .mail: Mail(grid:grid)
                }
            }
        case .study(let id): Study(grid:grid,art:desk.museum.work(id))
        case .compare(let i): Diptych(grid:grid,page:desk.museum.scenes[i])
        case .compose: Compose(grid:grid)
        case .stamp(let k): StampDesk(grid:grid,art:desk.museum.work(k))
        case .index: Encounters(grid:grid)

        }
    }
}

struct MainNav:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    var body:some View{
        let narrow=grid.narrow,ts=grid.type
        let point:CGFloat=(narrow ? 14:15)*ts
        let leading=max(0,100-grid.edge)
        ZStack{
            Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
            HStack(spacing:0){
                Button{desk.go(.wander)}label:{Brand(narrow:narrow)}
                    .buttonStyle(InkButton(kind:.letter,size:point))
                    .help(desk.say("寄景 · 回到漫游","Fieldpost · Back to Wander"))
                    .accessibilityLabel(desk.say("寄景","Fieldpost"))
                    .padding(.leading,leading)
                Spacer(minLength:0)
                Tool("magnifyingglass",desk.say("搜索画作","Search paintings"),side:41,point:point+3,hint:desk.say("搜索画作","Search paintings")+"  ⌘F"){desk.showGallerySearch()}
                Language(point:point-0.4).padding(.leading,narrow ? 3:12)
            }.frame(width:grid.inner)
            HStack(spacing:narrow ? 8:18){
                ForEach(Tab.allCases){t in
                    let selected=t == desk.tab
                    Button{desk.go(t)}label:{
                        Text(desk.str(t.label))
                            .tracking(desk.en ? 0:0.45)
                            .overlay(alignment:.bottom){
                                if selected {
                                    Circle().fill(ink.color).frame(width:5,height:5)
                                        .offset(y:narrow ? 11:14)
                                }
                            }
                    }.buttonStyle(InkButton(kind:.plain,size:point,active:selected))
                        .accessibilityAddTraits(selected ? .isSelected:[])
                        .help(desk.str(t.label)+"  ⌘\(t.id+1)")
                }
            }.accessibilityElement(children:.contain)
        }.frame(height:grid.head)
    }
}

struct Brand:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let narrow:Bool
    var body:some View{
        HStack(spacing:narrow ? 7:10){
            Swallow().fill(ink.dark ? ink.color:Color("B3341E",alpha:1))
                .frame(width:narrow ? 31:42,height:narrow ? 25:33)
            if desk.en{
                Text("Fieldpost").font(Face.latin(narrow ? 24:30)).tracking(-1.3)
            }else{
                HStack(alignment:.firstTextBaseline,spacing:6){
                    Text("寄景").font(Face.song(narrow ? 22:26,bold:true)).tracking(2.2)
                    if !narrow {Text("Fieldpost").font(Face.latin(20,true)).tracking(-0.6)}
                }
            }
        }.accessibilityElement(children:.combine)
    }
}

struct Language:View {
    @EnvironmentObject var desk:Desk
    var point:CGFloat=14.5
    var body:some View{
        Button{desk.toggleLanguage()}label:{
            Text(desk.say("English","中文")).font(.system(size:point,weight:.semibold))
        }.buttonStyle(InkButton(kind:.letter,size:point))
        .help(desk.say("Switch to English","切换到中文"))
    }
}

struct Back:View{
    @EnvironmentObject var desk:Desk
    var small=false
    var body:some View{
        let title=desk.say("返回","Back")
        if small {
            Tool("chevron.backward",title,point:17,hint:title+"  ⌘["){desk.returnToPrevious()}
        }else{
            TextTool(title:title,icon:"chevron.backward",point:14.5*desk.typeScale,compact:true){desk.returnToPrevious()}
                .help(title+"  ⌘[")
        }
    }
}

struct FeatureBar<Actions:View>:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    let title:String
    @ViewBuilder let actions:()->Actions
    var body:some View{
        ZStack{
            Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
            Text(title).font(.system(size:15*grid.type,weight:.medium))
                .lineLimit(1).truncationMode(.tail)
                .frame(maxWidth:grid.width*(grid.narrow && desk.top == .compose ? 0.295:0.37))
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing:12){
                Back(small:grid.narrow).keyboardShortcut(.cancelAction).padding(.leading,max(95,grid.inset))
                Spacer(minLength:6)
                actions()
                Language(point:14*grid.type)
                    .padding(.leading,grid.narrow ? 1:7)
            }
            .padding(.trailing,grid.inset)
        }.frame(height:clamp(grid.head*0.84,64,85))
    }
}
extension FeatureBar where Actions == EmptyView {
    init(grid:Spread,title:String){
        self.grid=grid;self.title=title;self.actions={EmptyView()}
    }
}

struct Notice:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    var remark:Remark
    var body:some View{
        VStack(spacing:0){
            HStack(spacing:11){
                Image(systemName:remark.symbol)
                Text(remark.message).lineLimit(2)
                if remark.undo{
                    Button(desk.say("撤销","Undo")){desk.undoDeletion()}
                        .buttonStyle(.plain).underline().padding(.leading,8)
                }
            }
            .font(.system(size:14*desk.typeScale,weight:.medium))
            .padding(.vertical,13).padding(.horizontal,21)
            .foregroundStyle(ink.paper).background(ink.ink,in:Capsule())
            .shadow(color:.black.opacity(0.18),radius:16,y:6)
            .accessibilityElement(children:.contain)
            Spacer(minLength:0)
        }.padding(.top,54).allowsHitTesting(remark.undo)
    }
}
