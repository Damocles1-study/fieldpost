import SwiftUI
import AppKit
import Foundation

struct Fold:Shape {
    var points:[CGPoint]
    init(_ coords:[Double]){
        points=stride(from:0,to:coords.count,by:2).map{CGPoint(x:coords[$0]/54,y:coords[$0+1]/40)}
    }
    func path(in rect:CGRect)->Path{
        Path{p in
            for (i,a) in points.enumerated() {
                let pt=CGPoint(x:rect.minX+a.x*rect.width,y:rect.minY+a.y*rect.height)
                if i==0{p.move(to:pt)}else{p.addLine(to:pt)}
            }
            p.closeSubpath()
        }
    }
}
struct IconMaster:View {
    let variant:Int
    let small:Bool
    func paint(_ s:String)->Color{
        let n=UInt32(s,radix:16)!
        return Color(.sRGB,red:Double(n>>16&255)/255,green:Double(n>>8&255)/255,blue:Double(n&255)/255)
    }
    var body:some View{
        let white=variant==1
        let tint=variant==2
        let scale:CGFloat=small ? 1.09:1
        let t:CGFloat=variant==3 ? 1024:830
        let frame=RoundedRectangle(cornerRadius:variant==3 ? 0:183,style:.continuous)
        let base=white ? ["FFFEF9","F9EED6","EAD9BB"]:(tint ? ["156474","0E454C","153939"]:["EB652F","CB391B","AA281D"])
        let a=white ? "EA5129":"FFFFF9"
        let b=white ? "B02E1C":"F6E1C1"
        let c=white ? "8B2019":"FFD1A5"
        let d=white ? "C8311E":"FFF6E1"
        ZStack{
            frame
                .fill(LinearGradient(colors:base.map{paint($0)},startPoint:.topLeading,endPoint:.bottomTrailing))
                .frame(width:t,height:t)
                .shadow(color:.black.opacity(variant==3 ? 0:0.21),radius:16,y:13)
            ZStack{
                Fold([4,33.8,13,21.6,10.2,16,20.9,23.2])
                    .fill(paint(b))
                Fold([29.4,11.4,35,0.1,40.1,5.2])
                    .fill(paint(c))
                Fold([0,5.8,25.4,15.5,36,10.7,22,21.9])
                    .fill(paint(a))
                Fold([0,5.8,25.4,15.5,22,21.9])
                    .fill(paint(d))
                if !small{
                    Fold([22.8,31.9,34.2,23.5,28.5,31.1]).fill(paint(c))
                }
                Fold([8.6,39.4,26.3,20.9,42,6.4,47.5,7.2,54,11.1,46.9,10.8,40.7,17.9,35.3,20.3])
                    .fill(LinearGradient(colors:[paint(a),paint(d)],startPoint:.top,endPoint:.bottomLeading))
                Fold([8.6,39.4,35.3,20.3,42,6.4,26.3,20.9])
                    .fill(LinearGradient(colors:[paint(b),paint(a)],startPoint:.bottomLeading,endPoint:.topTrailing))
            }.frame(width:625*scale,height:482*scale)
                .offset(x:6,y:-2)
                .shadow(color:Color.black.opacity(small ? 0:0.11),radius:7.6,y:6.3)
        }.frame(width:1024,height:1024)
    }
}
@main @MainActor enum DrawIcon {
    static func main()throws{
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        let path=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
        let variant=Int(CommandLine.arguments.last ?? "") ?? 0
        for n in [16,32,128,256,512]{
            for scale in [1,2]{
                let output=ImageRenderer(content:IconMaster(variant:variant,small:n*scale<48))
                output.scale=CGFloat(n*scale)/1024
                let file="icon_\(n)x\(n)"+(scale==1 ? "":"@2x")+".png"
                let data=NSBitmapImageRep(cgImage:output.cgImage!).representation(using:.png,properties:[:])!
                try data.write(to:path.appendingPathComponent(file))
            }
        }
    }
}
