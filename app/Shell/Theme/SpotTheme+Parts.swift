import OpenspotCore
import SwiftUI

extension SpotTheme {
    static let mask = Color.black
    static let skinInk = Color.white
    static let skinsClose = ThemeColor(text: "#6E6E73")!.color
    static let skinWordsShadow = Color.black.opacity(0.55)
    static let skinDetail = 0.85
    static let skinVeil = Color.black
    static let skinVeilIdle = 0.45
    static let skinVeilHeld = 0.62
    static let skinGuide = 0.35
    static let skinChoice = 0.1
    static let skinsLayerHidden = 0.4
    static let skinsTrash = Color.red
    static let skinUnderLiquid = 0.85
    static let skinUnderSoft = 0.7
    static let skinUnderHard = 0.85
    static let foilBase = ThemeColor(text: "#FFFFFF")!.color
    static let stale = 0.5
    static let oldBar = 0.55
    static let pressFill = 0.12
    static let menuBarTrack = 0.25
    static let fadeNear = 0.6
    static let fadeFar = 0.2
    static let fadeSteps = 3.0
    static let liftShadowColor = ThemeColor(text: "#000000")!.color
    static let liftShadowDrop: CGFloat = 4
    static let arrangeCover = ThemeColor(text: "#00000059")!.color
    static let guide = ThemeColor(text: "#FFFFFF80")!.color
    static let handleDot = ThemeColor(text: "#FFFFFFB3")!.color
    static let slotDash = SpotColor(system: Color(nsColor: .tertiaryLabelColor))
    static let slotPointFill = 0.1
    static let guideEdge = ThemeColor(text: "#00000059")!.color
}
