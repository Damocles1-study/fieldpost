import Foundation
import AppKit

/// Extract the words back from each signed typesetting. Verify that neither the
/// author's line nor its alternate cuts are silently rewrapped in this edition.
@main @MainActor enum Reading {
    static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let book=Museum.volume
        var count=0,alternate=0,other=0
        var transcript=""
        for painting in book.works {
            let index=painting.verso ? 1:0
            let scene=book.pair(painting)
            let item=scene.folio[index]
            for lang in [0,1] {
                let original=item[lang],short=scene.narrowFolio![index][lang]
                let plain:(String)->String={$0.replacingOccurrences(of:"\n",with:lang==1 ? " ":"")}
                precondition(plain(original)==plain(short))
                for form in Format.allCases {
                    for type in ScriptFace.allCases where type != .columns || lang==0 {
                        let letter=Letter(painting:painting.id,lang:lang,piece:painting.details[0],
                                to:lang==0 ? "阿禾，":"Dear June,",message:original,from:lang==0 ? "远舟":"Julian",
                                format:form,script:type)
                        let m=Manuscript(letter)
                        precondition(m.fits && !m.runs.isEmpty && letter.message==original)
                        var rows=[String]()
                        if type == .columns {
                            var before:CGFloat?
                            let marks=["︐":"，","︑":"、","︒":"。","︕":"！","︖":"？","︓":"：","︔":"；"]
                            for r in m.runs {
                                if r.x != before {rows.append("");before=r.x}
                                rows[rows.count-1]+=marks[r.text] ?? r.text
                            }
                        } else {
                            rows=m.runs.map(\.text)
                        }
                        precondition(rows.first==letter.to && rows.last==letter.from)
                        let text=rows.dropFirst().dropLast().joined(separator:"\n")
                        precondition(plain(text)==plain(original),text)
                        let pick=text==original ? "long":text==short ? "short":"auto"
                        if pick=="short"{alternate+=1}
                        if pick=="auto" {other+=1}
                        count+=1
                        let body=text.replacingOccurrences(of:"\n",with:"|")
                        transcript+="\(painting.number)\t\(lang)\t\(form.rawValue)\t\(type.rawValue)\t\(Int(m.size))\t\(pick)\t\(body)\n"
                    }
                }
            }
        }
        try! transcript.write(toFile:"Build/reading-mac.tsv",atomically:true,encoding:.utf8)
        print("Mac · \(count) settings · \(alternate) alternate · \(other) automatic · exact text")
        precondition(count==720 && other==0)
    }
}
