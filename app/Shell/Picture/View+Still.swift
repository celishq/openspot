import OpenspotCore
import SwiftUI

extension View {
    func spotStill(_ material: SpotMaterial = .flat, loads: StillLoads? = nil) -> some View {
        environment(\.spotMaterial, material)
            .environment(\.spotMoves, false)
            .environment(\.spotLoads, loads)
    }
}
