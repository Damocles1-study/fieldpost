import Foundation
import SwiftUI
import CoreText
import AppKit

// One layout unit is one tenth of a millimetre. The art window and handwriting use the same
// units in the editor, at 508 dpi, in a single-page PDF, and on the cut sheet.
struct PaperFocus:Codable,Sendable,Equatable {
    var x:CGFloat
    var y:CGFloat
    var zoom:CGFloat=1
    func window(_ source:CGRect,_ well:CGRect)->CGRect{
        let ratio=well.width/well.height
        let w=min(source.width,source.height*ratio)/clamp(zoom,1,4)
        let h=w/ratio
        return CGRect(x:clamp(source.minX+source.width*x-w/2,source.minX,source.maxX-w),
                      y:clamp(source.minY+source.height*y-h/2,source.minY,source.maxY-h),width:w,height:h)
    }
    func panned(_ source:CGRect,_ well:CGRect,dx:CGFloat,dy:CGFloat)->Self {
        let r=window(source,well)
        let w=source.width,h=source.height
        let step=Self(x:(r.midX-source.minX-dx*r.width/well.width)/w,
                      y:(r.midY-source.minY-dy*r.height/well.height)/h,zoom:zoom)
        let end=step.window(source,well)
        return Self(x:(end.midX-source.minX)/w,y:(end.midY-source.minY)/h,zoom:zoom)
    }
}
// A paper date follows the letter when a backup travels across time zones. posted remains
// an absolute Date for older readers. The optional written date stores Gregorian YYYYMMDD.
enum Dateline {
    static func code(_ d:Date,zone:TimeZone = .current)->Int{
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=zone
        let q=cal.dateComponents([.year,.month,.day],from:d)
        return (q.year ?? 0)*10000+(q.month ?? 0)*100+(q.day ?? 0)
    }
    static func day(_ code:Int,zone:TimeZone = .current)->Date?{
        guard (10101...99991231).contains(code) else{return nil}
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=zone
        let q=DateComponents(year:code/10000,month:code/100%100,day:code%100,hour:12)
        guard let value=cal.date(from:q),Self.code(value,zone:zone)==code else{return nil}
        return value
    }
}
extension Letter {
    var selectedDate:Date {
        get{paperDay.flatMap{Dateline.day($0)} ?? posted}
        set{posted=newValue}
    }
    var position:PaperFocus {focus ?? PaperFocus(x:art.centre[0],y:art.centre[1])}
    var isHan:Bool{
        lines.joined().unicodeScalars.contains{(0x3400...0x9fff).contains(Int($0.value)) || (0x20000...0x323AF).contains(Int($0.value))}
    }
    var dateLine:String {
        if !dated{return ""}
        let num=paperDay ?? Dateline.code(posted)
        let y=num/10000,m=num/100%100,d=num%100
        if lang==0{return "\(y) 年 \(m) 月 \(d) 日"}
        let months=["January","February","March","April","May","June","July","August","September","October","November","December"]
        guard (1...12).contains(m) else{return ""}
        return "\(d) \(months[m-1]) \(y)"
    }
    mutating func setScale(_ z:Double){
        if z<1{fitted=true;return}
        var next=position
        next.zoom=clamp(z,1,4)
        fitted=false
        focus=next
    }
}

struct CardGeometry:Sendable {
    let format:Format
    var paper:CGSize {format.paper}
    var well:CGRect{
        switch format{
        case .letter:return CGRect(x:52,y:52,width:662,height:855)
        case .portrait:return CGRect(x:0,y:0,width:1050,height:739)
        case .postcard:return CGRect(x:0,y:0,width:1480,height:1050)
        }
    }
    var writing:CGRect{
        switch format {
        case .letter:return CGRect(x:793,y:334,width:608,height:516)
        case .portrait:return CGRect(x:79,y:905,width:889,height:416)
        case .postcard:return CGRect(x:86,y:96,width:630,height:764)
        }
    }
    var stamp:(x:CGFloat,y:CGFloat,w:CGFloat,r:CGFloat) {
        switch format{
        case .letter:return (1299,177,184,5.35)
        case .portrait:return (856,745,189,6.75)
        case .postcard:return (1284,207,210,4.82)
        }
    }
    func imageBox(_ letter:Letter)->(window:CGRect,canvas:CGRect){
        let full=letter.art.recto
        if letter.fitted {
            let size=full.size.contained(in:well.size)
            return (full,CGRect(x:well.midX-size.width/2,y:well.midY-size.height/2,width:size.width,height:size.height))
        }
        return (letter.position.window(full,well),well)
    }
}

