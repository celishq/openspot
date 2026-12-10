import Foundation

extension SpotsModel {
    public func isOwnSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil && origin(of: $0.spot) == .mine }
    }
}
