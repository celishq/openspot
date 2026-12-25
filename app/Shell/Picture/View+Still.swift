import OpenspotCore
import SwiftUI

extension View {
    func spotStill(_ material: SpotMaterial = .flat) -> some View {
        environment(\.spotMaterial, material)
            .environment(\.spotMoves, false)
    }
}
