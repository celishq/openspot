import OpenspotCore
import SwiftUI

enum SpotMaterial {
    case glass
    case frost
    case flat

    @MainActor static var isSystemGlassDrawn = true

    static var ofThisMac: SpotMaterial {
        if #available(macOS 26.0, *) { .glass } else { .frost }
    }
}

extension EnvironmentValues {
    #if OPENSPOT_TOOLS
    @Entry var spotMaterial = SpotMotionProbe.material
    #else
    @Entry var spotMaterial = SpotMaterial.ofThisMac
    #endif
}
