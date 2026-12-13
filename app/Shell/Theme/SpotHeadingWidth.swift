import AppKit
import OpenspotCore

enum SpotHeadingWidth {
    static func width(of text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: SpotTokens.headingFace, weight: .bold)]).width
    }
}
