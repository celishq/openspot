import SwiftUI

extension View {
    /// Draws a material and its shadow into one picture. Under the clear window of the confetti, the Mac cuts a shadow
    /// that it blurs by itself down to the edges of the paper.
    func drawn() -> some View {
        padding(SheetView.margin).drawingGroup().padding(-SheetView.margin)
    }
}
