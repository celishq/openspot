import CoreGraphics
@testable import OpenspotCore

extension LibraryBook {
    func keep(panelOrigin origin: CGPoint) {
        let pane = columns.pane
        keep(window: CGRect(x: 0, y: 0, width: origin.x + SpotTokens.halo + pane - (pane - SpotTokens.panelWidth) / 2, height: 900), top: origin.y + SpotTokens.halo - SpotTokens.libraryMargin)
    }
}
