import SwiftUI
import AppKit
import Foundation

@main @MainActor enum Proof {
    static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        try! FileManager.default.createDirectory(atPath:"Proofs",withIntermediateDirectories:true)
        for arg in CommandLine.arguments.dropFirst() {
            autoreleasepool {render(arg)}
        }
    }
    static func render(_ arg:String){
        let q=arg.components(separatedBy:":")
        let f=q.first!,w=Double(q[1])!,h=Double(q[2])!
        let scale=Double(q[3])!
        let desk=Desk(archive:Archive(nil))
        let night=q.contains("dark")
        if q.contains("en"){desk.toggleLanguage()}
        if q.contains("big"){desk.toggleLabels()}
        if let n=Int(q[4]){desk.selectScene((n-1)%24)}
        if q.contains("gallery") {
            desk.go(.gallery)
            if q.contains("dense"){desk.dense=true}
            if q.contains("saved"){desk.savedOnly=true}
            if let p=q.first(where:{$0.hasPrefix("seek/")}){desk.search=String(p.dropFirst(5))}
        }
        if q.contains("index"){desk.open(.index)}
        if q.contains("study") {
            let ar=desk.museum.works[(Int(q[4])!-1)%48]
            desk.open(.study(ar.id))
            desk.isImmersive=q.contains("full")
            if q.contains("zoom"){desk.glass=Glass(factor:2.33,x:0.63,y:0.35)}
            if q.contains("original"){desk.showOriginal=true}
        }
        if q.contains("compare") {
            desk.open(.compare(desk.page))
            if q.contains("overlay"){desk.mode = .reveal}
            if q.contains("unlink"){desk.coupled=false;desk.rightActive=true}
            if q.contains("zoom"){desk.glass=Glass(factor:2.13,x:0.64,y:0.35)}
        }
        if q.contains("stamp"){
            let art=desk.museum.works[(Int(q[4])!-1)%48]
            if q.contains("write"){desk.invite(art)}
            desk.chooseStamp(art)
            if q.contains("custom"){desk.nudge(6,4)}
            if q.contains("cut"){
                let url=URL(fileURLWithPath:"Proofs/\(f)-stamp.png")
                try! PaperMill.stamp(art,desk.stamped!).write(to:url)
            }
        }
        if q.contains("card") || q.contains("compose") {
            let art=desk.museum.works[(Int(q[4])!-1)%48]
            desk.invite(art)
            var note=desk.writing!
            note.posted=Date(timeIntervalSince1970:1781280000)
            if q.contains("sign"){
                note.to=desk.say("阿禾，","Dear June,")
                note.from=desk.say("远舟","Julian")
            }
            if q.contains("v"){note.script = .columns}
            if q.contains("script"){note.script = .brush}
            if q.contains("P"){note.format = .portrait}
            if q.contains("D"){note.format = .postcard}
            if q.contains("fit"){note.fitted=true}
            for stock in Stock.allCases where q.contains(stock.rawValue){note.stock=stock}
            if q.contains("long"){note.message=String(repeating:note.message,count:5)}
            if q.contains("longer"){note.message=String(repeating:note.message,count:15)}
            if q.contains("empty"){note.message=""}
            if q.contains("mix"){note.message="上海的雨停了。\nThe tide is turning.\n海风里又有了五月的味道。"}
            if q.contains("fr"){note.to="Zoë，";note.message="L’eau et l’été\n就在那只小船旁边。";note.from="星河"}
            if q.contains("back"){desk.toggleSide=true}
            desk.writing=note
            if q.contains("card"){
                let sheet=Impression(note)
                let path=URL(fileURLWithPath:"Proofs/\(f)")
                if sheet.body.fits{
                    let image=try! PaperMill.raster(sheet,scale:scale)
                    try! PaperMill.png(image,dpi:scale*254,art:art).write(to:path.appendingPathExtension("png"))
                    if q.contains("pdf") {
                        try! PaperMill.make(note,as:.pdf).write(to:path.appendingPathExtension("pdf"))
                        try! PaperMill.make(note,as:.sheet).write(to:URL(fileURLWithPath:"Proofs/\(f)-cut.pdf"))
                    }
                    print("\(f) \(sheet.body.size) \(sheet.body.runs.count) lines \(image.width)×\(image.height)")
                }else{print("\(f) Full")}
                return
            }
        }
        if q.contains("mail"){
            desk.go(.mail)
            if q.contains("stored") {
                for n in [35,5,9,25,19,27,4,2,1]{
                    let art=desk.museum.works[n-1]
                    var l=Letter(painting:art.id,lang:n%2,piece:art.details[1],message:desk.museum.pair(art).folio[art.verso ? 1:0][n%2])
                    l.format=Format.allCases[n%3]
                    l.stock=Stock.allCases[n%5]
                    desk.saveWriting(l)
                }
                desk.leaveWriting()
            }
        }
        let root=Shell().environmentObject(desk)
            .environment(\.colorScheme,night ? .dark:.light)
            .frame(width:w,height:h)
        let cg:CGImage
        if q.contains("host"){
            let r=NSRect(x:0,y:0,width:w,height:h)
            let view=NSHostingView(rootView:root)
            let window=NSWindow(contentRect:r,styleMask:[.borderless],backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false
            window.appearance=NSAppearance(named:night ? .darkAqua:.aqua)
            view.frame=r;window.contentView=view
            window.display()
            RunLoop.main.run(until:Date().addingTimeInterval(q.contains("pause") ? 3.2:0.17))
            view.layoutSubtreeIfNeeded()
            let bmp=view.bitmapImageRepForCachingDisplay(in:r)!
            view.cacheDisplay(in:r,to:bmp)
            cg=bmp.cgImage!
            window.close()
        }else {
            let renderer=ImageRenderer(content:root)
            renderer.scale=scale
            renderer.proposedSize=ProposedViewSize(width:w,height:h)
            cg=renderer.cgImage!
        }
        let bytes=NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])!
        let path=URL(fileURLWithPath:"Proofs/\(f).png")
        try! bytes.write(to:path)
        print("\(f)  \(cg.width) x \(cg.height)")
    }
}
