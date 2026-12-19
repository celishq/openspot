import AppKit
import OpenspotCore

enum SpotTextWidth {
    static func width(of text: String, in font: Style.Font?) -> CGFloat {
        let face = switch font {
        case .heading: NSFont.systemFont(ofSize: SpotTokens.headingFace, weight: .bold)
        case .lead: NSFont.systemFont(ofSize: SpotTokens.leadFace)
        default: NSFont.systemFont(ofSize: SpotTokens.layout.type.body)
        }
        return (text as NSString).size(withAttributes: [.font: face]).width
    }
}
