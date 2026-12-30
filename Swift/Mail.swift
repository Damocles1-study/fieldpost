import SwiftUI
import AppKit

extension Desk {
    var inLetters:[Letter]{
        let words=mailQuery.split(whereSeparator:{ $0.isWhitespace }).map{String($0).normalizedForIndex}.filter{!$0.isEmpty}
        if words.isEmpty {return cabinet.letters}
        return cabinet.letters.filter{l in
            let line=(l.lines.joined(separator:" ")+l.dateLine).normalizedForIndex+" "+l.art.index
            return words.allSatisfy{line.contains($0)}
        }
    }
    func saveCopy(_ l:Letter,_ output:Output){
        guard Manuscript(l).fits else{message=say("这张画笺需要再排一排。请打开并缩短文字。","Open this letter to shorten the text before export.");return}
        let suffix=output == .png ? ".png":(output == .sheet ? "-A4.pdf":".pdf")
        let name=say("寄景-","Fieldpost-")+l.art.stampNumber+suffix
        offerFile(name,output == .png ? .png:.pdf){try PaperMill.make(l,as:output)}
    }
}
struct Mail:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    var body:some View {
        let all=desk.cabinet.letters
        if all.isEmpty {
            EmptyLetters(grid:grid)
        }else{
            let list=desk.inLetters
            let gap=clamp(grid.inner*0.041,27,58)
            let cols=max(2,Int((grid.inner+gap)/(354*grid.type)))
            let measure=(grid.inner-CGFloat(cols-1)*gap)/CGFloat(cols)
            VStack(spacing:0){
                if desk.writeFailed {RecoveryLine().frame(width:grid.inner,alignment:.leading)}
                HStack(alignment:.center,spacing:18){
                    SectionTitle(title:desk.say("信匣","Letters"),number:list.count,point:grid.title)
                    Spacer(minLength:12)
                    Seek(value:$desk.mailQuery,placeholder:desk.say("搜索画笺","Search letters")){
                        if let l=list.first{desk.resume(l)}
                    }
                    .frame(width:clamp(grid.inner*0.255,208,347))
                    Primary(text:desk.say("新建","New"),icon:"square.and.pencil",compact:true,font:14.8){desk.go(.gallery)}
                }
                .frame(width:grid.inner)
                .padding(.vertical,grid.compact ? 6:15)
                if list.isEmpty{
                    Blank(symbol:"magnifyingglass",text:desk.say("没有找到画笺","No matching letters"),label:desk.say("清除搜索","Clear search")){
                        desk.mailQuery=""
                    }
                } else {
                    ScrollView{
                        LazyVGrid(columns:Array(repeating:GridItem(.fixed(measure),spacing:gap,alignment:.bottomLeading),count:cols),alignment:.leading,spacing:clamp(gap*0.64,22,35)) {
                            ForEach(list){l in
                                StoredCard(note:l,width:measure).id(l.id)
                            }
                        }
                        .scrollTargetLayout()
                        .padding(.top,grid.compact ? 9:20)
                        .padding(.bottom,grid.head)
                        .padding(.leading,grid.edge)
                        .frame(maxWidth:.infinity,alignment:.leading)
                    }.scrollPosition(id:$desk.mailAnchor,anchor:.top)
                }
            }
        }
    }
}
struct StoredCard:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var over=false
    var note:Letter
    var width:CGFloat
    var body:some View {
        let h=width*0.768
        let face=Impression(note,reduced:true)
        let subject=note.subject
        let id=note.id
        VStack(alignment:.leading,spacing:10){
            Button{desk.resume(note)}label:{
                ZStack{
                    if face.pages>1{
                        CardPrint(impression:face,back:true)
                            .frame(width:width*0.94)
                            .rotationEffect(.degrees(-4))
                            .shadow(color:.black.opacity(0.15),radius:3,y:1)
                    }
                    CardPrint(impression:face,back:false)
                        .frame(maxWidth:face.pages>1 ? width*0.94:width,maxHeight:h)
                        .shadow(color:.black.opacity(0.17),radius:1.3,y:0.9)
                        .shadow(color:.black.opacity(0.115),radius:8,y:4)
                }.frame(width:width,height:h)
                    .offset(y:over && !still ? -4:0)
                    .animation(still ? nil:.easeOut(duration:0.16),value:over)
            }.buttonStyle(InkButton(kind:.art))
                .accessibilityLabel(desk.say("编辑","Edit")+" "+subject)
                .accessibilityValue(desk.str(note.art.name))
                .onHover{over=$0}
                .contextMenu{menu}
            HStack(spacing:8){
                VStack(alignment:.leading,spacing:6){
                    Text(subject).font(Face.display(!note.isHan,desk.en ? 19.8:17.6))
                        .lineLimit(1)
                    HStack(spacing:6){
                        if !face.body.fits {Image(systemName:"exclamationmark.triangle").foregroundStyle(ink.color)}
                        Text(note.modified,format:.dateTime.year().month(.abbreviated).day()).lineLimit(1)
                        Text("·")
                        Text(desk.str(note.art.name)).lineLimit(1).truncationMode(.tail)
                    }
                    .font(.system(size:12.7*desk.typeScale)).foregroundStyle(ink.secondary)
                }
                .contentShape(Rectangle()).onTapGesture{desk.resume(note)}
                Spacer(minLength:0)
                Menu{menu}label:{
                    Image(systemName:"ellipsis").font(.system(size:17,weight:.medium))
                        .frame(width:33,height:35)
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(desk.say("画笺操作","Letter actions")+" "+subject)
                    .confirmationDialog(desk.say("移出信匣？","Remove from Letters?"),
                        isPresented:Binding(get:{desk.confirmDeletion?.id==id},set:{if !$0 && desk.confirmDeletion?.id==id {desk.confirmDeletion=nil}}),
                        titleVisibility:.visible){
                            Button(desk.say("移出信匣","Remove"),role:.destructive){desk.remove(note)}
                            Button(desk.say("保留","Keep"),role:.cancel){}
                        } message:{Text(String(subject.prefix(80)))}
            }.frame(width:width)
        }
    }
    @ViewBuilder var menu:some View{
        Button(desk.say("继续写","Edit"),systemImage:"square.and.pencil"){desk.resume(note)}
        Button(desk.say("制作副本","Duplicate"),systemImage:"plus.square.on.square"){desk.duplicate(note)}
        Menu(desk.say("导出","Export"),systemImage:"square.and.arrow.up"){
            ForEach(Output.allCases){out in
                Button(desk.str(out.title)){desk.saveCopy(note,out)}
            }
        }
        Divider()
        Button(desk.say("移出信匣","Remove"),systemImage:"trash",role:.destructive){
            desk.confirmDeletion=note
        }.disabled(!desk.storageEnabled)
    }
}

