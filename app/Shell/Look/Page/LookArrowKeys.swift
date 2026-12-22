import AppKit
import OpenspotCore
import SwiftUI

struct LookArrowKeys: View {
    let move: (CGSize) -> Void
    @State private var held = LookArrowHold()

    var body: some View {
        Color.clear
            .onAppear { held.listen(move) }
            .onDisappear { held.stop() }
    }
}
