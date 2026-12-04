@testable import OpenspotCore

extension Frame {
    func part(_ id: String) -> SpotPart? {
        parts.first { $0.id == id }
    }
}