enum PrintingFont {
    static let roman="Baskerville"
    static let italic="Baskerville-Italic"
    static let song="STSongti-SC-Regular"
    static let brush="STKaitiSC-Regular"
    static let black="STSongti-SC-Black"
    static func style(_ letter:Letter,isLatin:Bool,personal:Bool)->String{
        if isLatin {
            return personal || letter.script == .brush ? italic:roman
        }
        return letter.script == .brush || letter.script == .columns ? brush:song
    }
    static func face(_ family:String,_ size:CGFloat)->NSFont{
        NSFont(name:family,size:size) ?? NSFont(name:family==brush ? "STKaiti":song,size:size) ?? NSFont.systemFont(ofSize:size)
    }
    static func styled(_ s:String,_ family:String,_ size:CGFloat,_ space:CGFloat=0)->NSAttributedString{
        NSAttributedString(string:s,attributes:[.font:face(family,size),.kern:space,
                       NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String):true])
    }
    static func line(_ s:String,_ family:String,_ size:CGFloat,_ space:CGFloat=0)->CTLine {
        CTLineCreateWithAttributedString(styled(s,family,size,space))
    }
    static func width(_ s:String,_ family:String,_ size:CGFloat,_ space:CGFloat=0)->CGFloat {
        CGFloat(CTLineGetTypographicBounds(line(s,family,size,space),nil,nil,nil))
    }
    static func split(_ s:String,_ font:String,_ size:CGFloat,_ space:CGFloat,width:CGFloat,maxRows:Int)->[String]?{
        if s.isEmpty{return []}
        var parts:[String]=[]
        for paragraph in s.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n").components(separatedBy:"\n"){
            if parts.count>=maxRows{return nil}
            if paragraph.isEmpty{parts.append("");continue}
            let native=paragraph as NSString
            let set=CTTypesetterCreateWithAttributedString(styled(paragraph,font,size,space))
            var cursor=0
            while cursor<native.length{
                if parts.count>=maxRows{return nil}
                let planned=CTTypesetterSuggestLineBreak(set,cursor,Double(width-1.2))
                if planned<=0 {return nil}
                var length=planned
                let next=cursor+length
                if next<native.length {
                    let atom=native.rangeOfComposedCharacterSequence(at:next)
                    if atom.location<next{length=atom.location-cursor}
                }
                guard length>0 else{return nil}
                let raw=native.substring(with:NSRange(location:cursor,length:length))
                let fragment=cursor==0 ? String(raw.reversed().drop(while:{$0.isWhitespace}).reversed()):raw.trimmingCharacters(in:.whitespaces)
                guard self.width(fragment,font,size,space)<width+0.25 else{return nil}
                parts.append(fragment);cursor+=length
            }
        }
        return parts
    }
}
struct LetterRun {
    var text:String
    var family:String
    var size:CGFloat
    var track:CGFloat
    var x:CGFloat,y:CGFloat
    var alignment:CGFloat=0    // 0 left, 0.5 centre, 1 right
    var rotation:CGFloat=0
    var ink:Int=1
}

