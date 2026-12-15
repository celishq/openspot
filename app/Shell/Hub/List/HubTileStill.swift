import SwiftUI

struct HubTileStill: ViewModifier {
    let sight: HubTileSight

    func body(content: Content) -> some View {
        let isInSight = sight.isInSight
        content.transformEnvironment(\.spotMoves) { if !isInSight { $0 = false } }
    }
}
