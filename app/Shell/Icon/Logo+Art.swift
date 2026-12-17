import CoreGraphics
import Foundation
import OpenspotCore

extension Logo {
    var art: String {
        (Bundle.main.resourcePath ?? "") + "/Logos/\(name).png"
    }

    var paint: CGColor {
        let parts = [16, 8, 0].map { CGFloat((ground >> $0) & 0xFF) / 255 }
        return CGColor(srgbRed: parts[0], green: parts[1], blue: parts[2], alpha: 1)
    }
}
