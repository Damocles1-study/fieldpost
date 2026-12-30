import SwiftUI
import AppKit

// Unit coordinates are tied to the photographed image, not to the displayed preview.
// A mouse press beyond the square moves its centre. Inside it, preserve the grab offset.
struct StampDrag {
    let rect:CGRect
    let image:CGSize
    let original:Motif
    let press:CGPoint
    var fixed:CGPoint?
    init(piece:Motif,press:CGPoint,image:CGSize) {
        self.original=piece;self.image=image;self.press=press
        let box=piece.rect(in:image)
        self.rect=box
        let limit=max(5,min(box.width*0.24,12))
        let centre=box.insetBy(dx:box.width*0.2,dy:box.height*0.2)
        if !centre.contains(press),abs(abs(press.x-box.midX)-box.width/2)<=limit,
           abs(abs(press.y-box.midY)-box.height/2)<=limit{
            fixed=CGPoint(x:press.x<box.midX ? box.maxX:box.minX,y:press.y<box.midY ? box.maxY:box.minY)
        }
    }
    func piece(_ pt:CGPoint)->Motif {
        let w=image.width,h=image.height
        if let p=fixed {
            let signX:CGFloat=press.x>p.x ? 1:-1,signY:CGFloat=press.y>p.y ? 1:-1
            let maxLen=min(signX>0 ? w-p.x:p.x,signY>0 ? h-p.y:p.y)
            let size=clamp(max((pt.x-p.x)*signX,(pt.y-p.y)*signY),min(w,h)*0.075,maxLen)
            return original.adjusted(x:(p.x+signX*size/2)/w,y:(p.y+signY*size/2)/h,side:size/min(w,h),in:image)
        }
        let x=pt.x + (rect.contains(press) ? rect.midX-press.x:0)
        let y=pt.y + (rect.contains(press) ? rect.midY-press.y:0)
        return original.adjusted(x:x/w,y:y/h,in:image)
    }
}
struct ViewFinder: View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Local private var drag:StampDrag?
    @Local private var pinch:Motif?
    let art:Painting
    let piece:Motif
    var body:some View{
        GeometryReader { geo in
            let s=art.stampZone.size.contained(in:geo.size)
            let box=piece.rect(in:s)
            ZStack(alignment:.topLeading){
                Artwork(art:art,crop:art.stampZone)
                Path { path in
                    path.addRect(CGRect(origin:.zero,size:s))
                    path.addRect(box)
                }.fill(Color.black.opacity(0.325),style:FillStyle(eoFill:true))
                Rectangle().stroke(Color.white.opacity(0.87),lineWidth:1.45)
                    .frame(width:box.width,height:box.height)
                    .offset(x:box.minX,y:box.minY)
                Path { path in
                    let line=clamp(box.width*0.15,4.0,16)
                    for i in [-1.0,1.0]{
                        for j in [-1.0,1.0] {
                            let p=CGPoint(x:box.midX+i*(box.width/2+0.9),y:box.midY+j*(box.height/2+0.9))
                            path.move(to:CGPoint(x:p.x-i*line,y:p.y))
                            path.addLine(to:p)
                            path.addLine(to:CGPoint(x:p.x,y:p.y-j*line))
                        }
                    }
                }
                .stroke(.white,style:StrokeStyle(lineWidth:clamp(box.width*0.054,2,4.2),lineCap:.square))
                .shadow(color:.black.opacity(0.5),radius:2)
            }
            .frame(width:s.width,height:s.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0)
                .onChanged{e in
                    if drag==nil {drag=StampDrag(piece:piece,press:e.startLocation,image:s)}
                    if let drag,(!drag.rect.contains(drag.press) || e.location != e.startLocation){
                        desk.stamped=art.inAlbum(drag.piece(e.location))
                    }
                }.onEnded{_ in drag=nil})
            .gesture(MagnifyGesture().onChanged{e in
                if pinch==nil {pinch=piece}
                if let q=pinch { desk.stamped=art.inAlbum(q.adjusted(side:q.side*e.magnification,in:art.stampZone.size))}
            }.onEnded{_ in pinch=nil})
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(desk.say("邮票取景框","Stamp frame"))
            .accessibilityValue(desk.str(piece.label)+", \(Int(100*piece.x))%, \(Int(100*piece.y))%")
            .accessibilityAction(named:desk.say("向左","Left")){desk.nudge(-1,0)}
            .accessibilityAction(named:desk.say("向右","Right")){desk.nudge(1,0)}
            .accessibilityAction(named:desk.say("向上","Up")){desk.nudge(0,-1)}
            .accessibilityAction(named:desk.say("向下","Down")){desk.nudge(0,1)}
            .accessibilityAdjustableAction {d in desk.changeCrop(d == .increment ? 1:-1)}
            .frame(width:geo.size.width,height:geo.size.height)
        }
    }
}
struct StampDesk:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    let grid:Spread
    let art:Painting
    var piece:Motif{desk.stamped ?? desk.clip(art)}
    var local:Motif{art.onDesk(piece)}
    var small:Bool{grid.compact || grid.type>1}
    var body:some View{
        let bar=clamp(grid.head*0.84,64,85)
        let room=grid.height-bar
        let right=clamp(grid.inner*0.32,263,451)
        let gap=clamp(grid.inner*0.062,35,86)
        let left=grid.inner-right-gap
        VStack(spacing:0){
            FeatureBar(grid:grid,title:desk.say("取枚邮票","Choose a stamp")){
                let title=desk.say("存为 PNG","Save PNG")
                TextTool(title:title,icon:"square.and.arrow.down",point:13.6*grid.type,compact:true){
                    desk.exportStamp(art,piece)
                }.disabled(desk.exportBusy)
                .help(desk.say("只存邮票图像","Save the stamp alone"))
            }
            HStack(spacing:gap){
                VStack(spacing:0){
                    ViewFinder(art:art,piece:local)
                    cropScale(left)
                        .frame(height:small ? 72:96)
                }.frame(width:left)
                selection(right,height:room)
            }
            .frame(width:grid.inner,height:room)
        }
    }
    func cropScale(_ w:CGFloat)->some View{
        let title=desk.say("取景大小","Frame size")
        let binding=Binding<Double>(get:{local.side},set:{n in
            desk.stamped=art.inAlbum(local.adjusted(side:n,in:art.stampZone.size))
        })
        return HStack(spacing:8) {
            if w>565{
                Text(desk.str(art.name)).font(Face.display(desk.en,18*grid.type))
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength:5)
            } else {
                Spacer(minLength:0)
            }
            HStack(spacing:3) {
                Tool("square",desk.say("缩小取景框","Smaller frame"),side:32,point:12){desk.changeCrop(-1)}
                Slider(value:binding,in:0.075...1)
                    .frame(width:clamp(w*0.33,145,259))
                    .controlSize(.regular)
                    .accessibilityLabel(title)
                    .accessibilityValue("\(Int(100*local.side))%")
                Tool("square",desk.say("扩大取景框","Larger frame"),side:36,point:20){desk.changeCrop(1)}
                Tool("arrow.counterclockwise",desk.say("还原取景","Reset crop"),side:35,point:15){
                    desk.stamped=art.details[0]
                }.padding(.leading,9)
            }
            if w<=565 {Spacer(minLength:0)}
        }
    }
    func selection(_ width:CGFloat,height:CGFloat)->some View{
        let sw=min(width*0.455,height*(small ? 0.25:0.27))
        let tile=min(width*0.29,height*0.155)
        let cap=clamp(height*0.027,14,22)
        let f=min(small ? 14.7:16.5,width/18.2)
        let lang=desk.en
        return VStack(alignment:.center,spacing:0){
            Postage(art:art,motif:piece,size:sw)
                .padding(.leading,sw*0.99)
                .padding(.vertical,sw*0.084)
                .accessibilityHidden(true)
            Text(desk.str(piece.label))
                .font(Face.display(lang,cap*(lang ? 1.28:1.03),emphasis:lang))
                .tracking(lang ? -0.12:1.1)
                .lineLimit(1)
                .padding(.top,height*0.026)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment:.top,spacing:min(width*0.048,24)){
                ForEach(Array(art.details.enumerated()),id:\.offset){i,detail in
                    let name=desk.str(detail.label)
                    let chosen=piece==detail
                    Button{
                        withAnimation(still ? nil:.easeOut(duration:0.157)){desk.stamped=detail}
                    }label:{
                        VStack(spacing:11){
                            Image(decorative:Pictures.shared.stamp(art,detail,preview:false),scale:1)
                                .resizable().interpolation(.high)
                                .frame(width:tile,height:tile)
                            if lang {
                                Circle().fill(chosen ? ink.color:Color.clear).frame(width:6,height:6)
                            }else {
                                Text(name).font(.system(size:clamp(tile*0.13,12.4,14)*grid.type,weight:chosen ? .semibold:.regular))
                                    .lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                                    .foregroundStyle(chosen ? ink.color:ink.graphite)
                                    .frame(width:tile+4)
                                    .overlay(alignment:.bottom){
                                        if chosen{Circle().fill(ink.color).frame(width:5,height:5).offset(y:10)}
                                    }
                            }
                        }
                    }.buttonStyle(InkButton(kind:.art))
                    .accessibilityLabel(name)
                    .accessibilityAddTraits(chosen ? .isSelected:[])
                    .help(name+"  \(i+1)")
                }
            }.frame(height:tile+(lang ? 22:52),alignment:.top)
                .padding(.top,clamp(height*(small ? 0.047:0.06),18,56))
            HStack(spacing:clamp(width*0.074,14,25)){
                if desk.writing != nil{
                    Primary(text:desk.say("贴上画笺","Use on card"),icon:"checkmark",compact:small,font:f){desk.acceptStamp(art)}
                }else {
                    Primary(text:desk.say("用这枚",width<322 ? "Use":"Use stamp"),icon:"checkmark",compact:small,font:f){desk.acceptStamp(art)}
                    TextTool(title:desk.say("写张画笺","Write a card"),icon:width<304 && lang ? "":"square.and.pencil",point:f-0.6,compact:true){
                        desk.acceptStamp(art,writeNow:true)
                    }
                }
            }
            .fixedSize(horizontal:true,vertical:false)
            .padding(.top,clamp(height*(small ? 0.04:0.051),12,47))
        }
        .frame(width:width)
        .padding(.bottom,height*(small ? 0.05:0.093))
    }
}
extension Desk {
    func nudge(_ dx:Double,_ dy:Double,by:Double=0.015){
        guard let p=stamped,let art=current else{return}
        let s=art.stampZone.size,r=min(s.width,s.height)*by,q=art.onDesk(p)
        stamped=art.inAlbum(q.adjusted(x:q.x+r*dx/s.width,y:q.y+r*dy/s.height,in:s))
    }
    func changeCrop(_ step:Int){
        guard let p=stamped,let art=current else{return}
        if step==0{stamped=art.details[0]}
        else {let q=art.onDesk(p);stamped=art.inAlbum(q.adjusted(side:q.side*pow(1.15,Double(step)),in:art.stampZone.size))}
    }
}
