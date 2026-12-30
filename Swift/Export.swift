import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ImageIO

enum PrintError:LocalizedError {
    case image, size, text
    var errorDescription:String?{
        switch self {
        case .image:return "无法生成图像。  Could not render the image."
        case .size:return "纸张尺寸不合。  Invalid paper size."
        case .text:return "文字超出纸面。  The text runs past the edge of the card."
        }
    }
}

@MainActor enum PaperMill {
    static func png(_ image:CGImage,dpi:Double=300,art:Painting?=nil) throws ->Data {
        let data=NSMutableData()
        guard let out=CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil) else {throw PrintError.image}
        var info:[CFString:Any]=[kCGImagePropertyDPIWidth:dpi,kCGImagePropertyDPIHeight:dpi]
        if let art{
            info[kCGImagePropertyPNGDictionary]=[
                kCGImagePropertyPNGTitle:art.title,
                kCGImagePropertyPNGAuthor:art.artist[1],
                kCGImagePropertyPNGDescription:art.museum[1]+" · "+art.numberInCollection+" · "+art.credit+" · "+art.license+" · "+art.source,
                kCGImagePropertyPNGSoftware:"Fieldpost"
            ]
        }
        CGImageDestinationAddImage(out,image,info as CFDictionary)
        guard CGImageDestinationFinalize(out) else {throw PrintError.image}
        return data as Data
    }
    static func stamp(_ art:Painting,_ piece:Motif)throws->Data {
        let stamp=StampPaper(art:art,motif:piece,width:400)
        let image=ImageRenderer(content:stamp)
        image.scale=3
        image.isOpaque=false
        guard let raw=image.cgImage else {throw PrintError.image}
        return try png(raw,art:art)
    }
}

