import Foundation
import SwiftUI
import AppKit
import CoreGraphics

@main @MainActor enum Pocket {
    static var checks=0
    static func check(_ work:@autoclosure ()throws->Bool,_ message:String="invariant",line:Int=#line){
        let value:Bool
        do{value=try work()}catch{fatalError("\(line) \(message) \(error)")}
        if !value{fatalError("\(line) \(message)")}
        checks+=1
    }
    static func main()throws{
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let fm=FileManager.default
        let scratch=fm.temporaryDirectory.appendingPathComponent("fp-check-"+UUID().uuidString)
        try fm.createDirectory(at:scratch,withIntermediateDirectories:true)
        defer{try? fm.removeItem(at:scratch)}
        let file=scratch.appendingPathComponent("pocket.json")
        let archive=Archive(file)
        let desk=Desk(archive:archive)
        let museum=desk.museum
        let a=museum.works[0],b=museum.works[1]
        check(desk.page==0 && desk.cabinet.letters.isEmpty)
        desk.pageBy(-1);check(desk.page==23)
        desk.pageBy(1);check(desk.page==0)
        desk.open(.index);desk.selectScene(9);check(desk.front.number==10 && desk.top==nil)
        desk.open(.compare(desk.page));desk.mode = .reveal
        desk.moveHorizontal(-1);check(desk.divider<0.5)
        desk.returnToPrevious();desk.toggleLanguage()
        desk.showGallerySearch();desk.search="莫奈";desk.group="光"
        let matches=desk.searchResults
        check(matches.count>=4 && matches.allSatisfy{$0.artist[1]=="Claude Monet"})
        desk.galleryAnchor=matches[0].number
        desk.open(.study(matches[0].id));desk.pageBy(1);check(desk.current?.id==matches[1].id)
        desk.returnToPrevious();check(desk.search=="莫奈" && desk.group=="光" && desk.galleryAnchor==matches[0].number)
        desk.search="";desk.group=nil
        for name in ["梵谷","凡高","VÁN goGh","van  goGH","梵高"]{
            desk.search=name;check(desk.searchResults.count==8,name)
        }
        desk.search="moNÉt";check(desk.searchResults.count==12)
        desk.search="";desk.savedOnly=true;check(desk.searchResults.isEmpty)
        desk.bookmark(a);check(desk.searchResults.count==1)
        desk.bookmark(b);desk.bookmark(a)
        desk.open(.study(b.id));desk.glass=Glass(factor:3.6,x:0.71,y:0.65)
        desk.chooseStamp(b);desk.nudge(-1,0);let m=desk.stamped!
        desk.acceptStamp(b)
        check(desk.clip(b)==m && desk.glass.factor==3.6)
        desk.invite(b)
        let original=desk.writing!
        check(desk.cabinet.letters.isEmpty)
        desk.change{$0.to="你好，Áda";$0.message="等风，也等你。🌾\nL’eau et le vent.";$0.from="朋友"}
        desk.chooseStamp(b);desk.nudge(2,3);desk.returnToPrevious()
        check(desk.writing?.piece==m)
        desk.chooseStamp(b);desk.stamped=b.details[2]
        desk.acceptStamp(b);check(desk.clip(b)==m)
        desk.change{$0.stock = .blue;$0.fitted=true;$0.format = .postcard}
        desk.keep()
        check(desk.writing==nil && desk.cabinet.letters.count==1 && desk.top == .study(b.id))
        check(fm.fileExists(atPath:file.path))
        let attrs=try fm.attributesOfItem(atPath:file.path)
        check(attrs[.posixPermissions] as? Int == 0o600)
        let d=Desk(archive:archive)
        let l=d.cabinet.letters.first!
        check(l.to=="你好，Áda" && l.id==original.id && l.stock == .blue && l.piece==b.details[2] && l.fitted)
        check(d.cabinet.marks==[b.id] && d.cabinet.clippings[b.id]==m && !d.saved(a))
        d.go(.mail);d.mailQuery="ada";check(d.inLetters.count==1)
        d.duplicate(l);d.flush()
        let r=d.cabinet.letters.first!
        check(r.id != l.id && r.sameContents(as:l))
        d.remove(l);check(d.cabinet.letters.count==1 && d.canUndoDeletion)
        d.undoDeletion();d.flush()
        check(try archive.read().letters.count==2 && !d.canUndoDeletion)
        d.resume(l);d.change{$0.from="改变";$0.lang=0};d.go(.wander)
        check(try archive.read().letters.first?.from=="改变")
        d.remove(r);d.flush();check(try archive.read().letters.count==1)
        d.invite(a);d.returnToPrevious()
        check(d.cabinet.letters.count==1)
        let packet=try JSONEncoder().encode(d.cabinet)
        let same=try Cabinet.decode(packet)
        check(same.combined(with:same).letters.count==1)
        let mixed=same.combined(with:desk.cabinet)
        check(mixed.letters.count==2 && mixed.letters[0].id != mixed.letters[1].id)
        check(mixed.combined(with:desk.cabinet).letters.count==2)
        // Importing a backup may already have restored a letter still held in Undo.
        d.importing=desk.cabinet
        d.mergeImport()
        d.undoDeletion()
        check(try archive.read().letters.count==3)
        let undoTarget=d.cabinet.letters.first!
        let backup=d.cabinet
        d.remove(undoTarget)
        d.importing=backup;d.mergeImport();d.undoDeletion()
        check(try archive.read().letters.count==3)
        d.remove(undoTarget)
        var other=backup;other.letters[0].message="另一封 / other"
        d.importing=other;d.mergeImport();d.undoDeletion()
        check(try archive.read().letters.count==4)
        var repeats=same
        repeats.letters.append(same.letters[0])
        check((try? archive.write(repeats))==nil)
        check((try? same.packed(limit:16))==nil)
        check(try archive.read().letters.count==4)
        var broken=same
        broken.letters[0].piece.label=[]
        let bad=try JSONEncoder().encode(broken)
        try bad.write(to:file)
        let blocked=Desk(archive:archive)
        check(!blocked.storageEnabled && blocked.message != nil)
        blocked.invite(a);blocked.saveWriting(blocked.writing!,immediately:true);blocked.flush()
        check(try Data(contentsOf:file)==bad)
        print("Pocket, search, gallery, crop, comparison and merge · \(checks) checks")
        check(museum.scenes.count==24 && museum.works.count==48)
        for w in museum.works{
            let f=Pictures.shared.get(w)
            check(f.width==w.width && f.height==w.height)
            check(Pictures.shared.get(w,preview:true).width>20)
            check(w.details.count==3 && w.alt.count==2 && w.alt.allSatisfy{!$0.isEmpty})
            for detail in w.details{
                let p=w.inAlbum(w.onDesk(detail))
                check(abs(p.x-detail.x)<0.001 && abs(p.y-detail.y)<0.001 && abs(p.side-detail.side)<0.001,w.id)
                let stamp=w.onDesk(detail)
                let size=w.stampZone.size.contained(in:CGSize(width:600,height:400))
                let rect=stamp.rect(in:size)
                let test=StampDrag(piece:stamp,press:CGPoint(x:rect.midX,y:rect.midY),image:size)
                for point in [CGPoint(x:-100,y:-55),CGPoint(x:2000,y:3000),CGPoint(x:50,y:120)] {
                    let q=w.inAlbum(test.piece(point)).rect(in:w.size)
                    check(q.width>0 && abs(q.width-q.height)<0.001 && w.stampZone.insetBy(dx:-0.01,dy:-0.01).contains(q),w.id)
                }
            }
            for format in Format.allCases{
                for lang in [0,1]{
                    let pair=museum.pair(w)
                    let seed=pair.folio[w.verso ? 1:0][lang]
                    for script in ScriptFace.allCases where lang==0 || script != .columns{
                        var l=Letter(painting:w.id,lang:lang,piece:w.details[0],message:seed)
                        l.format=format;l.script=script;l.to=lang==0 ? "远山，":"Dear June,";l.from=lang==0 ? "千林":"Julian"
                        let g=CardGeometry(format:format),m=Manuscript(l)
                        check(m.fits && m.runs.count>=3,"\(w.id) \(script) \(format) \(lang)")
                        let box=g.imageBox(l)
                        check(w.recto.insetBy(dx:-0.01,dy:-0.01).contains(box.window))
                        for run in m.runs {
                            check(g.writing.contains(CGPoint(x:run.x,y:run.y)))
                        }
                    }
                }
            }
        }
        for title in ["Zoë","Zoe\u{0308}","L’eau","l’été","Vétheuil","Ōhashi","Jūratė","Saint‑Rémy"]{
            let glyphs=Manuscript.atoms(title+"，午安。",size:36)
            check(glyphs.count==5 && glyphs[0].glyph==title && glyphs[0].sideways && glyphs[1].trailing,title)
        }
        let navigation=Desk(archive:Archive(nil))
        navigation.go(.gallery);navigation.savedOnly=true
        let last=museum.works.last!
        for w in [a,museum.works[11],last]{navigation.bookmark(w)}
        navigation.open(.study(a.id));navigation.bookmark(a);navigation.pageBy(1)
        check(navigation.current?.number==12)
        navigation.pageBy(1);check(navigation.current?.number==48)
        navigation.bookmark(last);navigation.pageBy(-1);check(navigation.current?.number==12)
        navigation.bookmark(museum.works[11]);navigation.pageBy(1)
        check(navigation.top==nil && navigation.tab == .gallery && navigation.searchResults.isEmpty)
        navigation.go(.wander)
        navigation.open(.study(b.id));navigation.open(.compare(0))
        check(navigation.current?.id==b.id && navigation.rightActive)
        navigation.coupled=false;navigation.adjustZoom(2)
        navigation.open(.study(a.id));navigation.returnToPrevious()
        check(navigation.current?.id==a.id && !navigation.rightActive && !navigation.coupled)
        navigation.rightActive=true;navigation.chooseStamp(b)
        navigation.returnToPrevious()
        check(navigation.current?.id==b.id && abs(navigation.facing.factor-2)<0.001)
        navigation.writeNew();check(navigation.writing?.painting==b.id)
        let cn=TimeZone(identifier:"Asia/Shanghai")!,us=TimeZone(identifier:"America/New_York")!
        let june=Date(timeIntervalSince1970:1781280000)
        var travelling=l
        travelling.posted=june
        travelling.paperDay=Dateline.code(june,zone:cn)
        check(travelling.paperDay==20260613 && Dateline.code(june,zone:us)==20260612)
        travelling.dated=true;travelling.lang=1
        check(travelling.dateLine=="13 June 2026")
        let ny=Dateline.day(travelling.paperDay!,zone:us)!
        check(Dateline.code(ny,zone:us)==20260613)
        check(Dateline.day(20250229)==nil && Dateline.day(20240229) != nil)
        var older=same
        older.letters[0].paperDay=nil
        let migrated=try Cabinet.decode(older.packed())
        check(migrated.letters[0].paperDay==Dateline.code(older.letters[0].posted))
        older.letters[0].paperDay=20261342
        check((try? older.packed())==nil)
        let scroll=museum.works[12]
        let stampArea=scroll.stampZone.size.contained(in:CGSize(width:405,height:280))
        let minimum=Motif(x:0.3,y:0.5,side:0.075,label:["自取","Custom"])
        let frame=minimum.rect(in:stampArea)
        let grab=StampDrag(piece:minimum,press:CGPoint(x:frame.midX,y:frame.midY),image:stampArea)
        let moved=grab.piece(CGPoint(x:frame.midX+20,y:frame.midY)).rect(in:stampArea)
        check(grab.fixed==nil && abs(moved.width-frame.width)<0.00001 && abs(moved.midX-frame.midX-20)<0.00001)
        navigation.change{$0.to=String(repeating:"W",count:120)}
        check(!navigation.canExport && navigation.fitAdvice(navigation.writing!).contains("称呼"))
        navigation.change{$0.to=""};check(navigation.canExport)
        navigation.go(.wander);navigation.open(.study(a.id));navigation.glass.factor=2
        navigation.open(.compare(0));navigation.open(.study(b.id));navigation.pageBy(-1);navigation.glass.factor=4
        navigation.chooseStamp(a);navigation.returnToPrevious();check(navigation.glass.factor==4)
        navigation.returnToPrevious();navigation.returnToPrevious()
        check(navigation.glass.factor==2 && navigation.current?.id==a.id)
        let otherFile=scratch.appendingPathComponent("second.json")
        let local=Archive(otherFile)
        let first=Desk(archive:local),stale=Desk(archive:local)
        first.invite(a);first.change{$0.to="朋友，"};first.persistDraft()
        check(first.savedHere && !first.writeFailed)
        stale.toggleLabels();stale.flush()
        check(stale.writeFailed && !stale.storageEnabled)
        check(try local.read().letters.first?.to=="朋友，")
        let path=scratch.appendingPathComponent("blocked")
        try Data([2]).write(to:path)
        let small=Archive(path.appendingPathComponent("a.json"))
        let retry=Desk(archive:small)
        retry.invite(b);retry.change{$0.message="Hello world"};retry.persistDraft()
        check(retry.writeFailed && !retry.savedHere && retry.message != nil)
        try fm.removeItem(at:path)
        retry.message=nil;retry.flush()
        check(!retry.writeFailed && retry.savedHere)
        check(try small.read().letters.first?.message=="Hello world")
        retry.go(.mail);retry.mailQuery="Hello ,";check(retry.inLetters.count==1)
        first.change{$0.message="　花开了。\n　　人也来了。";$0.to=""}
        let rows=Manuscript(first.writing!).runs
        check(rows.count==2 && rows[0].text.hasPrefix("　") && rows[1].text.hasPrefix("　　"))
        check(first.canMove)
        let here=first.writing!.position.x
        first.shiftImage(-1,0)
        check(first.writing!.position.x<here)
        first.focusInLetter=true
        check(!first.canMove)
        let glass=Glass()
        let s=CGSize(width:570,height:370)
        let point=CGPoint(x:200,y:230),view=glass.bounds(a.size,s)
        let zoom=glass.zoom(2.9,at:point,art:a.size,view:s).bounds(a.size,s)
        check(abs((point.x-view.minX)/view.width-(point.x-zoom.minX)/zoom.width)<0.00001)
        for w:CGFloat in [707.5,919,1315,1678]{
            let rows=Hang.wall(museum.works,width:w,gap:24,goal:260,minLabel:152)
            check(rows.flatMap{$0.pieces.map(\.id)}==museum.works.map(\.id))
            for row in rows{
                let total=row.widths.reduce(0,+)+CGFloat(row.pieces.count-1)*24
                check(total<=w+0.01)
            }
        }
        print("48 works · 144 details · 720 signed typesettings · \(checks) checks")
        for format in Format.allCases{
            try autoreleasepool{
                var note=l
                note.format=format
                for output in Output.allCases{
                    let bytes=try PaperMill.make(note,as:output)
                    if output == .png{
                        let image=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(bytes as CFData,nil)!,0,nil)!
                        check(image.width==Int(format.paper.width)*2)
                        check(image.height==Int(format.paper.height)*(format == .postcard ? 4:2))
                    }else{
                        let doc=CGPDFDocument(CGDataProvider(data:bytes as CFData)!)!
                        let size=doc.page(at:1)!.getBoxRect(.mediaBox)
                        check(doc.numberOfPages==(output == .pdf && format == .postcard ? 2:1))
                        let paper=output == .sheet ? CGSize(width:2100,height:2970):format.paper
                        check(abs(size.width-paper.width*72/254)<0.001)
                        check(abs(size.height-paper.height*72/254)<0.001)
                    }
                }
            }
        }
        var tooLong=l;tooLong.message=String(repeating:"月",count:4000)
        check(!Manuscript(tooLong).fits)
        check((try? PaperMill.make(tooLong,as:.pdf))==nil)
        print("PNG · A6 · A4 · \(checks) checks passed")
    }
}
