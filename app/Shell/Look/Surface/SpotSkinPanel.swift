import OpenspotCore
import SwiftUI

@MainActor
enum SpotSkinPanel {
    static var corner: CGFloat { SpotTokens.halo }

    static var size: CGSize { size(columns: SpotTokens.layout.columns) }

    static func size(columns: Int) -> CGSize {
        CGSize(width: SpotTokens.width(columns: columns), height: SpotTokens.windowHeight - 2 * SpotTokens.halo - SpotTokens.hintBlock)
    }
}
