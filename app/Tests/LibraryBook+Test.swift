import CoreGraphics
@testable import OpenspotCore

extension LibraryBook {
    func keep(panelOrigin origin: CGPoint) {
        let pane = columns.pane
        keep(window: origin.x + SpotTokens.halo + pane - (pane - SpotTokens.panelWidth) / 2, top: origin.y + SpotTokens.halo - SpotTokens.libraryMargin)
    }
}
