import AppKit
import OpenspotCore

enum SpotTextWidth {
    static func width(of text: String, in font: Style.Font) -> CGFloat {
        let face = font == .heading
            ? NSFont.systemFont(ofSize: SpotTokens.headingFace, weight: .bold)
            : NSFont.systemFont(ofSize: SpotTokens.leadFace)
        return (text as NSString).size(withAttributes: [.font: face]).width
    }
}
