import SwiftUI
import AppKit

extension Color {
    init(_ hex: String, alpha: Double = 1) {
        let n=UInt32(hex.trimmingCharacters(in:CharacterSet(charactersIn:"#")),radix:16) ?? 0
        self.init(.sRGB,red: Double((n>>16)&255)/255, green:Double((n>>8)&255)/255, blue:Double(n&255)/255,opacity:alpha)
    }
}
struct Pigment {
    let paper:Color
    let ink:Color
    let graphite:Color
    let secondary:Color
    let color:Color
    let action:Color
    let onAction:Color
    let under:Color
    let hair:Color
    let dark:Bool
    init(_ night:Bool = false, _ spread:Encounter? = nil, stronger:Bool=false) {
        dark=night
        if !night {
            paper=Color(spread?.background ?? "F8F6EE",alpha:1)
            ink=Color(stronger ? "101511":"202620",alpha:1)
            graphite=Color(stronger ? "272A24":"424941",alpha:1)
            secondary=Color(stronger ? "3E413A":"656459",alpha:1)
            color=Color(spread?.accent ?? "AB351F",alpha:1)
            action=Color(spread?.accent ?? "B23C23",alpha:1)
            onAction=Color("FFFFFF",alpha:1)
            under=Color("EFEDE3",alpha:1)
            hair=Color("25271D",alpha:stronger ? 0.55:0.18)
        } else {
            paper=Color("1B201E",alpha:1)
            ink=Color("F7F3E6",alpha:1)
            graphite=Color("E2DDCD",alpha:1)
            secondary=Color(stronger ? "EAE6DA":"B9B9AB",alpha:1)
            color=Color("F7A087",alpha:1)
            action=Color("F5A58B",alpha:1)
            onAction=Color("241912",alpha:1)
            under=Color("262D29",alpha:1)
            hair=Color("ECEFE9",alpha:stronger ? 0.6:0.24)
        }
    }
}
extension EnvironmentValues {
    private struct InkKey: EnvironmentKey {static let defaultValue=Pigment()}
    var paint:Pigment {
        get{self[InkKey.self]}
        set{self[InkKey.self]=newValue}
    }
}
enum Face {
    static func song(_ n:CGFloat, bold:Bool=false)->Font {
        .custom(bold ? "STSongti-SC-Black":"STSongti-SC-Regular",fixedSize:n)
    }
    static func latin(_ n:CGFloat,_ italic:Bool=false)->Font { .custom(italic ? "Baskerville-Italic":"Baskerville",fixedSize:n) }
    static func display(_ english:Bool,_ n:CGFloat,emphasis:Bool=false)->Font {
        english ? latin(n,emphasis):song(n,bold:emphasis)
    }
}
extension CGSize {
    func contained(in limit:CGSize) -> CGSize {
        let z=min(limit.width / max(1,width),limit.height / max(1,height))
        return .init(width:max(0,width*z),height:max(0,height*z))
    }
}
func clamp(_ v:CGFloat, _ lo:CGFloat,_ hi:CGFloat)->CGFloat {min(hi,max(lo,v))}
struct Swallow: Shape {
    func path(in rect:CGRect) -> Path {
        let w=rect.width/54,h=rect.height/40
        var result=Path()
        func piece(_ pairs:[(CGFloat,CGFloat)]){
            for (n,point) in pairs.enumerated(){
                let xy=CGPoint(x:rect.minX+w*point.0,y:rect.minY+h*point.1)
                if n==0{result.move(to:xy)}else{result.addLine(to:xy)}
            }
            result.closeSubpath()
        }
        piece([(0,5.8),(25.4,14.8),(36.5,10.6),(22.4,21.5)])
        piece([(10,16),(19.6,22.5),(0.6,31.7),(12.4,20.9)])
        piece([(9,39),(25,21.1),(41.5,5.9),(47.4,6.9),(54,10),(46.6,10.1),(40.5,17.3),(35.4,19.6)])
        piece([(28.8,11.1),(35,1),(38.7,5.2)])
        piece([(23.6,30.4),(33.5,23.1),(28.6,30.4)])
        return result
    }
}
struct TicketPaper:Shape {
    func path(in b:CGRect)->Path {
        var p=Path()
        let nx=14,ny=17
        let dx=b.width/CGFloat(nx),dy=b.height/CGFloat(ny)
        let r=0.32*min(dx,dy)
        p.move(to:b.origin)
        func edge(_ x:CGFloat,_ y:CGFloat,_ ux:CGFloat,_ uy:CGFloat,_ d:CGFloat,_ n:Int){
            func at(_ a:CGFloat,_ b:CGFloat=0)->CGPoint{
                .init(x:x+a*ux-b*uy,y:y+a*uy+b*ux)
            }
            for k in 0..<n {
                let a=(CGFloat(k)+0.5)*d
                p.addLine(to:at(a-r))
                p.addCurve(to:at(a,r),control1:at(a-r,0.552285*r),control2:at(a-0.552285*r,r))
                p.addCurve(to:at(a+r),control1:at(a+0.552285*r,r),control2:at(a+r,0.552285*r))
            }
            p.addLine(to:at(CGFloat(n)*d))
        }
        edge(b.minX,b.minY,1,0,dx,nx)
        edge(b.maxX,b.minY,0,1,dy,ny)
        edge(b.maxX,b.maxY,-1,0,dx,nx)
        edge(b.minX,b.maxY,0,-1,dy,ny)
        p.closeSubpath()
        return p
    }
}

