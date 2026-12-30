import Foundation
import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

// The generic property wrapper remains available even in command-line SDKs without SwiftUIMacros.
typealias Local<T> = SwiftUI.State<T>
typealias Pair = [String]

struct Motif: Codable, Equatable, Sendable {
    var x: Double
    var y: Double
    var side: Double
    var label: Pair
    func rect(in size: CGSize) -> CGRect {
        let s = min(size.width, size.height) * min(1, max(0.06, side))
        let x0 = max(0, min(size.width - s, x * size.width - s / 2))
        let y0 = max(0, min(size.height - s, y * size.height - s / 2))
        return CGRect(x:x0, y:y0, width:s, height:s)
    }
    func adjusted(x: Double? = nil, y: Double? = nil, side: Double? = nil, in image: CGSize) -> Self {
        var m = Motif(x:x ?? self.x, y:y ?? self.y, side:min(1,max(0.075,side ?? self.side)), label:["自取","Custom"])
        let frame = m.rect(in:image)
        m.x = frame.midX / image.width
        m.y = frame.midY / image.height
        return m
    }
}
struct Painting: Decodable, Identifiable, Sendable {
    let id: String
    let number: Int
    let artist: Pair
    let name: Pair
    let title: String
    let date: Pair
    let year: String
    let museum: Pair
    let source: String
    let rights: String
    let license: String
    let numberInCollection: String
    let credit: String
    let width: Int
    let height: Int
    let alt: Pair
    let margin:[Double]
    let centre:[Double]
    var recto:CGRect{
        let u=size.width,v=size.height
        return CGRect(x:margin[0]*u,y:margin[1]*v,width:(1-margin[0]-margin[2])*u,height:(1-margin[1]-margin[3])*v)
    }
    var rectoRatio:CGFloat {recto.width/recto.height}
    let details: [Motif]
    var size: CGSize { .init(width:width, height:height) }
    var ratio: CGFloat { CGFloat(width) / CGFloat(height) }
    var sceneIndex: Int { (number-1) / 2 }
    var verso: Bool { number % 2 == 0 }
    var stampNumber: String { String(format:"%02d",number) }
    var index: String { ([id,year,title] + name + date + artist + museum + [numberInCollection]).joined(separator:" ").normalizedForIndex }
    var aliases:String {
        switch artist[0] {
        case "文森特·梵高":return "凡高梵谷梵髙"
        case "克劳德·莫奈":return "莫內莫内"
        case "石涛":return "石濤"
        case "赵孟頫":return "趙孟頫"
        case "倪瓒":return "倪瓚"
        default:return ""
        }
    }
    func byline(_ lang:Int) -> String { artist[lang] + (lang == 0 ? "　" : ", ") + date[lang].replacingOccurrences(of:" ",with:"\u{00a0}") }
}
struct Encounter: Decodable, Identifiable, Sendable {
    let number: Int
    let first: String
    let second: String
    let group: Pair
    let heading: Pair
    let verse: Pair
    let note: Pair
    let folio: [Pair]
    let narrowFolio: [Pair]?
    let background: String
    let accent: String
    let crop: [Double]
    var id: Int {number-1}
    var numberString: String {String(format:"%02d",number)}
    func line(_ lang:Int) -> String {
        heading[lang].replacingOccurrences(of:"\n",with:lang==0 ? "" : " ")
    }
    var index: String { (group + [line(0),line(1)] + verse + note).joined(separator:" ").normalizedForIndex }
    func window(in size: CGSize, ratio: CGFloat) -> CGRect {
        let bound = CGRect(x:crop[0]*size.width, y:crop[1]*size.height,
                           width:crop[2]*size.width, height:crop[3]*size.height)
        return cropped(bound, ratio:ratio, x:crop[4], y:crop[5])
    }
}
func cropped(_ rect: CGRect, ratio: CGFloat, x: Double = 0.5, y: Double = 0.5) -> CGRect {
    let w = min(rect.width,rect.height*ratio)
    let h = w/max(0.0001,ratio)
    return CGRect(x:rect.minX + (rect.width-w)*x, y:rect.minY + (rect.height-h)*y, width:w,height:h)
}
extension String {
    var normalizedForIndex: String {
        folding(options:[.diacriticInsensitive,.caseInsensitive,.widthInsensitive],locale:Locale(identifier:"en_US_POSIX"))
          .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)).joined()
    }
    var trimmed: String {trimmingCharacters(in:.whitespacesAndNewlines)}
}
struct Museum: Decodable, Sendable {
    let works: [Painting]
    let scenes: [Encounter]
    static let volume: Museum = {
        let file = Museum.folder.appendingPathComponent("Catalog.json")
        guard let data = try? Data(contentsOf:file),
              let v = try? JSONDecoder().decode(Museum.self,from:data),
              !v.scenes.isEmpty, v.works.count==2*v.scenes.count else {
            fatalError("Missing Fieldpost catalogue at \(file.path)")
        }
        return v
    }()
    static let folder: URL = {
        #if DEVELOPMENT
        if let path=ProcessInfo.processInfo.environment["FP_RESOURCES"] {return URL(fileURLWithPath:path,isDirectory:true)}
        #endif
        return Bundle.main.resourceURL ?? URL(fileURLWithPath:".")
    }()
    static func file(_ id: String, small: Bool = false) -> URL {
        folder.appendingPathComponent(small ? "Preview" : "Art").appendingPathComponent(id + ".webp")
    }
    func work(_ key:String) -> Painting {works.first{$0.id==key} ?? works[0]}
    func partner(_ art: Painting) -> Painting { works[(art.number-1) ^ 1] }
    func pair(_ art: Painting) -> Encounter {scenes[art.sceneIndex]}
    func find(_ text: String, group: String?, savedOnly: Bool, marks:Set<String>) -> [Painting] {
        let tokens=text.components(separatedBy:.whitespacesAndNewlines).map(\.normalizedForIndex).filter{!$0.isEmpty}
        return works.filter { art in
            if savedOnly && !marks.contains(art.id) {return false}
            let page=pair(art)
            if let group, page.group[0] != group {return false}
            if tokens.isEmpty {return true}
            let line=art.index+" "+(page.group + [page.line(0),page.line(1)]).joined().normalizedForIndex+" "+art.aliases
            return tokens.allSatisfy {line.contains($0)}
        }
    }
}

