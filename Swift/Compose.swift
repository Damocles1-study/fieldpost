import SwiftUI
import AppKit

extension Letter {
    var seed:String { Museum.volume.pair(art).folio[art.verso ? 1:0][lang] }
    func relettered(_ language:Int)->Self{
        var v=self
        v.lang=language
        if v.message==seed {v.message=v.seed}
        if language==1 && v.script == .columns && !v.isHan {v.script = .book}
        return v
    }
}
extension Desk{
    func field<T>(_ path:WritableKeyPath<Letter,T>,of note:Letter)->Binding<T> {
        Binding(get:{self.writing?[keyPath:path] ?? note[keyPath:path]},set:{value in
            guard self.writing?.id==note.id else{return}
            self.change{$0[keyPath:path]=value}
        })
    }
    func switchFace(_ value:Bool){toggleSide=value}
}
enum InputKey:Hashable{case name,body,sign}
struct Compose:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    @FocusState private var focus:InputKey?
    let grid:Spread
    var body:some View{
        if let letter=desk.writing {
            let side=clamp(grid.width*0.301,312,467)
            let width=grid.width-side
            let f=Impression(letter)
            let short=grid.compact
            let top=clamp(grid.head*0.84,64,85)
            let h=grid.height-top
            let sideInsets=min(width*0.062,70)
            let pad=clamp(grid.width*0.031,24,60)
            let room=CGSize(width:width-2*sideInsets,height:h-(short ? 143:195))
            let back=letter.format == .postcard && desk.toggleSide
            let saved=desk.recorded
            let layout=f.size.contained(in:room)
            ZStack{
                VStack(spacing:0){
                    FeatureBar(grid:grid,title:desk.str(letter.art.name)){
                        TextTool(title:saved ? desk.say("完成","Done"):desk.say("存入信匣","Keep"),point:14*grid.type,compact:true){desk.keep()}
                            .disabled(!desk.storageEnabled)
                            .help(desk.say("存入信匣","Save in Letters")+"  ⌘S")
                        Primary(text:desk.say("导出","Export"),icon:"square.and.arrow.up",compact:true,font:14){
                            focus=nil;desk.outputList=true
                        }.disabled(!f.body.fits || desk.exportBusy)
                            .popover(isPresented:$desk.outputList,arrowEdge:.bottom) {OutputChoices(letter:letter)}
                    }
                    HStack(alignment:.top,spacing:0){
                        VStack(spacing:0){
                            HStack(spacing:7){
                                LayoutChips(letter:letter,compact:width<640)
                                Spacer(minLength:7)
                                Tool("arrow.up.left.and.arrow.down.right",desk.say("预览画笺","Preview card"),side:37,point:16){
                                    focus=nil;desk.showingProof=true
                                }.disabled(!f.body.fits)
                            }.padding(.horizontal,max(18,sideInsets-4)).frame(height:short ? 66:86)
                            Spacer(minLength:0)
                            WorkingCard(face:f,back:back,layout:layout){
                                if letter.format == .postcard {desk.toggleSide=true}
                                focus = .body
                            }
                            .frame(width:layout.width,height:layout.height)
                            Spacer(minLength:0)
                            PictureControls(letter:letter,width:width-1.8*sideInsets)
                                .padding(.horizontal,sideInsets*0.9)
                                .frame(height:short ? 77:109)
                        }
                        .frame(width:width,height:h)
                        .background(ink.dark ? Color("101514",alpha:1):Color("E4E3D8",alpha:1))
                        .contentShape(Rectangle())
                        CardInspector(note:letter,focus:$focus,width:side-2*pad,height:h,valid:f.body.fits)
                            .padding(.horizontal,pad)
                            .frame(width:side,height:h)
                    }
                }
                .disabled(desk.showingProof)
                .accessibilityHidden(desk.showingProof)
                if desk.showingProof {
                    FinishedCard(face:f,grid:grid,back:back)
                }
            }
            .onDisappear{desk.focusInLetter=false}
            .onChange(of:focus){_,key in
                desk.focusInLetter=key != nil
                if key != nil && letter.format == .postcard {desk.toggleSide=true}
            }
        }
    }
}

