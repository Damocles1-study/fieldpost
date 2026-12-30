import SwiftUI
import AppKit
import Combine

#if !DEVELOPMENT
@main
struct Fieldpost:App{
    @StateObject private var desk=Desk()
    var body:some Scene{
        Window("寄景  Fieldpost",id:"main"){
            FrontDesk()
                .frame(minWidth:780,minHeight:550)
                .environmentObject(desk)
                .preferredColorScheme(desk.cabinet.skin.scheme)
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)){_ in desk.flush()}
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willResignActiveNotification)){_ in desk.flush()}
                .onReceive(NotificationCenter.default.publisher(for:NSWindow.willCloseNotification)){_ in desk.flush()}
        }
        .defaultSize(width:1320,height:838)
        .defaultPosition(.center)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands{
            FieldpostCommands(desk:desk)
        }
    }
}
#endif

struct FrontDesk:View {
    @EnvironmentObject var desk:Desk
    var body:some View{
        Shell()
            .sheet(isPresented:$desk.instructions){Guide()}
            .alert(desk.say("寄景","Fieldpost"),isPresented:Binding(get:{desk.message != nil},set:{if !$0{desk.message=nil}})) {
                Button(desk.say("好","OK"),role:.cancel){}
            }message:{
                Text(desk.message ?? "")
            }
            .alert(desk.say("合并到本机信匣？","Merge into Letters?"),isPresented:Binding(get:{desk.importing != nil},set:{if !$0{desk.importing=nil}}),presenting:desk.importing){ batch in
                Button(desk.say("合并","Merge")){
                    desk.importing=batch
                    desk.mergeImport()
                }
                Button(desk.say("取消","Cancel"),role:.cancel){}
            }message:{batch in
                Text(desk.say("文件里有 \(batch.letters.count) 张画笺、\(batch.marks.count) 幅收藏。保留本机原稿。","The file contains \(batch.letters.count) letters and \(batch.marks.count) bookmarks. Originals on this Mac will be kept."))
            }
    }
}

extension Desk {
    var clear:Bool{!instructions && !showCredits && !exportBusy && message==nil && importing==nil && confirmDeletion==nil && !resetWords}
    var canExport:Bool {
        guard clear,!showingProof,!outputList else{return false}
        if cutting{return true}
        guard top == .compose,let draft=writing else{return false}
        return Manuscript(draft).fits
    }
    var canMove:Bool {
        if !clear || showingProof || outputList {return false}
        if top == .compose,let n=writing {
            return !focusInLetter && !n.fitted && !(toggleSide && n.format == .postcard)
        }
        guard viewing || (pairing && mode == .facing) else{return false}
        return (pairing && rightActive && !coupled ? facing:glass).factor>1.0001
    }
    var canTurn:Bool {
        if !clear{return false}
        switch top {
        case .study,.compare:return true
        case nil:return tab == .wander
        default:return false
        }
    }
    var cutting:Bool{if case .stamp=top{return true};return false}
    var viewing:Bool{if case .study=top{return true};return false}
    var pairing:Bool{if case .compare=top{return true};return false}
    var canActOnWork:Bool {clear && current != nil && !cutting && top != .compose}
    var canScale:Bool{clear && (viewing || cutting || (pairing && mode == .facing))}
    func scaleStep(_ direction:Int) {
        if cutting {changeCrop(direction)}
        else{adjustZoom(direction)}
    }
    func moveHorizontal(_ direction:Int) {
        if cutting {nudge(Double(direction),0)}
        else if pairing && mode == .reveal {splitBy(0.025*CGFloat(direction))}
        else {pageBy(direction)}
    }
    func writeNew(){
        if let a=current,canActOnWork {invite(a)}
        else{go(.gallery)}
    }
    func revealSearch(){
        if tab == .mail && top==nil && !cabinet.letters.isEmpty {activateSearch+=1}
        else {showGallerySearch()}
    }
    func persistDraft(){
        guard let letter=writing else{return}
        if !recorded{saveWriting(letter,immediately:true)}
        flush()
        if storageEnabled && !writeFailed && message==nil {notify(say("已存入信匣","Saved in Letters"),icon:"envelope")}
    }
}

