import SwiftUI
import AppKit
import Foundation

enum Skin: String, Codable, CaseIterable, Identifiable {
    case automatic, light, dark
    var id:String {rawValue}
    var scheme:ColorScheme? {
        switch self {case .automatic: return nil;case .light:return .light;case .dark:return .dark}
    }
    var labels:Pair {
        switch self {case .automatic: return ["跟随系统","System"]; case .light:return ["日间","Light"];case .dark:return ["夜间","Dark"]}
    }
}
enum Format: String, Codable, CaseIterable, Identifiable {
    case letter, portrait, postcard
    var id:String {rawValue}
    var labels:Pair {
        switch self {case .letter:return ["横笺","Letter"];case .portrait:return ["竖笺","Portrait"];case .postcard:return ["双面","Two sides"]}
    }
    var paper: CGSize {
        switch self {case .letter:return CGSize(width:1480,height:1050)
        case .portrait:return CGSize(width:1050,height:1480)
        case .postcard:return CGSize(width:1480,height:1050)}
    }
}
enum Stock:String, CaseIterable, Codable, Identifiable {
    case rice, sage, pink, blue, night
    var id:String {rawValue}
    var colors:[String] {
        switch self {
        case .rice:return ["FAF6E9","232820","A5361F","585447"]
        case .sage:return ["E3E9D9","223D31","9B431A","465645"]
        case .pink:return ["F6E4DC","4C2823","992B24","694C45"]
        case .blue:return ["DBE7E9","192F44","244A7A","3D5263"]
        case .night:return ["172F35","F7EAD0","F3BB7E","BFCFCC"]
        }
    }
    var labels:Pair {
        switch self {case .rice:return ["米白","Ivory"];case .sage:return ["豆青","Celadon"];case .pink:return ["浅绯","Blush"];case .blue:return ["天青","Mist"];case .night:return ["松烟","Pine ink"]}
    }
}
enum ScriptFace:String,Codable,CaseIterable,Identifiable {
    case book,brush,columns
    var id:String{rawValue}
    var labels:Pair {
        switch self{
        case .book:return ["宋体","Roman"]
        case .brush:return ["楷体","Italic"]
        case .columns:return ["竖排","Vertical"]
        }
    }
}
struct Letter: Identifiable,Codable,Equatable,Sendable {
    var id=UUID()
    var painting:String
    var lang:Int
    var piece:Motif
    var to=""
    var message:String
    var from=""
    var posted=Date(){didSet{paperDay=Dateline.code(posted)}}
    var paperDay:Int?=Dateline.code(Date())
    var dated=true
    var format=Format.letter
    var stock=Stock.rice
    var script=ScriptFace.book
    var fitted=false
    var focus:PaperFocus?
    var modified=Date()
    var art:Painting {Museum.volume.work(painting)}
    var lines:[String] {[to.trimmed,message.trimmed.isEmpty ? "":message.trimmingCharacters(in:.newlines),from.trimmed]}
    var empty:Bool {lines.allSatisfy{$0.isEmpty}}
    var subject:String {
        if !to.trimmed.isEmpty{return String(to.trimmed.prefix(180))}
        if let text=message.trimmed.prefix(180).split(whereSeparator:{$0.isNewline}).first{return String(text)}
        return art.name[lang]
    }
}
struct Cabinet: Codable,Sendable {
    var version=1
    var locale=0
    var page=0
    var skin=Skin.automatic
    var marks=Set<String>()
    var clippings:[String:Motif]=[:]
    var letters:[Letter]=[]
    var largerLabels=false
}
struct Archive {
    let url:URL?
    init(_ url:URL?){self.url=url}
    static var local:Archive {
        let dir=URL.applicationSupportDirectory.appendingPathComponent("FieldpostPreview",isDirectory:true)
        return Archive(dir.appendingPathComponent("pocket.json"))
    }
    struct Changed:LocalizedError {
        var errorDescription:String?{"另一处改过信匣。请另存备份，重开后合并。\nThe file changed elsewhere. Back up this session separately and merge after reopening."}
    }
    static func existing(_ path:URL)throws->Data? {
        let fm=FileManager.default
        guard fm.fileExists(atPath:path.path) else{return nil}
        if let n=try path.resourceValues(forKeys:[.fileSizeKey]).fileSize,n>Cabinet.capacity {throw PocketLimit.oversized}
        return try Data(contentsOf:path)
    }
    func contents() throws ->(Cabinet,Data?){
        guard let url,let data=try Self.existing(url) else{return (Cabinet(),nil)}
        return (try Cabinet.decode(data),data)
    }
    func read() throws ->Cabinet {try contents().0}
    func write(_ v:Cabinet,after previous:Data?=nil) throws->Data? {
        let bytes=try v.packed()
        guard let url else{return nil}
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        var coordination:NSError?
        var failure:Error?
        let writer=NSFileCoordinator(filePresenter:nil)
        // Coordinate the comparison and replacement, so a stale second window cannot
        // overwrite a more recent letter, even if only its display settings were changed.
        writer.coordinate(writingItemAt:url,options:.forReplacing,error:&coordination){path in
            do {
                guard try Self.existing(path)==previous else{throw Changed()}
                try bytes.write(to:path,options:[.atomic])
                try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:path.path)
            }catch{failure=error}
        }
        if let coordination{throw coordination}
        if let failure{throw failure}
        return bytes
    }
}
enum Tab:Int,CaseIterable,Identifiable {
    case wander,gallery,mail
    var id:Int{rawValue}
    var label:Pair {
        switch self {case .wander:return ["漫游","Wander"];case .gallery:return ["画集","Collection"];case .mail:return ["信匣","Letters"]}
    }
}
enum Screen:Hashable{
    case study(String),compare(Int),compose,stamp(String),index
}
struct Remark:Identifiable {
    let id=UUID()
    var message:String
    var symbol="checkmark.circle"
    var undo=false
}
enum Output:String,CaseIterable,Identifiable {
    case png,pdf,sheet
    var id:String{rawValue}
    var title:Pair{
        switch self {case .png:return ["图像 · PNG","Image · PNG"];case .pdf:return ["原大 · PDF","Actual size · PDF"];case .sheet:return ["A4 裁切纸样","A4 cut sheet"]}
    }
}
@MainActor final class Desk: ObservableObject {
    let museum = Museum.volume
    private let archive:Archive
    private var canWrite = true
    private var previous:Data?
    private var needsWrite = false
    @Published private(set) var writeFailed=false
    @Published private(set) var lastStored:UUID?
    var savedHere:Bool{recorded && !writeFailed && (lastStored==writing?.id || !needsWrite)}
    private var writeJob:Task<Void,Never>?
    private var remarkJob:Task<Void,Never>?
    private var removed:(Letter,Int)?
    @Published private(set) var cabinet:Cabinet
    @Published var tab:Tab = .wander
    @Published var trail:[Screen]=[]
    @Published var search = ""
    @Published var group:String?
    @Published var savedOnly=false
    @Published var activateSearch=0
    @Published var dense=false
    @Published var galleryAnchor:Int?
    @Published var sceneAnchor:Int?
    @Published var mailAnchor:UUID?
    @Published var mailQuery=""
    @Published var remark:Remark?
    @Published var message:String?
    @Published var instructions=false
    @Published var importing:Cabinet?
    @Published var writing:Letter?
    @Published var stamped:Motif?
    @Published var toggleSide=false
    @Published var showCredits=false
    @Published var confirmDeletion:Letter?
    @Published var exportBusy=false
    @Published var outputList=false
    @Published var showingProof=false
    @Published var resetWords=false
    @Published var glass=Glass()
    @Published var facing=Glass()
    @Published var coupled=true
    @Published var mode=LayerMode.facing
    @Published var divider:CGFloat=0.5
    @Published var showOriginal=false
    @Published var rightActive=false
    @Published var focusInLetter=false
    @Published var displacement:Movement?
    struct Movement:Equatable{let id=UUID();let dx:CGFloat,dy:CGFloat}
    func shiftImage(_ dx:CGFloat,_ dy:CGFloat) {
        if top == .compose,let note=writing {
            guard !focusInLetter,!note.fitted,!showingProof,!(toggleSide && note.format == .postcard) else{return}
            let well=CardGeometry(format:note.format).well
            change{$0.focus=note.position.panned(note.art.recto,well,dx:-dx*well.width*0.11,dy:-dy*well.height*0.11)}
        }else if viewing || (pairing && mode == .facing) {
            displacement=Movement(dx:dx,dy:dy)
        }
    }
    private struct Viewpoint {
        var first:Glass,second:Glass
        var original:Bool,mode:LayerMode,split:CGFloat
        var linked:Bool,right:Bool
    }
    private var travel:[Int:Viewpoint]=[:]
    private func restoreViewpoint(){
        resetView()
        if top != nil,let v=travel.removeValue(forKey:trail.count){
            glass=v.first;facing=v.second;showOriginal=v.original
            mode=v.mode;divider=v.split;coupled=v.linked;rightActive=v.right
        }
    }
    func resetView() {
        glass=Glass();facing=Glass();divider=0.5;rightActive=false;showOriginal=false
    }
    func adjustZoom(_ step:Int){
        if rightActive && !coupled {
            facing=facing.stepping(step)
        }else{
            glass=glass.stepping(step)
            if coupled {facing=glass}
        }
    }
    @Published var sceneStep=1
    @Published var isImmersive=false
    var lang:Int {cabinet.locale}
    var en:Bool {lang==1}
    var page:Int {cabinet.page}
    var front:Encounter {museum.scenes[page]}
    var top:Screen? {trail.last}
    var current:Painting? {
        switch top {case .study(let k),.stamp(let k):return museum.work(k)
        case .compare(let i):
            let pair=museum.scenes[i]
            return museum.work(rightActive ? pair.second:pair.first)
        case .compose:return writing?.art
        case .index:return nil
        case nil:return tab == .wander ? museum.work(front.first) : nil}
    }
    var searchResults:[Painting] {museum.find(search,group:group,savedOnly:savedOnly,marks:cabinet.marks)}
    var groups:[String] {museum.scenes.reduce(into:[]) {a,q in if !a.contains(q.group[0]){a.append(q.group[0])}}}
    var typeScale:CGFloat {cabinet.largerLabels ? 1.18 : 1}
    func say(_ zh:String,_ en:String)->String{lang==0 ? zh : en}
    func str(_ value:Pair)->String {value[lang]}
    init(archive:Archive = .local){
        self.archive=archive
        do {let opened=try archive.contents();cabinet=opened.0;previous=opened.1}
        catch {
            canWrite=false
            cabinet=Cabinet()
            writeFailed=true
            message="信匣文件无法读取，原文件已保留。这次打开的内容只能导出。\nThe original file is safe. Changes in this session can only be exported."
        }
    }
    private func schedule(_ immediately:Bool=false){
        needsWrite=true
        writeJob?.cancel()
        if immediately {flush();return}
        writeJob=Task { [weak self] in
            do{try await Task.sleep(for:.milliseconds(300))}catch{return}
            self?.flush()
        }
    }
    func flush(){
        guard canWrite,needsWrite else{return}
        do {
            previous=try archive.write(cabinet,after:previous)
            needsWrite=false
            if writeFailed{writeFailed=false}
            if lastStored != writing?.id {lastStored=writing?.id}
        }catch{
            let notify = !writeFailed
            writeFailed=true
            if notify || error is Archive.Changed {
                if error is Archive.Changed || error is PocketLimit{message=error.localizedDescription}
                else{message=say("没能存到本机。可以先导出备份。","Couldn’t save to this Mac. Export a backup first.")+"\n"+error.localizedDescription}
            }
            if error is Archive.Changed {canWrite=false}
        }
    }
    func notify(_ s:String,icon:String="checkmark.circle",undo:Bool=false) {
        remarkJob?.cancel()
        remark=Remark(message:s,symbol:icon,undo:undo)
        remarkJob=Task { [weak self] in
            do{try await Task.sleep(for:.seconds(undo ? 8 : 2.7))}catch{return}
            self?.remark=nil
        }
    }
    func toggleLanguage(){
        cabinet.locale=1-lang
        if let note=writing,!recorded{
            writing=note.relettered(lang)
        }
        schedule()
    }
    func setSkin(_ v:Skin){cabinet.skin=v;schedule()}
    func toggleLabels(){cabinet.largerLabels.toggle();schedule()}
    func clip(_ art:Painting)->Motif {cabinet.clippings[art.id] ?? art.details[0]}
    func saved(_ art:Painting)->Bool {cabinet.marks.contains(art.id)}
    func bookmark(_ art:Painting){
        if saved(art){cabinet.marks.remove(art.id)}
        else{cabinet.marks.insert(art.id)}
        schedule()
    }
    func leaveWriting(){
        writing=nil;toggleSide=false;focusInLetter=false
        flush()
    }
    func clearTransient(){
        confirmDeletion=nil
        showCredits=false;isImmersive=false
        outputList=false;showingProof=false;resetWords=false
        remark=nil
        NSApp.keyWindow?.makeFirstResponder(nil)
    }
    func open(_ sheet:Screen){
        if top==sheet{return}
        clearTransient()
        let origin=current
        if let top {
            if case .compare(let i)=top,case .study(let key)=sheet {
                rightActive=museum.scenes[i].second==key
            }
            travel[trail.count]=Viewpoint(first:glass,second:facing,original:showOriginal,mode:mode,split:divider,
                                    linked:coupled,right:rightActive)
        }
        if let at=trail.lastIndex(of:sheet){
            travel=travel.filter{$0.key<=at+1}
            trail.removeSubrange((at+1)..<trail.endIndex)
            restoreViewpoint()
        }else{
            if trail.count>4, case .study=sheet {
                travel=travel.reduce(into:[:]){record,pair in
                    if pair.key==1{record[1]=pair.value}
                    if pair.key>3{record[pair.key-2]=pair.value}
                }
                trail.removeSubrange(1...2)
            }
            resetView()
            trail.append(sheet)
        }
        if case .compare(let i)=sheet,let origin,origin.sceneIndex==i{
            rightActive=origin.verso
        }
    }
    var storageEnabled:Bool {canWrite}
    func go(_ place:Tab){
        leaveWriting();clearTransient()
        trail.removeAll();travel.removeAll();resetView();stamped=nil
        tab=place
    }
    func selectScene(_ i:Int, delta:Int=0){
        sceneStep = delta==0 ? (i>page ? 1 : -1) : delta
        if top != nil || tab != .wander {go(.wander)}
        cabinet.page=(i%museum.scenes.count+museum.scenes.count)%museum.scenes.count
        schedule()
    }
    func pageBy(_ delta:Int) {
        guard !instructions && !showCredits else{return}
        switch top{
        case .study(let id):
            let ar=museum.work(id), list=tab == .gallery && trail.count==1 ? searchResults : museum.works
            guard !list.isEmpty else{go(.gallery);return}
            let next:Painting
            if let at=list.firstIndex(where:{$0.id==id}){
                next=list[(at+delta+list.count)%list.count]
            }else if delta>0 {
                next=list.first{$0.number>ar.number} ?? list[0]
            }else{
                next=list.last{$0.number<ar.number} ?? list[list.count-1]
            }
            resetView()
            trail[trail.count-1] = .study(next.id)
        case .compare(let i):
            let n=museum.scenes.count
            resetView()
            trail[trail.count-1] = .compare((i+n+delta)%n)
        case nil:if tab == .wander{selectScene(page+delta,delta:delta)}
        default:break
        }
    }
    func returnToPrevious(){
        if outputList {outputList=false;return}
        if showingProof {showingProof=false;return}
        if instructions {instructions=false;return}
        if isImmersive {isImmersive=false;return}
        if showCredits {showCredits=false;return}
        guard let s=top else{return}
        if case .stamp=s {stamped=nil}
        if s == .compose {leaveWriting()}
        clearTransient();trail.removeLast()
        restoreViewpoint()
    }
    func showGallerySearch(){
        let focus=tab == .gallery && top==nil
        go(.gallery)
        if !focus {search="";group=nil;savedOnly=false}
        activateSearch+=1
    }
    func invite(_ art:Painting){
        if writing != nil {go(.wander)}
        let poem=museum.pair(art).folio[art.verso ? 1:0][lang]
        writing=Letter(painting:art.id,lang:lang,piece:clip(art),message:poem)
        toggleSide=false
        open(.compose)
    }
    func resume(_ letter:Letter) {
        writing=letter
        toggleSide=false
        open(.compose)
    }
    var recorded:Bool {writing.map{l in cabinet.letters.contains(where:{$0.id==l.id})} ?? false}
    func saveWriting(_ letter:Letter,immediately:Bool=false) {
        var l=letter
        l.modified=Date()
        writing=l
        if cabinet.letters.first?.id == l.id {cabinet.letters[0]=l}
        else{cabinet.letters.removeAll{$0.id==l.id};cabinet.letters.insert(l,at:0)}
        schedule(immediately)
    }
    func change(_ body:(inout Letter)->Void) {
        guard var l=writing else{return}
        body(&l)
        guard l != writing else{return}
        if l.to.utf8.count+l.message.utf8.count+l.from.utf8.count>Cabinet.capacity {
            message=PocketLimit.oversized.localizedDescription
            return
        }
        saveWriting(l)
    }
    func keep(){
        if let letter=writing {
            if !recorded {saveWriting(letter,immediately:true)} else {flush()}
            if !canWrite || needsWrite{return}
            returnToPrevious()
            notify(say("已存入信匣","Saved in Letters"),icon:"envelope")
        }
    }
    func duplicate(_ l:Letter){
        var q=l
        q.id=UUID()
        q.modified=Date()
        cabinet.letters.insert(q,at:0);schedule()
    }
    func remove(_ letter:Letter){
        guard canWrite else{return}
        guard let i=cabinet.letters.firstIndex(where:{$0.id==letter.id}) else{return}
        removed=(letter,i);confirmDeletion=nil
        cabinet.letters.remove(at:i)
        schedule(true)
        if !writeFailed {notify(say("已移出信匣","Letter removed"),icon:"trash",undo:true)}
    }
    func undoDeletion(){
        guard let (original,i)=removed else{return}
        var l=original
        if let existing=cabinet.letters.first(where:{$0.id==l.id}){
            if existing.sameContents(as:l){
                removed=nil;remark=nil
                return
            }
            l.id=UUID()
        }
        cabinet.letters.insert(l,at:min(i,cabinet.letters.count))
        removed=nil;remark=nil;schedule(true)
    }
    var canUndoDeletion:Bool{removed != nil}
    func mergeImport(){
        guard let batch=importing,canWrite else{return}
        let restored=cabinet.combined(with:batch)
        let addition=restored.letters.count-cabinet.letters.count
        importing=nil
        do {
            previous=try archive.write(restored,after:previous)
            writeFailed=false
            writeJob?.cancel()
            cabinet=restored
            needsWrite=false
            mailQuery=""
            go(.mail)
            notify(say("已合并，新增 \(addition) 张画笺","Merged · \(addition) letters added"))
        } catch {
            if error is Archive.Changed {canWrite=false;writeFailed=true}
            message=say("没能合并，原信匣保留。","The merge failed. The previous letters are safe.")+"\n"+error.localizedDescription
        }
    }
    func chooseStamp(_ art:Painting) {
        stamped = writing?.painting == art.id ? writing?.piece:clip(art)
        open(.stamp(art.id))
    }
    func acceptStamp(_ art:Painting,writeNow:Bool=false) {
        guard let piece=stamped else{return}
        if writing != nil {change{$0.piece=piece}}
        else {cabinet.clippings[art.id]=piece;schedule()}
        returnToPrevious()
        if writeNow && writing==nil{invite(art)}
        else if writing==nil{notify(say("邮票已换好","Stamp updated"))}
    }
}