struct Manuscript {
    var runs:[LetterRun]
    var fits:Bool
    var size:CGFloat
    init(_ letter:Letter) {
        let box=CardGeometry(format:letter.format).writing
        let vertical=letter.script == .columns
        let latin = !letter.isHan && letter.lang==1
        let texts=letter.lines.map{$0.replacingOccurrences(of:"\t",with:"    ")
            .replacingOccurrences(of:"\r\n",with:"\n").components(separatedBy:.newlines).joined(separator:"\n")}
        self.runs=[];self.fits=false;self.size=0
        if texts.allSatisfy(\.isEmpty) {fits=true;return}
        if texts.reduce(0,{$0+$1.utf16.count})>3000 {return}
        let top:Int=vertical ? 51:(latin ? 55:(letter.script == .brush ? 49:45))
        let low=latin ? 34:31
        let invite=letter.art
        let scene=Museum.volume.pair(invite)
        let row=invite.verso ? 1:0
        let preset=letter.message==scene.folio[row][letter.lang]
        var candidates=[texts]
        // A second hand-set reading is allowed only for verbatim samples.
        // Never change the stored text, selection or a writer's own line endings.
        if preset, vertical == (letter.lang==0),
           let short=scene.narrowFolio?[row][letter.lang],short != texts[1] {
            candidates.append([texts[0],short,texts[2]])
        }
        if vertical {
            for copy in candidates {
                for pt in stride(from:top,through:max(low,36),by:-1){
                    let p=CGFloat(pt)
                    if copy.allSatisfy({paragraph in
                        paragraph.components(separatedBy:.newlines).allSatisfy{
                            Self.atoms($0,size:p).reduce(0,{$0+$1.length})<=box.height
                        }
                    }),let result=Self.columns(letter,copy,p,box){
                        runs=result;fits=true;size=p;return
                    }
                }
            }
        }
        if preset && !vertical {
            for copy in candidates {
                let n=copy[1].components(separatedBy:"\n").count
                for pt in stride(from:top,through:low,by:-1){
                    let p=CGFloat(pt)
                    if let found=Self.horizontal(letter,copy,p,box,latin:latin,linesLimit:n){
                        if !fits || p>size+2 {runs=found;fits=true;size=p}
                        break
                    }
                }
                if fits && size>=39 {return}
            }
            if fits {return}
        }
        for pt in stride(from:top,through:low,by:-1){
            let p=CGFloat(pt)
            let result=vertical ? Self.columns(letter,texts,p,box):Self.horizontal(letter,texts,p,box,latin:latin,linesLimit:21)
            if let result {runs=result;fits=true;size=p;return}
        }
    }
    static func horizontal(_ letter:Letter,_ texts:[String],_ p:CGFloat,_ b:CGRect,latin:Bool,linesLimit:Int)->[LetterRun]?{
        var rows=[LetterRun]()
        var y:CGFloat=0
        for (i,text) in texts.enumerated() where !text.isEmpty{
            let personal=i != 1
            let isEnglish = !text.unicodeScalars.contains{(0x3400...0x9fff).contains(Int($0.value))}
            let family=PrintingFont.style(letter,isLatin:isEnglish,personal:personal)
            let size=p*(personal ? (isEnglish ? 0.98:0.89):1)*(isEnglish && !latin ? 1.095:1)
            let track=isEnglish ? -0.004*size:size*0.044
            let pitch=size*(isEnglish ? 1.38:1.67)
            guard let lines=PrintingFont.split(text,family,size,track,width:b.width-7,maxRows:i==1 ? linesLimit:5)else{return nil}
            if y>0 {y+=p*(i==2 ? 0.81:0.55)}
            for line in lines {
                rows.append(LetterRun(text:line,family:family,size:size,track:track,
                         x:i==2 ? b.maxX-4:b.minX+3,y:y+pitch/2,alignment:i==2 ? 1:0,ink:i==0 ? 2:1))
                y+=pitch
                if y>b.height{return nil}
            }
        }
        let origin=b.minY+(b.height-y)*0.477
        return rows.map{var q=$0;q.y+=origin;return q}
    }
}
extension Manuscript {
    struct Atom {
        var glyph:String
        var length:CGFloat
        var sideways:Bool=false
        var opening:Bool=false
        var trailing:Bool=false
        var offset:CGFloat=0
    }
    static func atoms(_ line:String,size:CGFloat)->[Atom] {
        let map:[Character:String]=["，":"︐","、":"︑","。":"︒","！":"︕","？":"︖","：":"︓","；":"︔","…":"︙",
                                    "「":"﹁","」":"﹂","『":"﹃","』":"﹄","“":"﹁","”":"﹂","（":"︵","）":"︶",
                                    "《":"︽","》":"︾","〈":"︿","〉":"﹀","—":"︱"]
        var answer=[Atom](),word=""
        func send(){
            if word.isEmpty{return}
            answer.append(Atom(glyph:word,length:PrintingFont.width(word,PrintingFont.roman,size)+0.16*size,sideways:true))
            word=""
        }
        // Keep accented letters, decomposed accents and internal apostrophes together.
        // Test the base scalar of a grapheme, never split the author's composed character.
        func roman(_ c:Character)->Bool{
            guard let u=c.unicodeScalars.first,!c.isWhitespace else{return false}
            let v=u.value
            if v<128 {return c.isASCII || c.isLetter}
            return c.isLetter && ((0xc0...0x24f).contains(v) || (0x1e00...0x1eff).contains(v)
                    || (0xa720...0xa7ff).contains(v) || (0xab30...0xab6f).contains(v))
        }
        let chars=Array(line)
        for (index,c) in chars.enumerated(){
            let joint="‘’‐‑–".contains(c) && !word.isEmpty && index+1<chars.count && roman(chars[index+1])
            if roman(c) || joint {
                word.append(c)
            }else{
                send()
                let last="，、。！？：；）」』”》〉".contains(c)
                let open="（「『“《〈".contains(c)
                let token=map[c] ?? String(c)
                answer.append(Atom(glyph:token,length:(c.isWhitespace ? 0.52:(last ? 0.87:1.11))*size,opening:open,trailing:last))
            }
        }
        send()
        return answer
    }
    static func columns(_ letter:Letter,_ texts:[String],_ p:CGFloat,_ b:CGRect)->[LetterRun]?{
        var rows=[LetterRun](),breadth:CGFloat=0
        for (i,text) in texts.enumerated() where !text.isEmpty {
            let personal=i != 1
            let s=personal ? p*0.89:p
            let step=s*1.66
            if breadth>0 {breadth+=p*0.34}
            for section in text.replacingOccurrences(of:"\r\n",with:"\n").components(separatedBy:.newlines){
                guard let columns=arrange(atoms(section,size:s),height:b.height,size:s)else{return nil}
                for line in columns{
                    let x = -(breadth+step/2)
                    let length=line.reduce(0,{$0+$1.length})
                    var y=i==2 ? b.maxY-length:b.minY
                    for token in line {
                        let name=token.sideways ? PrintingFont.roman:PrintingFont.brush
                        rows.append(LetterRun(text:token.glyph,family:name,size:s,track:0,x:x+token.offset,
                            y:y+token.length/2,alignment:0.5,rotation:token.sideways ? 90:0,ink:i==0 ? 2:1))
                        y+=token.length
                    }
                    breadth+=step
                    if breadth>b.width{return nil}
                }
            }
        }
        let leading=min(1.31,(b.width-p)/max(1,breadth))
        return rows.map{var row=$0;row.x=b.midX+(row.x+breadth/2)*max(1,leading);return row}
    }
    // Balance each paragraph from its last column back, keeping marks with their neighbours.
    static func arrange(_ atoms:[Atom],height:CGFloat,size:CGFloat)->[[Atom]]? {
        let count=atoms.count
        if count==0{return [[]]}
        if count>415{return nil}
        var score=Array(repeating:CGFloat.infinity,count:count+1)
        var cut=Array(repeating:0,count:count+1)
        score[count]=0
        for i in stride(from:count-1,through:0,by:-1){
            var length:CGFloat=0
            for j in i..<count {
                length+=atoms[j].length
                if length>height{break}
                let tail=j+1
                if tail<count && (atoms[tail].trailing || atoms[j].opening) {continue}
                let orphan=(i>0 || tail<count) && length<size*2.45
                let rag=pow((height-length)/height,2)*10
                let natural=(atoms[j].trailing && tail<count) ? -0.61:0.0
                let cost=score[tail]+3.5+rag+(orphan ? 8:0)+natural
                if score[i]>cost{score[i]=cost;cut[i]=tail}
            }
        }
        guard score[0].isFinite else{return nil}
        var i=0,lines=[[Atom]]()
        while i<count {
            guard cut[i]>i else{return nil}
            lines.append(Array(atoms[i..<cut[i]]))
            i=cut[i]
        }
        return lines
    }
}