struct FieldpostCommands:Commands {
    @ObservedObject var desk:Desk
    func name(_ zh:String,_ en:String)->String{desk.say(zh,en)}
    var body:some Commands{
        CommandGroup(replacing:.appInfo){
            Button(name("关于寄景","About Fieldpost")){desk.instructions=true}.disabled(!desk.clear)
        }
        CommandGroup(replacing:.newItem){
            Button(name("写张画笺","Write a card")){desk.writeNew()}
                .keyboardShortcut("n")
                .disabled(!desk.clear || desk.cutting)
            Button(name("存入信匣","Keep in Letters")){desk.persistDraft()}
                .keyboardShortcut("s")
                .disabled(!desk.clear || desk.top != .compose || !desk.storageEnabled)
            Button(name("导出…","Export…")){
                if let a=desk.current,desk.cutting,let m=desk.stamped{desk.exportStamp(a,m)}
                else {desk.outputList=true}
            }.keyboardShortcut("e")
                .disabled(!desk.canExport)
            Divider()
            Button(name("备份信匣与收藏…","Back Up Letters and Bookmarks…")){desk.saveToFile()}
                .disabled(!desk.clear)
            Button(name("合并备份…","Merge Backup…")){desk.loadFromFile()}
                .disabled(!desk.clear || !desk.storageEnabled)
            Button(name("撤销移出信匣","Restore Removed Letter")){desk.undoDeletion()}
                .disabled(!desk.clear || !desk.canUndoDeletion)
        }
        CommandGroup(after:.toolbar){
            Button(name("切换到英文","Switch to Chinese")){desk.toggleLanguage()}
                .keyboardShortcut("l",modifiers:[.command,.shift])
                .disabled(!desk.clear)
            Toggle(name("增大界面文字","Larger Labels"),isOn:Binding(get:{desk.cabinet.largerLabels},set:{_ in desk.toggleLabels()}))
            Menu(name("外观","Appearance")){
                Picker(name("外观","Appearance"),selection:Binding(get:{desk.cabinet.skin},set:{desk.setSkin($0)})){
                    ForEach(Skin.allCases){v in Text(desk.str(v.labels)).tag(v)}
                }
            }
            Divider()
            Button(name("放大","Zoom In")){desk.scaleStep(1)}
                .keyboardShortcut("+").disabled(!desk.canScale)
            Button(name("缩小","Zoom Out")){desk.scaleStep(-1)}
                .keyboardShortcut("-").disabled(!desk.canScale)
            Button(name("还原大小","Fit to View")){desk.scaleStep(0)}
                .keyboardShortcut("0").disabled(!desk.canScale)
            Button(desk.isImmersive ? name("退出看图","Exit Viewer"):name("沉浸看图","Open Viewer")){
                desk.isImmersive.toggle()
            }.keyboardShortcut(.return,modifiers:.command)
                .disabled(!desk.clear || !desk.viewing)
        }
        CommandMenu(name("去往","Go")){
            ForEach(Tab.allCases){t in
                Button(desk.str(t.label)){desk.go(t)}
                    .keyboardShortcut(KeyEquivalent(Character(String(t.id+1))))
                    .disabled(!desk.clear)
            }
            Button(name("全部主题","All Encounters")){desk.go(.wander);desk.open(.index)}
                .keyboardShortcut("4").disabled(!desk.clear)
            Divider()
            Button(name("查找","Find")){desk.revealSearch()}
                .keyboardShortcut("f").disabled(!desk.clear)
            Button(name("返回","Back")){desk.returnToPrevious()}
                .keyboardShortcut("[").disabled(!desk.clear || desk.top==nil)
            Divider()
            paging
            if desk.canMove {
                Divider()
                Button(name("取景向左","Pan Left")){desk.shiftImage(-1,0)}.keyboardShortcut(.leftArrow,modifiers:.option)
                Button(name("取景向右","Pan Right")){desk.shiftImage(1,0)}.keyboardShortcut(.rightArrow,modifiers:.option)
                Button(name("取景向上","Pan Up")){desk.shiftImage(0,-1)}.keyboardShortcut(.upArrow,modifiers:.option)
                Button(name("取景向下","Pan Down")){desk.shiftImage(0,1)}.keyboardShortcut(.downArrow,modifiers:.option)
            }
        }
        CommandMenu(name("画作","Painting")){
            if case .compare(let i)=desk.top {
                let q=desk.museum.scenes[i]
                Picker(name("当前画幅","Active work"),selection:$desk.rightActive){
                    Text(name("左幅 · ","Left · ")+desk.str(desk.museum.work(q.first).name)).tag(false)
                    Text(name("右幅 · ","Right · ")+desk.str(desk.museum.work(q.second).name)).tag(true)
                }
                .pickerStyle(.inline)
                .disabled(!desk.clear)
                Divider()
            }
            Button(name("画作资料","Object Record")){
                if desk.viewing {desk.showCredits=true}
                else if let work=desk.current {desk.open(.study(work.id));desk.showCredits=true}
            }.keyboardShortcut("i").disabled(!desk.canActOnWork)
            Button(desk.current.map{desk.saved($0)} == true ? name("取消收藏","Remove Bookmark"):name("收藏","Bookmark")){
                if let w=desk.current{desk.bookmark(w)}
            }.keyboardShortcut("d").disabled(!desk.canActOnWork)
            Button(name("两幅对看","Compare")){
                if let w=desk.current{desk.open(.compare(w.sceneIndex))}
            }.keyboardShortcut("k").disabled(!desk.canActOnWork || desk.pairing)
            Button(name("取枚邮票","Choose a Stamp")){
                if let w=desk.current{desk.chooseStamp(w)}
            }.keyboardShortcut("t").disabled(!desk.clear || desk.current==nil || desk.cutting || desk.showingProof)
            if desk.cutting,let a=desk.current{
                Divider()
                ForEach(0..<3,id:\.self){i in
                    Button(desk.str(a.details[i].label)){desk.stamped=a.details[i]}
                        .keyboardShortcut(KeyEquivalent(Character(String(i+1))),modifiers:[])
                        .disabled(!desk.clear)
                }
                Button(name("用这枚","Use Stamp")){desk.acceptStamp(a)}
                    .keyboardShortcut(.return,modifiers:[]).disabled(!desk.clear)
            }
        }
        CommandGroup(replacing:.help){
            Button(name("寄景帮助","Fieldpost Help")){desk.instructions=true}.keyboardShortcut("?",modifiers:.command)
                .disabled(!desk.clear)
        }
    }
    @ViewBuilder var paging:some View {
        if desk.cutting && desk.clear {
            Button(name("向上移动取景框","Move Frame Up")){desk.nudge(0,-1)}.keyboardShortcut(.upArrow,modifiers:[])
            Button(name("向下移动取景框","Move Frame Down")){desk.nudge(0,1)}.keyboardShortcut(.downArrow,modifiers:[])
        }
        if desk.clear && (desk.canTurn || desk.cutting){
            let overlay=desk.pairing && desk.mode == .reveal
            Button(desk.cutting || overlay ? name("向左","Move Left"):name("上一幅","Previous")){
                desk.moveHorizontal(-1)
            }.keyboardShortcut(.leftArrow,modifiers:[])
            Button(desk.cutting || overlay ? name("向右","Move Right"):name("下一幅","Next")){
                desk.moveHorizontal(1)
            }.keyboardShortcut(.rightArrow,modifiers:[])
            if overlay {
                Button(name("上一对","Previous Pair")){desk.pageBy(-1)}.keyboardShortcut(.leftArrow,modifiers:.command)
                Button(name("下一对","Next Pair")){desk.pageBy(1)}.keyboardShortcut(.rightArrow,modifiers:.command)
            }
        }
    }
}
