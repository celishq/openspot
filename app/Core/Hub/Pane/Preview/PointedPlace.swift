import Foundation

public struct PointedPlace: Equatable, Sendable {
    public enum Row: Equatable, Sendable {
        case place(SpotPlace)
        case alias
    }

    public let spot: String
    public let row: Row

    public var place: SpotPlace? {
        if case .place(let place) = row { place } else { nil }
    }
}