struct LayoutChips:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let letter:Letter
    var compact:Bool
    var body:some View{
        HStack(spacing:compact ? 1:9){
            ForEach(Format.allCases){choice in
                let symbol=choice == .letter ? "rectangle":(choice == .portrait ? "rectangle.portrait":"square.on.square")
                let selected=letter.format==choice
                Button{
                    if !selected {
                        desk.change{$0.format=choice}
                        desk.toggleSide=false
                    }
                }label:{
                    HStack(spacing:6){
                        if !compact || !desk.en || desk.typeScale<1.1{
                            Image(systemName:symbol)
                        }
                        Text(desk.str(choice.labels))
                    }
                }
                .buttonStyle(InkButton(kind:selected ? .wash:.plain,size:(compact ? 13.3:14.5)*desk.typeScale,height:35,active:selected))
                .accessibilityAddTraits(selected ? .isSelected:[])
            }
        }
    }
}

struct WorkingCard:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Local private var start:PaperFocus?
    @Local private var pinch:CGFloat?
    @Local private var overPhoto=false
    let face:Impression
    let back:Bool
    let layout:CGSize
    var focus:()->Void
    var body:some View {
        let well=face.forms.well
        let r=layout.width/face.size.width
        let note=face.letter
        ZStack(alignment:.topLeading){
            CardPrint(impression:face,back:back).frame(width:layout.width,height:layout.height)
                .shadow(color:.black.opacity(ink.dark ? 0.38:0.14),radius:21,x:1,y:13)
                .shadow(color:.black.opacity(0.13),radius:1.4,x:0,y:1.8)
            if !back {
                Color.clear.frame(width:well.width*r,height:well.height*r)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:2).onChanged{g in
                        if note.fitted{return}
                        if start==nil{start=note.position}
                        if let start {
                            let f=start.panned(face.art.recto,well,dx:g.translation.width/r,dy:g.translation.height/r)
                            desk.change{$0.focus=f}
                        }
                    }.onEnded{_ in start=nil})
                    .gesture(MagnifyGesture().onChanged{e in
                        if pinch==nil{pinch=note.fitted ? 1:note.position.zoom}
                        if let pinch {desk.change{$0.setScale(Double(pinch*e.magnification))}}
                    }.onEnded{_ in pinch=nil})
                    .onTapGesture(count:2){desk.change{$0.focus=nil;$0.fitted=false}}
                    .help(note.fitted ? desk.say("双击填满","Double-click to fill"):desk.say("拖动画面，双击复位","Drag to reframe. Double-click to reset."))
                    .offset(x:well.minX*r,y:well.minY*r)
            }
            if face.pages==1 || back {
                let mark=face.forms.stamp,write=face.forms.writing
                Button{desk.chooseStamp(face.art)}label:{
                    Color.clear.contentShape(Rectangle())
                        .frame(width:mark.w*r*1.13,height:mark.w*r*1.28)
                }.buttonStyle(InkButton(kind:.art))
                .help(desk.say("换邮票","Change stamp"))
                .accessibilityLabel(desk.say("换邮票","Change stamp"))
                .position(x:mark.x*r,y:mark.y*r)
                Color.clear
                    .frame(width:write.width*r,height:write.height*r)
                    .contentShape(Rectangle())
                    .onTapGesture(perform:focus)
                    .offset(x:write.minX*r,y:write.minY*r)
                    .accessibilityHidden(true)
                if !face.body.fits {
                    Text(desk.say("文字超出纸面","The text is too long"))
                        .font(.system(size:13*desk.typeScale,weight:.semibold)).foregroundStyle(Color(note.stock.colors[2],alpha:1))
                        .multilineTextAlignment(.center).frame(width:write.width*r)
                        .position(x:write.midX*r,y:write.midY*r).allowsHitTesting(false)
                }
            }
        }.frame(width:layout.width,height:layout.height)
    }
}
struct PictureControls:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    var letter:Letter
    var width:CGFloat
    var body:some View{
        let scale=Binding<Double>(get:{letter.fitted ? 1:letter.position.zoom},set:{v in desk.change{$0.setScale(v)}})
        let flip=letter.format == .postcard
        let facing=flip && desk.toggleSide
        let tight=width<530
        let right=desk.say("翻面","Flip")
        let fit=letter.fitted
        HStack(spacing:6){
            if !facing{
                let label=fit ? desk.say("填满","Fill"):desk.say("全画","Fit")
                TextTool(title:label,icon:fit ? "rectangle.expand.vertical":"arrow.up.left.and.down.right.and.arrow.up.right.and.down.left",point:(tight ? 13:14)*desk.typeScale,compact:true){
                    desk.change{$0.fitted.toggle()}
                }.help(fit ? desk.say("填满画框","Fill illustration area"):desk.say("保留整幅画","Fit the entire painting"))
                Spacer(minLength:4)
                Tool("minus",desk.say("缩小画面","Zoom out"),side:26,point:13){desk.change{$0.setScale(max(1,$0.position.zoom/1.16))}}
                    .disabled(fit || letter.position.zoom<=1.0001)
                Slider(value:scale,in:1...4)
                    .controlSize(.regular)
                    .frame(width:clamp(width*(flip ? 0.246:0.32),86,243))
                    .accessibilityLabel(desk.say("画面缩放","Painting scale"))
                    .accessibilityValue("\(Int(scale.wrappedValue*100))%")
                    .disabled(fit)
                Tool("plus",desk.say("放大画面","Zoom in"),side:26,point:13){desk.change{$0.setScale($0.position.zoom*1.16)}}
                    .disabled(fit || letter.position.zoom>=3.999)
                Spacer(minLength:3)
                Tool("arrow.counterclockwise",desk.say("还原画面","Reset framing"),side:31,point:15){desk.change{$0.fitted=false;$0.focus=nil}}
                    .disabled(letter.focus==nil && !fit)
            }else{
                Text(desk.say("背面","Back of card")).font(.system(size:14*desk.typeScale,weight:.medium)).foregroundStyle(ink.secondary)
                Spacer()
            }
            if flip {
                TextTool(title:right,icon:"arrow.triangle.2.circlepath",point:(tight ? 13:14)*desk.typeScale,compact:true){
                    desk.toggleSide.toggle()
                }.padding(.leading,tight ? 6:14)
            }
        }
    }
}
struct CardInspector:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let note:Letter
    let focus:FocusState<InputKey?>.Binding
    let width:CGFloat
    let height:CGFloat
    let valid:Bool
    var compact:Bool{height<688 || width<286}
    var ts:CGFloat{desk.typeScale}
    var fs:CGFloat{(compact ? 13.3:14.4)*ts}
    var rhythm:CGFloat{compact ? 11:17}
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:0){
                field(desk.say("称呼","To"),.name,\Letter.to)
                HStack(alignment:.center,spacing:8) {
                    tag(desk.say("寄语","Message"))
                    Spacer()
                    if note.message != note.seed{
                        Button{
                            if note.message.isEmpty{desk.change{$0.message=note.seed}}
                            else{desk.resetWords=true}
                        }label:{
                            Image(systemName:"text.quote").font(.system(size:fs+2))
                        }.buttonStyle(InkButton(kind:.quiet,height:28,fixed:32))
                            .help(desk.say("用原来的短句","Use the suggested lines"))
                            .accessibilityLabel(desk.say("用原来的短句","Use suggested message"))
                            .confirmationDialog(desk.say("换成原来的短句？","Replace your message?"),isPresented:$desk.resetWords,titleVisibility:.visible) {
                                Button(desk.say("替换","Replace"),role:.destructive){desk.change{$0.message=note.seed}}
                                Button(desk.say("保留原文","Keep my message"),role:.cancel){}
                            } message:{Text(note.seed)}
                    }
                }.frame(height:30).padding(.top,rhythm*0.8)
                ZStack(alignment:.topLeading){
                    if note.message.isEmpty{
                        Text(desk.say("写几句话","Write a few lines")).foregroundStyle(ink.secondary)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text:desk.field(\.message,of:note))
                        .scrollContentBackground(.hidden)
                        .scrollIndicators(.automatic)
                        .padding(.horizontal,-5)
                        .focused(focus,equals:.body)
                        .onExitCommand{focus.wrappedValue=nil}
                        .lineSpacing(4)
                        .accessibilityLabel(desk.say("寄语","Message"))
                }
                .font(.system(size:fs+1))
                .padding(.top,6)
                .frame(height:clamp(height*0.152,88,169))
                line(.body)
                if !valid{
                    Text(desk.fitAdvice(note))
                        .font(.system(size:fs)).foregroundStyle(ink.color)
                        .fixedSize(horizontal:false,vertical:true).padding(.top,9)
                }
                field(desk.say("署名","From"),.sign,\Letter.from)
                HStack(spacing:5){
                    tag(desk.say("日期","Date"))
                    Spacer(minLength:3)
                    if note.dated{
                        DatePicker(desk.say("日期","Date"),selection:desk.field(\.selectedDate,of:note),displayedComponents:.date)
                            .labelsHidden().datePickerStyle(.compact).frame(maxWidth:149,alignment:.trailing)
                    }
                    Toggle(desk.say("显示日期","Include date"),isOn:desk.field(\.dated,of:note))
                        .toggleStyle(.switch).controlSize(.small).labelsHidden()
                }.frame(height:40).padding(.top,rhythm*0.78)
                stock.padding(.top,rhythm*1.45)
                faces.padding(.top,rhythm)
                HStack(spacing:6){
                    tag(desk.say("题签","Caption"))
                    Spacer()
                    HStack(spacing:0){
                        ForEach([0,1],id:\.self){i in
                            let on=note.lang==i
                            Button{desk.change{$0=$0.relettered(i)}}label:{ Text(i==0 ? "中文":"English") }
                                .buttonStyle(InkButton(kind:on ? .wash:.plain,size:fs-0.3,height:32,active:on))
                                .accessibilityAddTraits(on ? .isSelected:[])
                        }
                    }
                }.padding(.top,rhythm)
                Button{desk.chooseStamp(note.art)}label:{
                    HStack(spacing:13){
                        StampPaper(art:note.art,motif:note.piece,width:compact ? 46:56)
                            .rotationEffect(.degrees(-5.1))
                            .shadow(color:.black.opacity(0.15),radius:2.2,y:1.1)
                        VStack(alignment:.leading,spacing:4){
                            Text(desk.say("换邮票","Change stamp")).font(.system(size:fs,weight:.medium))
                            Text(desk.str(note.piece.label)).font(Face.display(desk.en,fs+1.6,emphasis:desk.en))
                                .lineLimit(2).multilineTextAlignment(.leading).foregroundStyle(ink.secondary)
                        }
                        Spacer(minLength:2)
                        Image(systemName:"chevron.forward").font(.system(size:fs-1)).foregroundStyle(ink.secondary)
                    }.padding(.horizontal,4)
                }.buttonStyle(InkButton(kind:.art)).padding(.top,rhythm*1.65)
                if desk.writeFailed {
                    RecoveryLine().padding(.top,rhythm*1.5)
                }else if desk.savedHere {
                    Label(desk.say("已在信匣","In Letters"),systemImage:"envelope")
                        .font(.system(size:12.5*ts)).foregroundStyle(ink.secondary)
                        .padding(.top,rhythm*1.65)
                }
            }
            .frame(width:width,alignment:.leading)
            .padding(.vertical,compact ? 7:18)
            .padding(.horizontal,4)
        }
        .frame(width:width+10,height:height)
    }
    func tag(_ s:String)->some View {
        Text(s).font(.system(size:fs,weight:.medium))
            .lineLimit(1).foregroundStyle(ink.graphite)
    }
    func line(_ k:InputKey)->some View{
        let active=focus.wrappedValue==k
        return Rectangle().fill(active ? ink.color:ink.hair).frame(height:active ? 1.7:1)
    }
    func field(_ title:String,_ key:InputKey,_ path:WritableKeyPath<Letter,String>)->some View{
        VStack(spacing:0) {
            HStack(spacing:12){
                tag(title)
                TextField(title,text:desk.field(path,of:note),prompt:Text(""))
                    .textFieldStyle(.plain).font(.system(size:fs+1))
                    .accessibilityLabel(title)
                    .focused(focus,equals:key)
                    .onExitCommand{focus.wrappedValue=nil}
                    .onSubmit{focus.wrappedValue=key == .name ? .body:nil}
            }.frame(height:compact ? 45:56)
            line(key)
        }
    }
    var stock:some View{
        let size=clamp((width-68)/6.4,24,31.5)
        return HStack(spacing:5){
            tag(desk.say("笺色","Paper"))
            Spacer(minLength:3)
            HStack(spacing:clamp((width-5*size-69)/4,5,18)){
                ForEach(Stock.allCases){q in
                    let selected=note.stock==q
                    Button{desk.change{$0.stock=q}}label:{
                        ZStack{
                            Circle().fill(Color(q.colors[0],alpha:1))
                                .overlay(Circle().stroke(.black.opacity(0.14),lineWidth:0.8))
                            if selected{
                                Image(systemName:"checkmark").font(.system(size:13,weight:.semibold)).foregroundStyle(Color(q.colors[1],alpha:1))
                            }
                        }.frame(width:size,height:size)
                    }.buttonStyle(InkButton(kind:.art))
                    .help(desk.str(q.labels)).accessibilityLabel(desk.str(q.labels))
                    .accessibilityAddTraits(selected ? .isSelected:[])
                }
            }.padding(.trailing,2)
        }.frame(height:36)
    }
    var faces:some View{
        HStack(spacing:5){
            tag(desk.say("字样","Type"))
            Spacer(minLength:3)
            HStack(spacing:2){
                ForEach(ScriptFace.allCases){f in
                    let active=note.script==f
                    if f != .columns || note.isHan || note.lang==0 || active{
                        Button{desk.change{$0.script=f}}label:{
                            let name=desk.str(f.labels)
                            let font=desk.en ? (f == .brush ? "Baskerville-Italic":"Baskerville"):(f == .book ? PrintingFont.song:PrintingFont.brush)
                            Text(name).font(.custom(font,fixedSize:fs+(desk.en ? 2:1)))
                        }
                        .buttonStyle(InkButton(kind:active ? .wash:.plain,size:fs-1,height:34,active:active))
                        .accessibilityAddTraits(active ? .isSelected:[])
                    }
                }
            }
        }
    }
}

