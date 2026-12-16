import OpenspotCore
import SwiftUI

enum SpotMaterial {
    case glass
    case flat

    @MainActor static var isSystemGlassDrawn = true
}

extension EnvironmentValues {
    #if OPENSPOT_TOOLS
    @Entry var spotMaterial = SpotMotionProbe.drawsGlass ? SpotMaterial.glass : .flat
    #else
    @Entry var spotMaterial = SpotMaterial.glass
    #endif
}
