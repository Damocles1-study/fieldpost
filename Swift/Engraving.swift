import CoreGraphics
import CoreText
import SwiftUI
import AppKit

extension CGColor {
    static func printing(_ hex:String,_ alpha:CGFloat=1)->CGColor {
        let n=UInt32(hex,radix:16) ?? 0
        return CGColor(srgbRed:CGFloat(n>>16&255)/255,green:CGFloat(n>>8&255)/255,blue:CGFloat(n&255)/255,alpha:alpha)
    }
}

// A proof and a file are impressions of the same plate. Type, perforations, silhouettes
// and cancellation lines remain paths or actual type when the destination is PDF.
@MainActor struct Impression {
    let letter:Letter
    let art:Painting
    let forms:CardGeometry
    let body:Manuscript
    let inks:[CGColor]
    let front:CGImage
    let detail:CGImage
    let en:Bool
    let tiny:Bool
    let caption:String
    let artist:String
    var size:CGSize{forms.paper}
    var pages:Int{letter.format == .postcard ? 2:1}
    init(_ letter:Letter,reduced:Bool=false) {
        self.letter=letter
        let work=letter.art
        self.art=work
        self.forms=CardGeometry(format:letter.format)
        self.body=Manuscript(letter)
        self.inks=letter.stock.colors.map{.printing($0)}
        self.front=Pictures.shared.get(work,preview:reduced)
        self.detail=Pictures.shared.stamp(work,letter.piece,preview:reduced)
        self.tiny=reduced
        self.en=letter.lang==1
        self.caption=work.name[letter.lang]
        self.artist=work.byline(letter.lang)
    }
    func draw(in c:CGContext,back:Bool,pdf:Bool=false){
        c.saveGState()
        defer{c.restoreGState()}
        let sheet=CGRect(origin:.zero,size:size)
        c.setAllowsAntialiasing(true)
        c.setShouldAntialias(true)
        c.interpolationQuality = .high
        c.clip(to:sheet)
        c.setFillColor(inks[0]);c.fill(sheet)
        if letter.format != .postcard || !back{
            let position=forms.imageBox(letter)
            let window=position.window
            let sx=CGFloat(front.width)/CGFloat(art.width),sy=CGFloat(front.height)/CGFloat(art.height)
            let clip=CGRect(x:window.minX*sx,y:window.minY*sy,width:window.width*sx,height:window.height*sy)
            let sliced=front.cropping(to:clip.integral) ?? front
            Self.image(pdf ? Self.jpeg(sliced):sliced,c,position.canvas)
        }
        if letter.format == .postcard && !back{return}
        let title=en ? PrintingFont.roman:PrintingFont.song
        let nameFont=en ? PrintingFont.italic:PrintingFont.song
        let dateFont=en ? PrintingFont.italic:PrintingFont.song
        switch letter.format{
        case .letter:
            text(c,caption,title,en ? 30:26,53,948,654,kerning:en ? 0.05:1.38)
            text(c,artist,nameFont,en ? 25:21,53,990,652,kerning:en ? 0.31:0.8,ink:3)
            bird(c,793,942,56)
            text(c,letter.dateLine,dateFont,en ? 30:24,1397,961,511,alignment:1,kerning:en ? 0.23:0.7,ink:3)
        case .portrait:
            text(c,caption,title,en ? 30:27,77,791,450,kerning:en ? 0.05:1.4)
            text(c,artist,nameFont,en ? 25:22,77,835,450,kerning:0.57,ink:3)
            bird(c,78,1376,58)
            text(c,letter.dateLine,dateFont,en ? 30:24,966,1398,570,alignment:1,kerning:0.47,ink:3)
        case .postcard:
            c.saveGState()
            c.setAlpha(0.4)
            c.setStrokeColor(inks[3]);c.setLineWidth(1.3)
            c.move(to:CGPoint(x:792,y:81));c.addLine(to:CGPoint(x:792,y:966));c.strokePath()
            c.restoreGState()
            bird(c,85,920,60)
            text(c,letter.dateLine,dateFont,en ? 30:24,710,945,526,alignment:1,kerning:0.5,ink:3)
            text(c,caption,title,en ? 38:33,878,702,511,kerning:0.2)
            text(c,artist,nameFont,en ? 32:25,878,765,511,kerning:0.27,ink:3)
            text(c,art.museum[letter.lang],title,en ? 23.5:22,878,894,513,kerning:0.41,ink:3)
            text(c,art.numberInCollection,PrintingFont.roman,23.5,878,937,490,kerning:1.13,ink:3)
        }
        if body.fits {
            for run in body.runs where !run.text.isEmpty { Self.set(c,run,ink:inks[run.ink]) }
        }
        let mark=forms.stamp
        stamp(c,x:mark.x,y:mark.y,width:mark.w,angle:mark.r,pdf:pdf)
    }
    func bird(_ c:CGContext,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat){
        let rect=CGRect(x:x,y:y,width:w,height:w*40/54)
        c.setFillColor(inks[2])
        c.addPath(Swallow().path(in:rect).cgPath)
        c.fillPath()
    }
    static func jpeg(_ image:CGImage)->CGImage {
        let data=NSMutableData()
        guard let writer=CGImageDestinationCreateWithData(data,"public.jpeg" as CFString,1,nil) else{return image}
        let options=[kCGImageDestinationLossyCompressionQuality:0.945] as CFDictionary
        CGImageDestinationAddImage(writer,image,options)
        guard CGImageDestinationFinalize(writer),let bytes=CGDataProvider(data:data),
              let result=CGImage(jpegDataProviderSource:bytes,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        else{return image}
        return result
    }
    static func image(_ im:CGImage,_ c:CGContext,_ r:CGRect) {
        c.saveGState()
        c.translateBy(x:r.minX,y:r.maxY)
        c.scaleBy(x:1,y:-1)
        c.draw(im,in:CGRect(origin:.zero,size:r.size))
        c.restoreGState()
    }
    func text(_ c:CGContext,_ text:String,_ font:String,_ size:CGFloat,_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,
              alignment:CGFloat=0,kerning:CGFloat=0,ink:Int=1) {
        if text.isEmpty{return}
        let scale=min(1,width/max(1,PrintingFont.width(text,font,size,kerning)))
        let r=LetterRun(text:text,family:font,size:size*scale,track:kerning*scale,x:x,y:y,alignment:alignment)
        Self.set(c,r,ink:inks[ink])
    }
    static func set(_ c:CGContext,_ r:LetterRun,ink:CGColor){
        if r.text.isEmpty{return}
        let line=PrintingFont.line(r.text,r.family,r.size,r.track)
        var up:CGFloat=0,down:CGFloat=0
        let w=CGFloat(CTLineGetTypographicBounds(line,&up,&down,nil))
        c.saveGState()
        c.translateBy(x:r.x,y:r.y)
        if r.rotation != 0{c.rotate(by:r.rotation*CGFloat.pi/180)}
        c.scaleBy(x:1,y:-1)
        c.textMatrix = .identity
        c.setFillColor(ink)
        c.setTextDrawingMode(.fill)
        c.textPosition=CGPoint(x:-r.alignment*w,y:(down-up)*0.5)
        CTLineDraw(line,c)
        c.restoreGState()
    }
    func stamp(_ c:CGContext,x:CGFloat,y:CGFloat,width w:CGFloat,angle:CGFloat,pdf:Bool){
        c.saveGState()
        c.translateBy(x:x,y:y);c.rotate(by:angle*CGFloat.pi/180)
        c.scaleBy(x:w/200,y:w/200)
        let p=CGRect(x:-100,y:-117.5,width:200,height:235)
        let cut=TicketPaper().path(in:p).cgPath
        c.saveGState()
        c.translateBy(x:2.7,y:3.5)
        c.setFillColor(CGColor.printing("2E2113",0.14))
        c.addPath(cut);c.fillPath()
        c.restoreGState()
        c.addPath(cut);c.setFillColor(CGColor.printing("FFFDF4"));c.fillPath()
        Self.image(pdf ? Self.jpeg(detail):detail,c,CGRect(x:-80.6,y:-98.3,width:161.2,height:161.2))
        let black=CGColor.printing("232B25")
        Self.set(c,LetterRun(text:"FIELDPOST",family:PrintingFont.roman,size:16,track:1.4,x:-80.6,y:84),ink:black)
        Self.set(c,LetterRun(text:"No.",family:PrintingFont.italic,size:11.6,track:0,x:55,y:85,alignment:1),ink:black)
        Self.set(c,LetterRun(text:art.stampNumber,family:PrintingFont.roman,size:23,track:0,x:80,y:83,alignment:1),ink:black)
        c.restoreGState()

        c.saveGState()
        defer{c.restoreGState()}
        let tint=letter.stock == .night ? inks[1]:CGColor.printing("242B26")
        let shift=letter.stock == .night ? 0.756:0.634
        c.translateBy(x:x-shift*w,y:y+0.105*w)
        c.scaleBy(x:w/200,y:w/200)
        c.rotate(by:-CGFloat.pi*0.069)
        c.setAlpha(0.78)
        c.setLineWidth(1.74);c.setStrokeColor(tint)
        c.strokeEllipse(in:CGRect(x:-69,y:-69,width:138,height:138))
        c.setLineWidth(0.94);c.strokeEllipse(in:CGRect(x:-63,y:-63,width:126,height:126))
        // Shorten the cancellation over a portrait so its waves clear a long caption.
        let waves=letter.format == .portrait ? 2:3
        let start:CGFloat = -68.9-CGFloat(waves)*48.7
        for i in 0..<4 {
            let y0 = -16+CGFloat(i)*10.7
            c.move(to:CGPoint(x:start,y:y0))
            for j in 0..<waves {
                let x0 = start+CGFloat(j)*48.7
                c.addCurve(to:CGPoint(x:x0+48.7,y:y0),control1:CGPoint(x:x0+17,y:y0-14),control2:CGPoint(x:x0+31,y:y0+14))
            }
        }
        c.setLineWidth(1.57);c.strokePath()
        for n:CGFloat in [-1,1] {
            c.move(to:CGPoint(x:-58,y:25*n));c.addLine(to:CGPoint(x:58,y:25*n))
        }
        c.setLineWidth(1.16);c.strokePath()
        Self.set(c,LetterRun(text:"寄 景",family:PrintingFont.black,size:17,track:2.7,x:0,y:-41,alignment:0.5),ink:tint)
        Self.set(c,LetterRun(text:art.year,family:PrintingFont.roman,size:art.year.count<=5 ? 31:(art.year.count<8 ? 25:20.5),track:0.56,x:0,y:0,alignment:0.5),ink:tint)
        Self.set(c,LetterRun(text:"FIELDPOST",family:PrintingFont.roman,size:11.9,track:1.17,x:0,y:41,alignment:0.5),ink:tint)
    }
}

struct CardPrint:View {
    var impression:Impression
    var back:Bool
    var body:some View{
        let size=impression.size
        Canvas(opaque:true,rendersAsynchronously:false){context,s in
            context.withCGContext{c in
                c.scaleBy(x:s.width/size.width,y:s.height/size.height)
                impression.draw(in:c,back:back)
            }
        }.aspectRatio(size.width/size.height,contentMode:.fit)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(impression.caption+", "+impression.artist)
        .accessibilityValue((back || impression.pages==1) ? (impression.body.fits ? impression.letter.lines.joined(separator:" "):(impression.en ? "Text does not fit":"文字超出纸面")):"")
    }
}
