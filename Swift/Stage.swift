import SwiftUI
import AppKit

// Store the point in the image rather than the point on screen. A portrait and a scroll can
// share a centre, and the point a person pinched stays put across a window resize.
struct Glass:Equatable,Sendable {
    var factor:CGFloat=1
    var x:CGFloat=0.5
    var y:CGFloat=0.5
    static let stop:CGFloat=8
    var percent:String{"\(Int((100*factor).rounded()))%"}
    func bounds(_ art:CGSize,_ view:CGSize)->CGRect{
        let fit=art.contained(in:view)
        let w=fit.width*factor,h=fit.height*factor
        func low(_ fraction:CGFloat,_ dim:CGFloat,_ space:CGFloat)->CGFloat{
            if dim<=space {return (space-dim)/2}
            return clamp(space/2-fraction*dim,space-dim,0)
        }
        return CGRect(x:low(x,w,view.width),y:low(y,h,view.height),width:w,height:h)
    }
    func pinned(_ art:CGSize,_ view:CGSize)->Self{
        let a=bounds(art,view)
        return Self(factor:factor,x:(view.width/2-a.minX)/max(1,a.width),y:(view.height/2-a.minY)/max(1,a.height))
    }
    func zoom(_ scale:CGFloat,at point:CGPoint,art:CGSize,view:CGSize)->Self{
        let next=clamp(scale,1,Self.stop)
        if next<=1 {return Glass()}
        let a=bounds(art,view)
        let x=(point.x-a.minX-(point.x-view.width/2)*factor/next)/max(1,a.width)
        let y=(point.y-a.minY-(point.y-view.height/2)*factor/next)/max(1,a.height)
        return Self(factor:next,x:x,y:y).pinned(art,view)
    }
    func dragged(_ delta:CGSize,art:CGSize,view:CGSize)->Self{
        let a=bounds(art,view)
        let x=(view.width/2-a.minX-delta.width)/max(1,a.width)
        let y=(view.height/2-a.minY-delta.height)/max(1,a.height)
        return Self(factor:factor,x:x,y:y).pinned(art,view)
    }
    func stepping(_ steps:Int)->Self{
        if steps==0 {return Glass()}
        let n=clamp(factor*pow(2,CGFloat(steps)/2),1,Self.stop)
        if n<=1.0001{return Glass()}
        return Self(factor:n,x:x,y:y)
    }
}

enum LayerMode:String,CaseIterable{case facing,reveal}
struct Stage:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var drag:Glass?
    @Local private var pinch:Glass?
    @Binding var lens:Glass
    let art:Painting
    var original=false
    var single:(()->Void)?
    var full:Binding<Bool>?
    var right=false
    var body:some View{
        let rect=original ? CGRect(origin:.zero,size:art.size):art.recto
        GeometryReader { geo in
            let size=geo.size
            let image=lens.bounds(rect.size,size)
            Artwork(art:art,crop:rect)
                .frame(width:image.width,height:image.height)
                .position(x:image.midX,y:image.midY)
                .frame(width:size.width,height:size.height)
                .clipped()
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:3)
                    .onChanged{value in
                        if drag==nil {drag=lens}
                        if let p=drag {lens=p.dragged(value.translation,art:rect.size,view:size)}
                    }
                    .onEnded{_ in drag=nil})
                .gesture(MagnifyGesture(minimumScaleDelta:0.005)
                    .onChanged{value in
                        if pinch==nil{pinch=lens}
                        if let p=pinch {
                            let pt=CGPoint(x:value.startAnchor.x*size.width,y:value.startAnchor.y*size.height)
                            lens=p.zoom(p.factor*value.magnification,at:pt,art:rect.size,view:size)
                        }
                    }
                    .onEnded{_ in pinch=nil})
                .gesture(SpatialTapGesture(count:2).onEnded{value in
                    let next=lens.factor>1.05 ? Glass():lens.zoom(2.75,at:value.location,art:rect.size,view:size)
                    withAnimation(still ? nil:.easeOut(duration:0.196)){lens=next}
                }.exclusively(before:TapGesture().onEnded{
                    if let single {single()}
                    else if let full {full.wrappedValue.toggle()}
                }))
                .onChange(of:desk.displacement){_,d in
                    if let d,(!desk.pairing || right==desk.rightActive){
                        lens=lens.dragged(.init(width:-size.width*d.dx*0.11,height:-size.height*d.dy*0.11),art:rect.size,view:size)
                    }
                }
                .accessibilityElement(children:.ignore)
                .accessibilityLabel(desk.str(art.name))
                .accessibilityValue(desk.str(art.alt)+" "+lens.percent)
                .accessibilityAddTraits(.isImage)
                .accessibilityAdjustableAction{d in lens=lens.stepping(d == .increment ? 1:-1)}
                .accessibilityAction {
                    if let single {single()}
                    else if let full {full.wrappedValue.toggle()}
                }
        }
    }
}

struct ZoomStrip:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    @Binding var lens:Glass
    var immersive=false
    var small=false
    func change(_ v:Int){withAnimation(still ? nil:.easeOut(duration:0.16)){lens=lens.stepping(v)}}
    var body:some View{
        let side:CGFloat=small ? 34:40
        HStack(spacing:1){
            Tool("minus",desk.say("缩小","Zoom out"),side:side,point:15,hint:desk.say("缩小","Zoom out")+"  ⌘−"){change(-1)}
                .disabled(lens.factor<=1.001)
            Button{change(0)}label:{
                Text(lens.percent).monospacedDigit()
                    .font(.system(size:(small ? 12:13)*desk.typeScale,weight:.medium))
            }
            .buttonStyle(InkButton(kind:.quiet,height:side,fixed:small ? 51:62))
            .accessibilityLabel(desk.say("还原大小","Fit to view"))
            .accessibilityValue(lens.percent)
            .help(desk.say("还原大小","Fit to view")+"  ⌘0")
            Tool("plus",desk.say("放大","Zoom in"),side:side,point:15,hint:desk.say("放大","Zoom in")+"  ⌘+"){change(1)}
                .disabled(lens.factor>=Glass.stop-0.001)
            if immersive {
                let t=desk.isImmersive ? desk.say("退出看图","Exit viewer"):desk.say("沉浸看图","Open viewer")
                Tool(desk.isImmersive ? "arrow.down.right.and.arrow.up.left":"arrow.up.left.and.arrow.down.right",t,side:side,point:16,hint:t+"  ⌘⏎"){
                    desk.isImmersive.toggle()
                }.padding(.leading,small ? 3:11)
            }
        }
    }
}
