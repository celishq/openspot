import Foundation
@testable import OpenspotCore

extension ViewSource {
    init(path: String, text: Data) {
        self.init(path: path, text: text, macOS: Manifest.macOSOfUndeclaredCode)
    }
}