struct EmptyLetters:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    var body:some View{
        let work=desk.museum.work(desk.front.first)
        let w=clamp(min(grid.inner*0.41,(grid.height-grid.head)*0.698),230,621)
        let f:CGFloat=clamp(grid.inner*0.052,40,71)
        HStack(spacing:clamp(grid.inner*0.088,46,140)){
            Button{desk.invite(work)}label:{Envelope(art:work,width:w)}
                .buttonStyle(InkButton(kind:.art))
                .accessibilityLabel(desk.say("写第一张画笺","Write your first card"))
            VStack(alignment:.leading,spacing:0){
                Text(desk.say("信匣","Letters"))
                    .font(Face.display(desk.en,f)).tracking(desk.en ? -1.7:3)
                    .accessibilityAddTraits(.isHeader)
                Text(desk.say("第一张，写给谁？","Who will you write to first?"))
                    .font(Face.display(desk.en,clamp(f*0.4,18,27),emphasis:desk.en))
                    .foregroundStyle(ink.graphite)
                    .padding(.top,12)
                HStack(spacing:20){
                    Primary(text:desk.say("写张画笺","Write a card"),icon:"square.and.pencil",compact:grid.narrow,font:grid.narrow ? 14:15.5){desk.invite(work)}
                    TextTool(title:desk.say("选一幅画","Pick a painting"),point:grid.narrow ? 13.4:14.5,compact:true){desk.go(.gallery)}
                }.padding(.top,grid.narrow ? 30:47)
            }.fixedSize()
        }.padding(.bottom,grid.head*0.66)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

// A folded envelope is also the first control on an empty desk. Its insert changes with the page.
struct Envelope:View{
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var over=false
    let art:Painting
    let width:CGFloat
    var body:some View{
        let w=width,k=width/432
        ZStack(alignment:.topLeading){
            flap([(0,153),(216,0),(432,153),(430,407),(0,407)],k)
                .foregroundStyle(LinearGradient(colors:[Color("D6B787",alpha:1),Color("AC7958",alpha:1)],startPoint:.top,endPoint:.bottom))
            VStack(spacing:0){
                let well=CGRect(x:0,y:0,width:w*0.802,height:w*0.56)
                let pos=PaperFocus(x:art.centre[0],y:art.centre[1])
                Artwork(art:art,crop:pos.window(art.recto,well),preview:true)
                    .frame(width:w*0.802,height:w*0.56,alignment:.center)
                    .clipped()
            }
            .padding(w*0.03)
            .background(Color("FFFCF4",alpha:1))
            .shadow(color:.black.opacity(0.12),radius:k*7,y:k*1.5)
            .rotationEffect(.degrees(5.5))
            .offset(x:w*0.067,y:w*((over && !still) ? 0.037:0.115))
            .animation(still ? nil:.easeOut(duration:0.22),value:over)
            flap([(0,153),(264,306),(204,407),(0,407)],k)
                .foregroundStyle(LinearGradient(colors:[Color("E1CDA7",alpha:1),Color("CCAE82",alpha:1)],startPoint:.leading,endPoint:.trailing))
            flap([(432,153),(170,306),(201,407),(432,407)],k)
                .foregroundStyle(LinearGradient(colors:[Color("DFC397",alpha:1),Color("ECD6AE",alpha:1)],startPoint:.bottomLeading,endPoint:.topTrailing))
            flap([(0,407),(200,270),(216,265),(232,270),(432,407)],k)
                .foregroundStyle(LinearGradient(colors:[Color("EFDCBD",alpha:1),Color("DAC197",alpha:1)],startPoint:.bottom,endPoint:.top))
                .shadow(color:.black.opacity(0.12),radius:k*1.3,y:-1)
            Swallow().fill(Color("9C3520",alpha:1)).frame(width:42*k,height:32*k)
                .offset(x:194*k,y:320*k)
        }.frame(width:w,height:407*k)
            .rotationEffect(.degrees(-5.2))
            .shadow(color:.black.opacity(0.09),radius:w*0.042,y:w*0.013)
            .shadow(color:.black.opacity(0.087),radius:w*0.011,y:w*0.005)
            .onHover{over=$0}
    }
    func flap(_ points:[(CGFloat,CGFloat)],_ scale:CGFloat)->Path {
        Path{p in
            for (i,v) in points.enumerated(){
                let pt=CGPoint(x:v.0*scale,y:v.1*scale)
                if i==0{p.move(to:pt)}else{p.addLine(to:pt)}
            }
            p.closeSubpath()
        }
    }
}
struct RecoveryLine:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    var body:some View{
        HStack(alignment:.center,spacing:10){
            Image(systemName:"exclamationmark.triangle")
            Text(desk.say("尚未存到本机","Changes not saved")).fixedSize(horizontal:false,vertical:true)
            if desk.storageEnabled {
                Button(desk.say("重试","Retry")){
                    desk.flush()
                    if desk.writeFailed && desk.message==nil{
                        desk.message=desk.say("仍未存好。请先另存一份备份。","Still unsaved. Make a backup before closing.")
                    }
                }.buttonStyle(.plain).underline()
            }
            Button(desk.say("备份","Back up")){desk.saveToFile()}.buttonStyle(.plain).underline()
        }
        .font(.system(size:12.8*desk.typeScale,weight:.medium)).foregroundStyle(ink.color)
        .padding(.vertical,5)
    }
}
