import SwiftUI

struct Encounters:View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    let grid:Spread
    var body:some View{
        let cols=max(3,Int(grid.inner/(202*grid.type)))
        let gap=clamp(grid.inner*0.032,20,46)
        let width=(grid.inner-gap*CGFloat(cols-1))/CGFloat(cols)
        VStack(spacing:0){
            FeatureBar(grid:grid,title:desk.say("漫游","Wander"))
            HStack(alignment:.firstTextBaseline,spacing:20){
                SectionTitle(title:desk.say("二十四景","Encounters"),point:grid.title)
                Spacer()
                Text(desk.say("寄景","Fieldpost")).font(Face.display(desk.en,18,emphasis:true))
                    .foregroundStyle(ink.color)
                Rectangle().frame(width:47,height:1).foregroundStyle(ink.hair)
                Text(desk.say("全卷","I – XXIV")).font(Face.display(desk.en,17)).foregroundStyle(ink.graphite)
            }.frame(width:grid.inner)
            .padding(.vertical,grid.narrow ? 9:13)
            ScrollViewReader{reader in
                ScrollView{
                    LazyVGrid(columns:Array(repeating:GridItem(.fixed(width),spacing:gap,alignment:.topLeading),count:cols),alignment:.leading,spacing:grid.margin){
                        ForEach(desk.museum.scenes){page in
                            PairToken(page:page,width:width)
                                .id(page.id)
                        }
                    }.padding(.top,17).padding(.leading,grid.edge)
                     .frame(maxWidth:.infinity,alignment:.leading)
                     .padding(.bottom,grid.head)
                }.onAppear{
                    if desk.page>=cols*2 {reader.scrollTo(desk.page,anchor:.center)}
                }
            }
        }.frame(width:grid.width,height:grid.height)
    }
}
struct PairToken: View{
    @EnvironmentObject var desk:Desk
    @Environment(\.paint) private var ink
    @Environment(\.accessibilityReduceMotion) private var still
    @Local private var over=false
    let page:Encounter
    var width:CGFloat
    var body: some View{
        let a=desk.museum.work(page.first),b=desk.museum.work(page.second)
        let active=desk.page==page.id
        let title=page.line(desk.lang)
        let sw=width*0.468
        let fs=min(23,width*0.103)*desk.typeScale
        VStack(alignment:.leading,spacing:12){
            Button{desk.selectScene(page.id)}label:{
                VStack(alignment:.leading,spacing:11){
                    HStack(spacing:width*0.035){
                        StampPaper(art:a,motif:desk.clip(a),width:sw,miniature:true)
                        StampPaper(art:b,motif:desk.clip(b),width:sw,miniature:true)
                            .rotationEffect(.degrees(over && !still ? 6:0))
                            .offset(y:over && !still ? -6:0)
                    }
                    .shadow(color:.black.opacity(ink.dark ? 0.45:0.14),radius:2.1,y:1.7)
                    .animation(still ? nil:.easeOut(duration:0.18),value:over)
                    HStack(alignment:.firstTextBaseline,spacing:10) {
                        Text(page.numberString).font(Face.latin(fs,true)).foregroundStyle(ink.color)
                        Text(title).font(Face.display(desk.en,fs))
                            .foregroundStyle(over || active ? ink.color:ink.ink)
                            .lineLimit(1).minimumScaleFactor(0.74)
                    }.frame(width:width,alignment:.leading)
                }
            }
            .buttonStyle(InkButton(kind:.art))
            .onHover {over=$0}
            .accessibilityLabel(page.numberString+" "+title)
            .accessibilityValue(desk.str(a.name)+" · "+desk.str(b.name))
            .accessibilityAddTraits(active ? .isSelected:[])
            .help(desk.str(a.name)+" · "+desk.str(b.name))
            .contextMenu{
                Button(desk.say("两幅对看","Compare"),systemImage:"rectangle.split.2x1"){desk.open(.compare(page.id))}
                Button(desk.str(a.name)){desk.open(.study(a.id))}
                Button(desk.str(b.name)){desk.open(.study(b.id))}
            }
        }.frame(width:width)
    }
}
