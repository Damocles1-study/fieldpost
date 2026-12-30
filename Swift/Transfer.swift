import Foundation
import AppKit
import UniformTypeIdentifiers

enum PocketLimit:LocalizedError {
    case oversized
    var errorDescription:String?{
        "信匣总量超过 32 MiB，上一份文件已保留。\nLetters exceed 32 MiB. The previous file is safe."
    }
}
extension Cabinet {
    static let capacity=32*1024*1024
    // A portable file contains only ids, positions, preferences and the user's own text.
    static func decode(_ data:Data)throws->Self {
        guard data.count<=capacity else{throw PocketLimit.oversized}
        var c=try JSONDecoder().decode(Self.self,from:data)
        try c.validate()
        for i in c.letters.indices where c.letters[i].paperDay==nil{
            c.letters[i].paperDay=Dateline.code(c.letters[i].posted)
        }
        return c
    }
    func packed(limit:Int = Self.capacity)throws->Data{
        try validate()
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.sortedKeys,.withoutEscapingSlashes]
        let data=try encoder.encode(self)
        guard data.count<=limit else{throw PocketLimit.oversized}
        return data
    }
    private func validate()throws{
        let c=self
        let museum=Museum.volume
        let keys=Set(museum.works.map(\.id))
        let failure=CocoaError(.fileReadCorruptFile)
        guard c.version==1,(0...1).contains(c.locale),museum.scenes.indices.contains(c.page),
              c.marks.isSubset(of:keys),Set(c.letters.map(\.id)).count==c.letters.count else{throw failure}
        func accepts(_ m:Motif)->Bool{
            (0...1).contains(m.x) && (0...1).contains(m.y) && (0.03...1.001).contains(m.side) &&
            m.label.count==2 && m.label.allSatisfy{$0.utf8.count<=300}
        }
        for (k,m) in c.clippings {
            if !keys.contains(k) || !accepts(m){throw failure}
        }
        for l in c.letters{
            guard keys.contains(l.painting),(0...1).contains(l.lang),accepts(l.piece),
                  [l.posted,l.modified].allSatisfy({(-62135596800...253402300799).contains($0.timeIntervalSince1970)})
            else{throw failure}
            if let date=l.paperDay,Dateline.day(date,zone:.gmt)==nil{throw failure}
            if let d=l.focus {
                guard (0...1).contains(d.x),(0...1).contains(d.y),(1...4).contains(d.zoom)else{throw failure}
            }
        }
    }
    func combined(with other:Self)->Self {
        var new=self
        new.marks.formUnion(other.marks)
        new.clippings.merge(other.clippings){original,_ in original}
        var byID=Dictionary(letters.map{($0.id,$0)},uniquingKeysWith:{older,_ in older})
        var extras=[Letter]()
        for var note in other.letters{
            if let old=byID[note.id] {
                if old.sameContents(as:note){continue}
                if new.letters.contains(where:{$0.sameContents(as:note)}){continue}
                note.id=UUID()
            }
            byID[note.id]=note
            extras.append(note)
        }
        new.letters=extras+new.letters
        return new
    }
}
extension Letter{
    func sameContents(as other:Letter)->Bool{
        let a=self
        var b=other
        guard (a.paperDay ?? Dateline.code(a.posted))==(b.paperDay ?? Dateline.code(b.posted)) else{return false}
        b.id=a.id;b.modified=a.modified
        b.posted=a.posted;b.paperDay=a.paperDay
        return a==b
    }
}

extension Desk {
    func loadFromFile(){
        guard storageEnabled,!exportBusy,let window=presentingWindow else{return}
        exportBusy=true
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.json];panel.allowsMultipleSelection=false
        panel.canChooseDirectories=false
        panel.beginSheetModal(for:window){[weak self] choice in
            guard let self else{return}
            defer{self.exportBusy=false}
            if choice == .OK,let url=panel.url {
                do{
                    self.importing=try Cabinet.decode(Data(contentsOf:url,options:[.mappedIfSafe]))
                }catch{
                    self.message=self.say("这份文件无法作为寄景信匣打开。","This file can’t be opened as a Fieldpost backup.")
                }
            }
        }
    }
    func saveToFile(){
        flush()
        do{
            let data=try cabinet.packed()
            offerFile("Fieldpost.json",.json){data}
        }catch{message=error.localizedDescription}
    }
}