struct StampPaper:View {
    let art:Painting
    let motif:Motif
    var width:CGFloat
    var miniature=false
    var body: some View {
        let side=width*0.806
        ZStack(alignment:.top){
            TicketPaper().fill(Color("FFFDF4",alpha:1))
            VStack(spacing:0){
                Image(decorative:Pictures.shared.stamp(art,motif,preview:miniature),scale:1)
                    .resizable().interpolation(.high).frame(width:side,height:side)
                HStack(alignment:.firstTextBaseline,spacing:0){
                    Text("FIELDPOST").font(Face.latin(width*0.079)).tracking(width*0.007)
                    Spacer(minLength:0)
                    HStack(alignment:.firstTextBaseline,spacing:width*0.009){
                        Text("No.").font(Face.latin(width*0.058,true))
                        Text(art.stampNumber).font(Face.latin(width*0.115))
                    }
                }.foregroundStyle(Color("232B25",alpha:1))
                .frame(width:side,height:width*0.198)
                .padding(.top,width*0.001)
            }.padding(.top,width*0.096)
        }.frame(width:width,height:width*1.175)
        .accessibilityHidden(true)
    }
}
// The curved lines are a cancellation applied to the selected image. The year belongs to the painting.
struct Cancellation: View {
    var year:String
    let size:CGFloat
    var ink:Color=Color("272622",alpha:1)
    var body: some View {
        let d=size*0.509,w=size*0.525
        ZStack(alignment:.trailing){
            Path {p in
                    for k in 0..<4 {
                        let y=size*(0.042+CGFloat(k)*0.038)
                        p.move(to:.init(x:0,y:y))
                        for h in 0..<3{
                            let x=CGFloat(h)*w/3
                            p.addCurve(to:.init(x:x+w/3,y:y),control1:.init(x:x+w/10,y:y-size*0.055),control2:.init(x:x+w/5,y:y+size*0.055))
                        }
                    }
            }.stroke(ink,lineWidth:max(0.73,size*0.0057)).frame(width:w,height:size*0.2).offset(x:-size*0.485)
            ZStack{
                Circle().stroke(ink,lineWidth:max(0.7,size*0.0062))
                Circle().inset(by:d*0.044).stroke(ink,lineWidth:max(0.43,size*0.0033))
                VStack(spacing:d*0.055){
                    Text("寄 景").font(Face.song(d*0.126,bold:true)).tracking(d*0.026)
                    Rectangle().frame(height:size*0.005)
                    Text(year).font(Face.latin(d*(year.count<=5 ? 0.22:(year.count<8 ? 0.174:0.146)))).tracking(d*0.004).lineLimit(1).minimumScaleFactor(0.74)
                    Rectangle().frame(height:size*0.005)
                    Text("FIELDPOST").font(Face.latin(d*0.083)).tracking(d*0.009)
                }.fixedSize(horizontal:false,vertical:true)
                 .frame(width:d*0.83)
            }.frame(width:d,height:d)
        }.frame(width:size,height:d,alignment:.trailing)
         .foregroundStyle(ink).accessibilityHidden(true)
    }
}
struct Postage:View {
    let art:Painting
    let motif:Motif
    let size:CGFloat
    var reverse=false
    var chosen:Bool=false
    var miniature=false
    @Environment(\.paint) private var ink
    var body:some View {
        let w=size
        ZStack{
            StampPaper(art:art,motif:motif,width:w,miniature:miniature)
                .rotationEffect(.degrees(reverse ? -7.3:7.8))
                .shadow(color:.black.opacity(0.13),radius:1.25,x:0,y:1.35)
                .shadow(color:.black.opacity(ink.dark ? 0.32:0.13),radius:w*0.067,x:w*0.023,y:w*0.049)
            Cancellation(year:art.year,size:1.36*w,ink:ink.ink)
                .opacity(ink.dark ? 0.75:0.77)
                .rotationEffect(.degrees(reverse ? 13 : -13))
                .offset(x:w*(reverse ? 1.14 : (ink.dark ? -1.091:-0.932)),y:w*(reverse ? 0.096:0.058))
                .allowsHitTesting(false)
        }
        .frame(width:w,height:w*1.18).contentShape(Rectangle())
    }
}
struct Artwork:View {
    let art:Painting
    var crop:CGRect?=nil
    var preview=false
    var body:some View{
        GeometryReader { g in
            let size=g.size
            let r=crop ?? cropped(.init(origin:.zero,size:art.size),ratio:size.width/max(size.height,1))
            let z=max(size.width/max(r.width,1),size.height/max(r.height,1))
            Image(decorative:Pictures.shared.get(art,preview:preview),scale:1)
                .resizable().interpolation(.high)
                .frame(width:CGFloat(art.width)*z,height:CGFloat(art.height)*z)
                .offset(x:-r.midX*z+size.width/2,y:-r.midY*z+size.height/2)
                .frame(width:size.width,height:size.height,alignment:.topLeading)
                .clipped()
        }
    }
}
struct InkButton: ButtonStyle {
    enum Kind{case plain,solid,quiet,wash,letter,art}
    let kind:Kind
    var size:CGFloat=15
    var height:CGFloat=44
    var fixed:CGFloat?
    var active=false
    @Environment(\.paint) private var p
    @Environment(\.accessibilityReduceMotion) private var less
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration)->some View{
        PressedButton(content:configuration.label,kind:kind,size:size,height:height,fixed:fixed,active:active,pressed:configuration.isPressed)
            .opacity(enabled ? 1:0.45)
    }
    struct PressedButton:View{
        let content:ButtonStyleConfiguration.Label
        var kind:Kind
        var size:CGFloat
        var height:CGFloat
        var fixed:CGFloat?
        var active:Bool,pressed:Bool
        @Local private var over=false
        @Environment(\.paint) private var p
        @Environment(\.accessibilityReduceMotion) private var less
        @Environment(\.isEnabled) private var enabled
        var body:some View{
            let hovering=over && enabled
            content
                .font(.system(size:size,weight:kind == .solid || active ? .semibold:.medium))
                .lineLimit(1).minimumScaleFactor(0.9)
                .padding(.horizontal,fixed != nil || kind == .letter || kind == .art ? 0:(kind == .solid ? size*1.6 : size*0.72))
                .frame(width:fixed,height:kind == .art ? nil : height)
                .foregroundStyle(kind == .solid ? p.onAction : (active || (hovering && kind != .art) ? p.color : p.ink))
                .background {
                    if kind == .solid {Capsule().fill(p.action)}
                    else if kind == .wash || (kind == .quiet && (hovering || pressed)) {Capsule().fill(p.ink.opacity(hovering ? 0.106:0.074))}
                }
                .contentShape(Rectangle())
                .opacity(pressed ? 0.68 : (hovering && kind == .solid ? 0.86 : 1))
                .scaleEffect(less || kind != .solid || !pressed ? 1:0.975)
                .animation(less ? nil : .easeOut(duration:0.138),value:pressed)
                .onHover{over=$0}
        }
    }
}
struct Tool:View {
    let icon:String
    let label:String
    var active=false
    var side:CGFloat=42
    var point:CGFloat=18
    var hint:String?=nil
    let action:()->Void
    init(_ icon:String,_ label:String,active:Bool=false,side:CGFloat=42,point:CGFloat=18,hint:String?=nil,action:@escaping () ->Void){
        self.icon=icon;self.label=label;self.active=active;self.side=side;self.point=point;self.hint=hint;self.action=action
    }
    var body:some View{
        Button(action:action){Image(systemName:icon).font(.system(size:point,weight:.regular)).imageScale(.medium)}
            .buttonStyle(InkButton(kind:.quiet,height:side,fixed:side,active:active))
            .accessibilityLabel(label).help(hint ?? label)
    }
}
struct Primary:View {
    let text:String
    var icon:String
    var compact=false
    var font:CGFloat=15
    let action:()->Void
    var body:some View{
        Button(action:action){
            HStack(spacing:8){
                if !icon.isEmpty {Image(systemName:icon).font(.system(size:font+1,weight:.medium)).offset(y:-0.5)}
                Text(text)
            }
        }.buttonStyle(InkButton(kind:.solid,size:font,height:compact ? 40:50))
         .fixedSize(horizontal:true,vertical:false)
    }
}
struct TextTool:View {
    var title:String
    var icon:String=""
    var point:CGFloat=14
    var active=false
    var compact=false
    let action:()->Void
    var body:some View{
        Button(action:action){
            HStack(spacing:7){
                if !icon.isEmpty{ Image(systemName:icon).font(.system(size:point+1,weight:.medium))}
                Text(title)
            }
        }
        .buttonStyle(InkButton(kind:compact ? .letter:.plain,size:point,height:42,active:active))
    }
}
struct SaveArt:View {
    @EnvironmentObject var desk:Desk
    let art: Painting
    var side:CGFloat=42
    var size:CGFloat=18
    var body:some View{
        let isSaved=desk.saved(art)
        let title = (isSaved ? desk.say("取消收藏","Remove bookmark"):desk.say("收藏","Bookmark")) + " " + desk.str(art.name)
        Tool(isSaved ? "bookmark.fill":"bookmark",title,active:isSaved,side:side,point:size){desk.bookmark(art)}
    }
}
