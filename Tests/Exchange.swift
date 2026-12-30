import Foundation
import AppKit

// Pass a synthetic file made by Tests/walk.py. This program has no path to
// the user's actual Letters. Compare paper and photograph coordinates too.
@main @MainActor enum Exchange {
    private static func rect(_ r:CGRect)->[Double]{[r.minX,r.minY,r.width,r.height]}
    static func main() throws {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let args=CommandLine.arguments
        guard args.count==3 else{
            print("exchange WALK-SAMPLE.json NEW-DIRECTORY")
            return
        }
        let source=URL(fileURLWithPath:args[1]),dest=URL(fileURLWithPath:args[2])
        let files=FileManager.default
        var imported=try Cabinet.decode(Data(contentsOf:source))
        precondition(imported.letters.count==2)
        precondition(imported.letters.allSatisfy{q in q.to=="Café · Eve" && q.paperDay==20240229 && q.message.hasPrefix("云向左。") && q.from=="林"})
        precondition(imported.letters.allSatisfy{q in q.piece.label[0]=="厚云" && q.position.zoom>1 && q.format == .postcard})
        precondition(imported.clippings["436535"]?.label[0]=="自取")
        try files.createDirectory(at:dest,withIntermediateDirectories:true)
        try imported.packed().write(to:dest.appendingPathComponent("fromWeb.json"),options:.withoutOverwriting)
        var drawings=[[String:Any]]()
        let book=Museum.volume
        let today=20240229
        for a in book.works{
            let i=a.number-1
            let note=book.pair(a).folio[i%2][i%2]
            let demo=Letter(painting:a.id,lang:i%2,piece:a.details[(i+1)%3],to:i%2==0 ? "阿禾":"Louise",
                message:note,from:i%2==0 ? "林":"Éva",posted:Dateline.day(today,zone:TimeZone(secondsFromGMT:50400)!)!,
                paperDay:today,dated:i%5 != 0,format:Format.allCases[i%3],stock:Stock.allCases[i%5],
                script:i%2==0 ? ScriptFace.allCases[i%3]:(i%4==1 ? .book:.brush),fitted:i%4==0,
                focus:PaperFocus(x:Double(i%11)/10,y:Double(i%5)/4,zoom:Double(10+(i%31))/10))
            precondition(Manuscript(demo).fits)
            imported.letters.append(demo)
            if i%3==0{imported.marks.insert(a.id)}
            if i>0{imported.clippings[a.id]=a.details[i%3]}
        }
        for letter in imported.letters{
            let x=CardGeometry(format:letter.format).imageBox(letter)
            drawings.append(["position":rect(x.canvas),"source":rect(x.window),"stamp":rect(letter.piece.rect(in:letter.art.size)),
                             "date":letter.dateLine,"stable":letter.id.uuidString])
        }
        let back=try imported.packed()
        let replay=try Cabinet.decode(back)
        precondition(replay.combined(with:imported).letters.count==50)
        try back.write(to:dest.appendingPathComponent("fromSwift.json"),options:.withoutOverwriting)
        try JSONSerialization.data(withJSONObject:drawings,options:[.sortedKeys])
           .write(to:dest.appendingPathComponent("geometry.json"),options:.withoutOverwriting)
        print("Accepted 2 browser originals and returned them with 48 native specimens.")
    }
}