extension Desk{
    func exportStamp(_ work:Painting,_ motif:Motif) {
        let name=say("寄景-邮票-","Fieldpost-Stamp-")+work.stampNumber+".png"
        offerFile(name,.png){
            try PaperMill.stamp(work,motif)
        }
    }
    // The key window can be a transient popover while the export menu dismisses.
    var presentingWindow:NSWindow?{
        NSApp.mainWindow ?? NSApp.windows.first{$0.isVisible && $0.canBecomeMain} ?? NSApp.keyWindow
    }
    func offerFile(_ name:String,_ type:UTType,
                   after:@escaping @MainActor ()->Void={},
                   make:@escaping @MainActor ()throws->Data) {
        guard !exportBusy else{return}
        guard let window=presentingWindow else{
            message=say("请回到寄景窗口，再试一次。","Return to the Fieldpost window and try again.")
            return
        }
        exportBusy=true
        let panel=NSSavePanel()
        panel.allowedContentTypes=[type]
        panel.canCreateDirectories=true
        panel.isExtensionHidden=false
        panel.nameFieldStringValue=name
        panel.beginSheetModal(for:window){[weak self] choice in
            guard let self else{return}
            defer {self.exportBusy=false}
            guard choice == .OK,let url=panel.url else{return}
            do{
                let bytes=try make()
                try bytes.write(to:url,options:.atomic)
                after()
                self.notify(self.say("已存好 ","Saved ")+url.lastPathComponent)
            } catch {self.message=error.localizedDescription}
        }
    }
}
@MainActor extension PaperMill {
    static func raster(_ layout:Impression,scale:CGFloat=2,side:Bool?=nil)throws->CGImage{
        guard layout.body.fits else{throw PrintError.text}
        let s=layout.size
        let pages=side == nil ? layout.pages:1
        let w=Int((s.width*scale).rounded()), h=Int((s.height*scale).rounded())
        guard let context=CGContext(data:nil,width:w,height:h*pages,bitsPerComponent:8,bytesPerRow:0,
                                    space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)
        else{throw PrintError.image}
        context.translateBy(x:0,y:CGFloat(h*pages))
        context.scaleBy(x:CGFloat(w)/s.width,y:-CGFloat(h)/s.height)
        for i in 0..<pages{
            layout.draw(in:context,back:side ?? (i==1))
            context.translateBy(x:0,y:s.height)
        }
        guard let image=context.makeImage() else{throw PrintError.image}
        return image
    }
    static func make(_ letter:Letter,as output:Output)throws->Data{
        let layout=Impression(letter)
        switch output{
        case .png:return try png(raster(layout),dpi:508,art:layout.art)
        case .pdf,.sheet:return try pdf(layout,cut:output == .sheet)
        }
    }
    static func pdf(_ layout:Impression,cut:Bool)throws->Data{
        guard layout.body.fits else{throw PrintError.text}
        let scale:CGFloat=72/254,card=layout.size
        let area=cut ? CGSize(width:2100,height:2970):card
        let count=cut ? 1:layout.pages
        let sheetW=area.width*scale,sheetH=area.height*scale
        let data=NSMutableData()
        var media=CGRect(x:0,y:0,width:sheetW,height:sheetH)
        let work=layout.art
        let info:[CFString:Any]=[
            kCGPDFContextTitle:"Fieldpost · "+work.artist[1]+" · "+work.title,
            kCGPDFContextCreator:"寄景 Fieldpost",
            kCGPDFContextSubject:[work.museum[1],work.numberInCollection,work.credit,work.license,work.source].joined(separator:" · ")
        ]
        guard let out=CGDataConsumer(data:data),let c=CGContext(consumer:out,mediaBox:&media,info as CFDictionary)
        else {throw PrintError.size}
        for side in 0..<count {
            c.beginPDFPage(nil)
            c.saveGState()
            c.translateBy(x:0,y:sheetH);c.scaleBy(x:scale,y:-scale)
            let pieces=cut ? layout.pages:1
            let x=(area.width-card.width)/2
            let y=(area.height-card.height*CGFloat(pieces))/2
            for i in 0..<pieces {
                c.saveGState()
                c.translateBy(x:x,y:y+card.height*CGFloat(i))
                layout.draw(in:c,back:(side+i)==1,pdf:true)
                c.restoreGState()
            }
            if cut {
                let total=card.height*CGFloat(pieces)
                let endX=x+card.width,bottom=y+total
                c.setStrokeColor(CGColor.printing("454844"));c.setLineWidth(0.85)
                for i:CGFloat in [-1,1]{
                    for j:CGFloat in [-1,1]{
                        let u=i>0 ? endX:x,v=j>0 ? bottom:y
                        c.move(to:.init(x:u+i*15,y:v))
                        c.addLine(to:.init(x:u+i*73,y:v))
                        c.move(to:.init(x:u,y:v+j*15))
                        c.addLine(to:.init(x:u,y:v+j*73))
                    }
                }
                c.strokePath()
                if pieces==2{
                    c.setLineDash(phase:0,lengths:[7,5])
                    for i:CGFloat in [-1,1]{
                        let u=i>0 ? endX:x
                        c.move(to:.init(x:u+i*15,y:area.height/2))
                        c.addLine(to:.init(x:u+i*73,y:area.height/2))
                    }
                    c.strokePath();c.setLineDash(phase:0,lengths:[])
                }
                let width=Int(card.width/10),height=Int(card.height/10)
                let tit="\(width) × \(height) mm"
                let zh="按原大打印　\(tit)"+(pieces==2 ? "　依虚线对折，图文朝外":"")
                let en="Print at actual size     \(tit)"+(pieces==2 ? "     Fold at the dashes, image and message facing out":"")
                let run=LetterRun(text:layout.en ? en:zh,family:layout.en ? PrintingFont.roman:PrintingFont.song,
                                  size:31,track:1.05,x:x,y:y-145)
                Impression.set(c,run,ink:CGColor.printing("414138"))
                let credit=layout.art.artist[1]+"   ·   "+layout.art.museum[1]+"   ·   "+layout.art.numberInCollection
                let line=LetterRun(text:credit,family:PrintingFont.roman,size:23,track:0.26,x:x,y:bottom+146)
                Impression.set(c,line,ink:CGColor.printing("54544A"))
            }
            c.restoreGState()
            c.endPDFPage()
        }
        c.closePDF()
        return data as Data
    }
}

extension Desk {
    func fitAdvice(_ note:Letter)->String{
        if note.lines[1].components(separatedBy:.newlines).count>8{
            return say("寄语行数太多，请少分几行。","Remove a few line breaks in the message.")
        }
        if note.lines[0].count>=note.lines[1].count && note.lines[0].count>=note.lines[2].count{
            return say("称呼较长，可以挪几句到寄语里。","Shorten the greeting or move part of it into the message.")
        }
        if note.lines[2].count>=note.lines[1].count {
            return say("署名较长，请缩短后再导出。","Shorten the signature before export.")
        }
        if note.script == .columns{
            return say("竖排写不下了，请少分几列或改用横排。","Try fewer columns or use horizontal type.")
        }
        return say("文字超出纸面，缩短后可以导出。","Shorten the text to fit this card.")
    }
    func export(_ output:Output){
        guard let l=writing else{return}
        guard Manuscript(l).fits else{
            message=fitAdvice(l)
            return
        }
        let suffix=output == .png ? ".png":(output == .sheet ? "-A4.pdf":".pdf")
        let name=say("寄景-","Fieldpost-")+l.art.stampNumber+suffix
        offerFile(name,output == .png ? .png:.pdf,after:{
            if !self.recorded{self.saveWriting(l,immediately:true)}
            self.flush()
        }){
            try PaperMill.make(l,as:output)
        }
    }
}