struct OutputChoices:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) var ink
    let letter:Letter
    func line(_ format:Output)->String {
        let printSize=letter.format == .portrait ? "105 × 148 mm":"148 × 105 mm"
        switch format {
        case .png:
            switch letter.format{
            case .letter:return "2960 × 2100 px"
            case .portrait:return "2100 × 2960 px"
            case .postcard:return "2960 × 4200 px · "+desk.say("正反相连","Both sides")
            }
        case .pdf:return printSize+(letter.format == .postcard ? desk.say(" · 两页"," · 2 pages"):"")
        case .sheet:return "210 × 297 mm · "+desk.say("裁切线","Trim marks")
        }
    }
    var body:some View{
        VStack(alignment:.leading,spacing:1){
            ForEach(Output.allCases){q in
                Button{
                    desk.outputList=false
                    Task { @MainActor in
                        await Task.yield()
                        desk.export(q)
                    }
                }label:{
                    HStack(spacing:15){
                        Image(systemName:q == .png ? "photo":(q == .pdf ? "doc.richtext":"scissors"))
                            .font(.system(size:19)).frame(width:24)
                        VStack(alignment:.leading,spacing:5){
                            Text(desk.str(q.title)).font(.system(size:14.6*desk.typeScale,weight:.medium))
                            Text(line(q)).font(.system(size:12.5*desk.typeScale)).foregroundStyle(ink.secondary)
                        }
                        Spacer(minLength:2)
                    }.frame(width:231*desk.typeScale).padding(.horizontal,11)
                }.buttonStyle(InkButton(kind:.letter,height:60*desk.typeScale))
            }
        }.padding(9)
            .background(ink.paper)
    }
}

struct FinishedCard:View {
    @EnvironmentObject var desk:Desk
    let face:Impression
    let grid:Spread
    let back:Bool
    var body:some View{
        let size=face.size.contained(in:CGSize(width:grid.width-72,height:grid.height-125))
        VStack(spacing:0){
            Spacer(minLength:0)
            CardPrint(impression:face,back:back).frame(width:size.width,height:size.height)
                .shadow(color:.black.opacity(0.28),radius:25,y:7)
                .onTapGesture{
                    if face.pages==2{desk.toggleSide.toggle()}
                    else {desk.showingProof=false}
                }
            HStack(spacing:14){
                if face.pages==2{TextTool(title:desk.say("翻面","Flip"),icon:"arrow.triangle.2.circlepath"){desk.toggleSide.toggle()}}
                TextTool(title:desk.say("返回编辑","Back to editing"),icon:"chevron.backward"){desk.showingProof=false}
                    .keyboardShortcut(.cancelAction)
            }.padding(.top,14)
            Spacer(minLength:0)
        }.frame(width:grid.width,height:grid.height)
        .background(Color("101411",alpha:1))
        .environment(\.paint,Pigment(true))
    }
}