// Read at the display's requested scale only once. Never place an entire object URL in a web view.
@MainActor
final class Pictures {
    static let shared=Pictures()
    private let full=NSCache<NSString,CGImage>()
    private let small=NSCache<NSString,CGImage>()
    private let stamps=NSCache<NSString,CGImage>()
    init(){
        full.totalCostLimit=114*1024*1024
        small.totalCostLimit=49*1024*1024
        stamps.totalCostLimit=24*1024*1024
    }
    func get(_ art: Painting, preview:Bool=false) -> CGImage {
        let key=art.id as NSString
        let c = preview ? small : full
        if let image=c.object(forKey:key) {return image}
        let options = [kCGImageSourceShouldCacheImmediately:true] as CFDictionary
        guard let source=CGImageSourceCreateWithURL(Museum.file(art.id,small:preview) as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(source,0,options) else {
            if preview { return get(art) }
            let context=CGContext(data:nil,width:20,height:20,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
            return context.makeImage()!
        }
        c.setObject(image,forKey:key,cost:image.height*image.bytesPerRow)
        return image
    }
    func stamp(_ art:Painting, _ piece:Motif, preview:Bool=false) -> CGImage {
        let key="\(art.id)@\(piece.x)-\(piece.y)-\(piece.side)-\(preview)" as NSString
        if let image=stamps.object(forKey:key){return image}
        let im=get(art,preview:preview)
        let rect=piece.rect(in:.init(width:im.width,height:im.height))
        let image=im.cropping(to: rect.integral) ?? im
        // A crop can keep the original allocation alive. Only cache small, independent previews.
        if preview {stamps.setObject(image,forKey:key,cost:im.height*im.bytesPerRow)}
        return image
    }
}
extension Painting {
    func composedTitle(_ lang:Int)->String {
        if lang==0 {
            switch number{
            case 9:return "伦敦滑铁卢桥\n薄暮"
            case 10:return "滑铁卢桥\n阴天"
            case 12:return "英国藻类\n题签与海藻"
            case 19:return "鲁昂大教堂\n西立面"
            case 20:return "鲁昂大教堂\n西立面，阳光"
            case 28:return "《美洲鸟类》\n第六十九版"
            case 31:return "麦垛\n雪景，早晨"
            case 34:return "有奶壶和水果\n的静物"
            case 38:return "牛轭湖\n习作"
            case 40:return "有苹果和桃\n的静物"
            case 41:return "大碗岛的\n星期天下午\n布面习作"
            case 42:return "大碗岛的\n星期天下午\n木板习作"
            default:return name[0]
            }
        }
        switch number{
        case 1:return "Wheat Field\nwith Cypresses"
        case 2:return "Woman with\na Parasol"
        case 7:return "The Red Kerchief"
        case 9:return "Waterloo Bridge,\nLondon, at Dusk"
        case 10:return "Waterloo Bridge,\nGray Day"
        case 15:return "The Artist’s Garden\nat Vétheuil"
        case 17:return "Under the Wave\noff Kanagawa"
        case 18:return "Sudden Shower\nat Shin-Ōhashi"
        case 19:return "Rouen Cathedral,\nWest Façade"
        case 20:return "Rouen Cathedral\nin Sunlight"
        case 21:return "Little Girl in a\nBlue Armchair"
        case 27:return "Cattleya Orchid\nand Three\nHummingbirds"
        case 31:return "Wheatstacks,\nSnow Effect,\nMorning"
        case 34:return "Still Life with\nMilk Jug and Fruit"
        case 35:return "Wind among\nthe Trees on\nthe Riverbank"
        case 40:return "Still Life with\nApples and Peaches"
        case 41:return "La Grande Jatte,\nStudy on Canvas"
        case 42:return "La Grande Jatte,\nStudy on Panel"
        default:return name[1]
        }
    }
}
extension Painting {
    // Include all three selected squares even if a printed edge touches one of them.
    var stampZone:CGRect {
        details.reduce(recto){$0.union($1.rect(in:size))}
    }
    func onDesk(_ p:Motif)->Motif {
        let zone=stampZone,s=size
        return Motif(x:(p.x*s.width-zone.minX)/zone.width,y:(p.y*s.height-zone.minY)/zone.height,
                     side:p.side*min(s.width,s.height)/min(zone.width,zone.height),label:p.label)
    }
    func inAlbum(_ local:Motif)->Motif {
        let zone=stampZone,s=size
        let r=local.rect(in:zone.size)
        return Motif(x:(r.midX+zone.minX)/s.width,y:(r.midY+zone.minY)/s.height,
                     side:r.width/min(s.width,s.height),label:local.label)
    }
}
