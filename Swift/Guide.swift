import SwiftUI

struct Guide:View {
    @EnvironmentObject var desk:Desk
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    var p:Pigment{Pigment(scheme == .dark)}
    var body:some View{
        VStack(alignment:.leading,spacing:0){
            HStack{
                Brand(narrow:false)
                Text("1.0").font(Face.latin(15,true)).foregroundStyle(p.secondary)
                Spacer()
                Language()
                Tool("xmark",desk.say("关闭","Close"),side:36,point:14){dismiss()}
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.bottom,18)
            ScrollView{
                VStack(alignment:.leading,spacing:17){
                    Text(desk.say("两幅画，一封信。","Two paintings, one letter."))
                        .font(Face.display(desk.en,31)).foregroundStyle(p.ink)
                    note("arrow.left.and.right","用左右键翻阅。点左下页码，展开二十四景。","Use ← and → to turn the page. Select the page number to see all 24 pairs.")
                    note("plus.magnifyingglass","点画看全幅。双击或捏合放大，拖动或按 ⌥ 加方向键看细部。点馆名查原作。","Open a painting and double-click or pinch to zoom. Drag or press Option and an arrow key to pan. Select the museum to view the record.")
                    note("rectangle.split.2x1","两幅对看时，链条让缩放同步。叠看会居中取景，左右键移动分界。","In Compare, the link synchronises zoom. Overlay crops both works to a common window. Move the split with ← and →.")
                    note("viewfinder","点邮票取景。拖动方框或四角，用方向键微调。数字键 1 至 3 试选细节。","Select a stamp and drag the frame or its corners. Nudge with the arrows, or try presets 1 to 3.")
                    note("square.and.pencil","在笺上拖动画面。点邮票可以更换。双面卡导出 PNG 时正反相连，原大 PDF 分作两页。","Drag the artwork to reframe it. Click the stamp to change it. For a two-sided card, PNG stacks the faces and PDF gives each a page.")
                    note("envelope","改过的画笺自动存入本机信匣，原句可以改写。应用不会替你寄出，图票也没有邮资效力。","Edited letters save locally. Change any suggested words. Fieldpost never sends mail. The stamps are illustrations, without postal value.")
                    note("externaldrive","用「文件」菜单备份或合并。备份是含信文的明文 JSON，保管好自己的副本。","Use the File menu to back up or merge letters. A backup contains the text of your letters in plain JSON. Keep it private.")
                    Text(desk.say("图像来自大都会、华盛顿国家美术馆、克利夫兰与盖蒂的开放馆藏。图像许可与署名逐幅列在画作资料里。","Images from The Met, the National Gallery of Art in Washington, Cleveland Museum of Art and Getty. Each object record links to its source and terms."))
                        .font(.system(size:12.7*desk.typeScale)).foregroundStyle(p.secondary).lineSpacing(3)
                        .fixedSize(horizontal:false,vertical:true)
                        .padding(.vertical,5)
                }.padding(.trailing,9)
            }
        }
        .frame(width:493,height:413)
        .padding(.horizontal,31).padding(.vertical,25)
        .background(p.paper)
        .foregroundStyle(p.ink)
        .environment(\.paint,p)
    }
    func note(_ system:String,_ zh:String,_ en:String)->some View{
        HStack(alignment:.top,spacing:14){
            Image(systemName:system).font(.system(size:16)).frame(width:25,height:19).foregroundStyle(p.color)
            Text(desk.say(zh,en)).font(.system(size:14*desk.typeScale))
                .foregroundStyle(p.graphite).lineSpacing(4)
                .fixedSize(horizontal:false,vertical:true)
        }
    }
}
