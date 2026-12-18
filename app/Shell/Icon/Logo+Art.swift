import Foundation
import OpenspotCore

extension Logo {
    var art: String {
        (Bundle.main.resourcePath ?? "") + "/Logos/\(name).png"
    }
}
