import OpenspotCore
import SwiftUI

enum SpotMaterial {
    case glass
    case flat
}

extension EnvironmentValues {
    #if OPENSPOT_TOOLS
    @Entry var spotMaterial = SpotMotionProbe.drawsGlass ? SpotMaterial.glass : .flat
    #else
    @Entry var spotMaterial = SpotMaterial.glass
    #endif
}
